#!/usr/bin/env python3
"""Generate Duskroots raw models with the Meshy API, one reviewed stage at a time.

A batch plan (Documentation/prompts/meshy/<batch>.json) names items: an id, a kind
(creature | humanoid | prop | tree), one to four reference images (Codex mockups), the
number of variants and the real size. The stages are:

  mesh     image to 3D without texture, per variant (the cheap look at the shape)
  pick     --pick <id>=<variant>: the user's choice after the contact sheet
  texture  retexture of the picked variant, styled by the same reference image
  rig      humanoids only: Meshy's auto-rig as a joint guide (the pipeline builds its own rig)

Every run without --dry-run needs --max-credits; a run that would cost more, or more than
the account's balance, is refused before anything is sent. A task id is written to the
manifest before it is polled, so a resumed run never creates the same task twice; a create
is marked in the manifest before its request, so a create whose answer was lost (it may be
paid) is never sent again until the user adopts its task id (--adopt) or abandons it
(--abandon) after looking in the Meshy dashboard.

Output, never under game/: ~/Desktop/Duskroot_Archive/source_models/<date>_meshy_<batch>/
with the GLBs, thumbnails, contact sheets, manifest.json and SHA256SUMS.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import re
import sys
from pathlib import Path

import meshy_prices as prices
from glb_info import GlbError, info_from_bytes
from meshy_api import (MAX_MODEL_BYTES, MAX_THUMBNAIL_BYTES, STOP_CODES, ApiError, MeshyClient, TaskEnded,
                       image_data_uri, read_key, write_json_atomic)

REPO = Path(__file__).resolve().parents[2]
ARCHIVE = Path.home() / "Desktop" / "Duskroot_Archive" / "source_models"
ALLOWED_IMAGE_ROOTS = [REPO, Path.home() / "Downloads" / "Inspo", ARCHIVE]
STAGES = ("mesh", "texture", "rig")
# A create's record before its POST is CREATING; an answer that does not prove the request was
# refused makes it UNRESOLVED. Only a 4xx answer proves nothing was created (REFUSED).
UNRESOLVED_STATES = {"CREATING", "UNRESOLVED"}
TASK_ID_PATTERN = re.compile(r"^[A-Za-z0-9-]{8,64}$")
ID_PATTERN = re.compile(r"^[a-z][a-z0-9_]{1,47}$")
DATE_PATTERN = re.compile(r"^\d{4}-\d{2}-\d{2}$")
MAX_VARIANTS = 4
MAX_IMAGES = 4
THUMB_VIEWS = ("front", "right", "back", "left")


class PlanError(ValueError):
    pass


# ---------------------------------------------------------------- plan
def load_plan(path: Path) -> dict:
    plan = json.loads(path.read_text(encoding="utf-8"))
    batch = plan.get("batch", "")
    if not ID_PATTERN.match(batch):
        raise PlanError(f"batch name must match {ID_PATTERN.pattern}")
    if not DATE_PATTERN.match(plan.get("date", "")):
        raise PlanError("date must be YYYY-MM-DD (it names the archive folder)")
    seen = set()
    for item in plan.get("items", []):
        where = f"item {item.get('id')!r}"
        if not ID_PATTERN.match(item.get("id", "")) or item["id"] in seen:
            raise PlanError(f"{where}: id missing, malformed or duplicate")
        seen.add(item["id"])
        if item.get("kind") not in prices.KINDS:
            raise PlanError(f"{where}: kind must be one of {prices.KINDS}")
        images = item.get("images", [])
        if not 1 <= len(images) <= MAX_IMAGES:
            raise PlanError(f"{where}: 1 to {MAX_IMAGES} images")
        variants = item.get("variants", 1)
        if not isinstance(variants, int) or not 1 <= variants <= MAX_VARIANTS:
            raise PlanError(f"{where}: variants 1 to {MAX_VARIANTS}")
        if item.get("geometry", "standard") not in prices.GEOMETRY_RESOLUTIONS:
            raise PlanError(f"{where}: geometry one of {prices.GEOMETRY_RESOLUTIONS}")
        height = item.get("height_m")
        if not isinstance(height, (int, float)) or height <= 0:
            raise PlanError(f"{where}: height_m (real size in metres) required")
    if not seen:
        raise PlanError("plan has no items")
    return plan


def resolve_image(name: str) -> Path:
    path = Path(name).expanduser()
    return path if path.is_absolute() else REPO / path


# ---------------------------------------------------------------- manifest
def item_state(manifest: dict, item_id: str) -> dict:
    return manifest.setdefault("items", {}).setdefault(item_id, {"picked": None, "variants": {}})


def stage_done(record: dict | None) -> bool:
    return bool(record) and record.get("status") == "SUCCEEDED" and bool(record.get("files"))


def unresolved(record: dict | None) -> bool:
    """A create that may have reached Meshy without its task id coming back (a lost answer,
    a server error, a crash mid-request): it may be paid, so it is never sent again until
    the user adopts its task id or abandons it (--adopt / --abandon)."""
    return bool(record) and not record.get("task_id") and record.get("status") in UNRESOLVED_STATES


def record_key(item_id: str, stage: str, variant: int | None) -> str:
    return f"{item_id}:rig" if stage == "rig" else f"{item_id}:{stage}:{variant}"


def find_record(manifest: dict, key: str) -> dict | None:
    parts = key.split(":")
    state = manifest.get("items", {}).get(parts[0])
    if state is None:
        return None
    if parts[1:] == ["rig"]:
        return state.get("rig")
    if len(parts) == 3 and parts[1] in ("mesh", "texture"):
        return state["variants"].get(parts[2], {}).get(parts[1])
    return None


def pending(plan: dict, manifest: dict, stage: str, only: set[str]) -> list[tuple[dict, int | None, dict | None]]:
    """(item, variant, existing record) for every task this stage still has to run or finish."""
    todo = []
    for item in plan["items"]:
        if only and item["id"] not in only:
            continue
        state = item_state(manifest, item["id"])
        if stage == "mesh":
            for n in range(1, item.get("variants", 1) + 1):
                record = state["variants"].get(str(n), {}).get("mesh")
                if not stage_done(record):
                    todo.append((item, n, record))
        elif stage == "texture":
            picked = state.get("picked")
            if picked is None:
                continue
            record = state["variants"].get(str(picked), {}).get("texture")
            if not stage_done(record):
                todo.append((item, picked, record))
        elif stage == "rig":
            if item["kind"] not in prices.RIGGABLE:
                continue
            picked = state.get("picked")
            if picked is None or not stage_done(state["variants"].get(str(picked), {}).get("texture")):
                continue
            if not stage_done(state.get("rig")):
                todo.append((item, picked, state.get("rig")))
    return todo


def task_cost(stage: str, item: dict) -> int:
    if stage == "mesh":
        return prices.mesh_cost(item.get("geometry", "standard"))
    if stage == "texture":
        return prices.texture_cost()
    return prices.CREDITS_RIG


def new_spend(stage: str, todo: list[tuple[dict, int | None, dict | None]]) -> int:
    """Credits the run may still spend: a task already created was paid at its creation."""
    return sum(task_cost(stage, item) for item, _, record in todo if not (record and record.get("task_id")))


# ---------------------------------------------------------------- requests
def image_inputs(item: dict) -> tuple[list[str], list[dict]]:
    uris, proof = [], []
    for name in item["images"]:
        uri, data = image_data_uri(resolve_image(name), ALLOWED_IMAGE_ROOTS)
        uris.append(uri)
        proof.append({"image": name, "sha256": hashlib.sha256(data).hexdigest()})
    return uris, proof


def build_request(stage: str, item: dict, state: dict, variant: int | None) -> tuple[str, dict, dict]:
    """(endpoint, payload sent, payload recorded without image data)."""
    uris, proof = image_inputs(item) if stage != "rig" else ([], [])
    if stage == "mesh":
        payload = prices.mesh_payload(item["kind"], item.get("geometry", "standard"))
        if len(uris) == 1:
            endpoint = prices.IMAGE_TO_3D
            payload["image_url"] = uris[0]
        else:
            endpoint = prices.MULTI_IMAGE_TO_3D
            payload["image_urls"] = uris
        record = {k: v for k, v in payload.items() if k not in ("image_url", "image_urls")}
        return endpoint, payload, {**record, "images": proof}
    if stage == "texture":
        source = state["variants"][str(variant)]["mesh"]["task_id"]
        payload = {**prices.retexture_payload(), "input_task_id": source}
        if item.get("texture_prompt"):
            payload["text_style_prompt"] = item["texture_prompt"]
            record = dict(payload)
        else:
            payload["image_style_url"] = uris[0]
            record = {**{k: v for k, v in payload.items() if k != "image_style_url"}, "style_image": proof[0]}
        return prices.RETEXTURE, payload, record
    source = state["variants"][str(variant)]["texture"]["task_id"]
    payload = {"input_task_id": source, "height_meters": float(item["height_m"])}
    return prices.RIGGING, payload, dict(payload)


# ---------------------------------------------------------------- files
def write_once(path: Path, data: bytes) -> str:
    """Writes an original once; an existing file must be byte-identical (originals never change)."""
    digest = hashlib.sha256(data).hexdigest()
    if path.exists():
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ApiError(f"refused to overwrite the different original {path}")
        return digest
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(path.suffix + ".part")
    temp.write_bytes(data)
    temp.replace(path)
    return digest


def image_suffix(data: bytes) -> str:
    if data.startswith(b"\x89PNG"):
        return ".png"
    if data.startswith(b"\xff\xd8"):
        return ".jpg"
    if data[8:12] == b"WEBP":
        return ".webp"
    raise ApiError("thumbnail is not a PNG, JPEG or WebP")


def fetch_results(client: MeshyClient, stage: str, task: dict, out_dir: Path, stem: str) -> tuple[dict, list[str], dict]:
    """Downloads the GLB(s) and thumbnails; returns (files -> sha256, thumbnails, glb info)."""
    files: dict[str, str] = {}
    info: dict = {}
    if stage == "rig":
        glb_url = (task.get("result") or {}).get("rigged_character_glb_url")
    else:
        glb_url = (task.get("model_urls") or {}).get("glb")
    if not glb_url:
        raise ApiError(f"{stem}: task has no GLB url")
    glb = client.download(glb_url, MAX_MODEL_BYTES)
    try:
        info = info_from_bytes(glb).to_dict()
    except GlbError as error:
        raise ApiError(f"{stem}: downloaded GLB rejected: {error}") from None
    name = f"{stem}.glb"
    files[name] = write_once(out_dir / name, glb)
    thumbs = []
    views = task.get("thumbnail_urls") or {}
    urls = [(view, views[view]) for view in THUMB_VIEWS if views.get(view)]
    if not urls and task.get("thumbnail_url"):
        urls = [("front", task["thumbnail_url"])]
    for view, url in urls:
        data = client.download(url, MAX_THUMBNAIL_BYTES)
        thumb = f"{stem}_{view}{image_suffix(data)}"
        files[thumb] = write_once(out_dir / thumb, data)
        thumbs.append(thumb)
    return files, thumbs, info


def write_sums(out_dir: Path, manifest: dict) -> None:
    rows = {}
    for state in manifest.get("items", {}).values():
        records = [r for v in state["variants"].values() for r in v.values()]
        if state.get("rig"):
            records.append(state["rig"])
        for record in records:
            rows.update(record.get("files", {}))
    text = "".join(f"{digest}  {name}\n" for name, digest in sorted(rows.items()))
    temp = out_dir / "SHA256SUMS.tmp"
    temp.write_text(text, encoding="utf-8")
    temp.replace(out_dir / "SHA256SUMS")


def now() -> str:
    return dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds")


# ---------------------------------------------------------------- run
def run_stage(client: MeshyClient, plan: dict, manifest: dict, manifest_path: Path, stage: str,
              todo: list[tuple[dict, int | None, dict | None]]) -> int:
    out_dir = manifest_path.parent
    failures = 0
    for index, (item, variant, record) in enumerate(todo, 1):
        state = item_state(manifest, item["id"])
        stem = f"{item['id']}/{item['id']}_rig" if stage == "rig" else f"{item['id']}/{item['id']}_v{variant}_{stage}"
        label = f"[{index}/{len(todo)}] {stem}"
        try:
            if record and record.get("task_id"):
                endpoint = record["endpoint"]
                print(f"{label}: resuming task {record['task_id']}")
            else:
                endpoint, payload, recorded = build_request(stage, item, state, variant)
                record = {"endpoint": endpoint, "request": recorded, "created": now(), "status": "CREATING"}
                if stage == "rig":
                    state["rig"] = record
                else:
                    state["variants"].setdefault(str(variant), {})[stage] = record
                write_json_atomic(manifest_path, manifest)  # the mark is safe before the POST
                try:
                    task_id = client.create_task(endpoint, payload)
                except ApiError as error:
                    refused = error.code is not None and 400 <= error.code < 500
                    record["status"] = "REFUSED" if refused else "UNRESOLVED"
                    raise
                record.update({"task_id": task_id, "status": "PENDING"})
                write_json_atomic(manifest_path, manifest)  # the id is safe before the wait
                print(f"{label}: created task {task_id}")
            task = client.wait_task(endpoint, record["task_id"])
            files, thumbs, info = fetch_results(client, stage, task, out_dir, stem)
            record.update({"status": "SUCCEEDED", "finished": now(), "files": files, "thumbnails": thumbs,
                           "glb": info, "consumed_credits": task.get("consumed_credits")})
            write_json_atomic(manifest_path, manifest)
            print(f"{label}: ok, {info.get('triangles')} triangles, {task.get('consumed_credits')} credits")
        except ApiError as error:
            failures += 1
            if record is not None:
                record["last_error"] = str(error)[:300]
                if isinstance(error, TaskEnded):
                    record["status"] = "FAILED"
                    record.pop("task_id", None)  # a failed task is refunded; a rerun creates a new one
                write_json_atomic(manifest_path, manifest)
            print(f"{label}: FAIL {error}")
            if unresolved(record):
                print(f"{label}: the create may have been accepted and paid; it is not sent again. Look it up "
                      f"in the Meshy dashboard, then --adopt {record_key(item['id'], stage, variant)}=<task id> "
                      f"or, if no task exists, --abandon {record_key(item['id'], stage, variant)}")
            if error.code in STOP_CODES:
                print("stopping: the API refused the request (input, key, credits or permission)")
                break
    write_sums(out_dir, manifest)
    return failures


def apply_picks(plan: dict, manifest: dict, picks: list[str]) -> None:
    ids = {item["id"] for item in plan["items"]}
    for pick in picks:
        item_id, _, raw = pick.partition("=")
        if item_id not in ids or not raw.isdigit():
            raise PlanError(f"--pick {pick!r}: expected <item id>=<variant number>")
        state = item_state(manifest, item_id)
        if not stage_done(state["variants"].get(raw, {}).get("mesh")):
            raise PlanError(f"--pick {pick!r}: variant {raw} has no finished mesh")
        state["picked"] = int(raw)


def resolve_creates(manifest: dict, adopt: list[str], abandon: list[str]) -> None:
    """The user's answer to an unresolved create: its task id from the Meshy dashboard
    (resumed by the next run, free), or abandoned when no task exists (created again)."""
    for entry in adopt:
        key, _, task_id = entry.partition("=")
        record = find_record(manifest, key)
        if not unresolved(record):
            raise PlanError(f"--adopt {entry!r}: {key} is no unresolved create")
        if not TASK_ID_PATTERN.match(task_id):
            raise PlanError(f"--adopt {entry!r}: expected <key>=<task id>")
        record.update({"task_id": task_id, "status": "PENDING", "adopted": now()})
    for key in abandon:
        record = find_record(manifest, key)
        if not unresolved(record):
            raise PlanError(f"--abandon {key!r}: no unresolved create")
        record.update({"status": "ABANDONED", "abandoned": now()})


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("plan", type=Path, help="batch plan JSON")
    parser.add_argument("--stage", choices=STAGES, help="the stage to run")
    parser.add_argument("--pick", action="append", default=[], help="<item id>=<variant> after the mesh review")
    parser.add_argument("--adopt", action="append", default=[],
                        help="<item>:<stage>:<variant>=<task id> (or <item>:rig=...) for an unresolved create")
    parser.add_argument("--abandon", action="append", default=[],
                        help="<item>:<stage>:<variant> (or <item>:rig): an unresolved create Meshy has no task for")
    parser.add_argument("--only", help="comma-separated item ids")
    parser.add_argument("--dry-run", action="store_true", help="show tasks and credits, send nothing")
    parser.add_argument("--max-credits", type=int, help="hard cap for this run (required to send)")
    parser.add_argument("--out", type=Path, help="output folder (default: the archive)")
    parser.add_argument("--sheet", action="store_true", help="write the contact sheet of the batch")
    args = parser.parse_args(argv)

    try:
        plan = load_plan(args.plan)
    except (PlanError, ValueError) as error:
        print(f"plan rejected: {error}")
        return 2
    out_dir = (args.out or ARCHIVE / f"{plan['date']}_meshy_{plan['batch']}").expanduser()
    manifest_path = out_dir / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {
        "batch": plan["batch"], "plan": str(args.plan), "source": "Meshy API", "prices_read": prices.PRICES_READ}

    if args.pick:
        try:
            apply_picks(plan, manifest, args.pick)
        except PlanError as error:
            print(error)
            return 2
        out_dir.mkdir(parents=True, exist_ok=True)
        write_json_atomic(manifest_path, manifest)
        print("picks saved: " + ", ".join(args.pick))

    if args.adopt or args.abandon:
        try:
            resolve_creates(manifest, args.adopt, args.abandon)
        except PlanError as error:
            print(error)
            return 2
        write_json_atomic(manifest_path, manifest)
        print("resolved: " + ", ".join(args.adopt + args.abandon))

    if args.sheet:
        from contact_sheet import batch_sheet
        print(f"contact sheet: {batch_sheet(manifest, out_dir)}")

    if not args.stage:
        return 0
    only = {token.strip() for token in (args.only or "").split(",") if token.strip()}
    todo = pending(plan, manifest, args.stage, only)
    blocked = [(item, variant) for item, variant, record in todo if unresolved(record)]
    todo = [entry for entry in todo if not unresolved(entry[2])]
    for item, variant in blocked:
        key = record_key(item["id"], args.stage, variant)
        print(f"  {key}: unresolved create, not sent again (--adopt {key}=<task id> or --abandon {key})")
    cost = new_spend(args.stage, todo)
    print(f"stage {args.stage}: {len(todo)} tasks, {cost} new credits (prices read {prices.PRICES_READ})")
    for item, variant, record in todo:
        state = "resume" if record and record.get("task_id") else f"{task_cost(args.stage, item)} credits"
        print(f"  {item['id']} variant {variant}: {state}")
    missing = [name for item, _, _ in todo for name in item["images"] if not resolve_image(name).exists()]
    if missing and args.stage != "rig":
        print("missing reference images: " + ", ".join(sorted(set(missing))))
        return 2
    if args.dry_run or not todo:
        return 1 if blocked and not args.dry_run else 0
    if args.max_credits is None:
        print("refused: a sending run needs --max-credits")
        return 2
    if cost > args.max_credits:
        print(f"refused: {cost} credits exceed --max-credits {args.max_credits}")
        return 2

    client = MeshyClient(read_key())
    try:
        balance = client.balance()
    except ApiError as error:
        print(f"refused: balance unreadable ({error})")
        return 2
    if cost > balance:
        print(f"refused: {cost} credits exceed the balance {balance}")
        return 2
    print(f"balance {balance} credits; sending")
    out_dir.mkdir(parents=True, exist_ok=True)
    write_json_atomic(manifest_path, manifest)
    failures = run_stage(client, plan, manifest, manifest_path, args.stage, todo)
    if args.stage in ("mesh", "texture"):
        from contact_sheet import batch_sheet
        print(f"contact sheet: {batch_sheet(manifest, out_dir)}")
    return 1 if failures or blocked else 0


if __name__ == "__main__":
    sys.exit(main())
