"""Recoverable local publication. Registry replacement is the commit point.

Only cooperating CLI writers are serialized. External editors must stay idle.
The durable journal describes partial publication; it is never an approval gate.
"""
from __future__ import annotations

from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import tempfile
import uuid

from importer import ImportFailure, safe_id


def encoded(value) -> bytes:
    return (json.dumps(value, indent=2, ensure_ascii=False) + "\n").encode("utf-8")


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def no_links(path: Path) -> Path:
    if any(p.is_symlink() for p in (path, *path.parents)):
        raise ImportFailure("Promotion refuses symlink paths")
    return path


def sync_directory(path: Path) -> None:
    # Windows has no portable directory fsync via Python's stdlib.
    if os.name != "nt":
        fd = os.open(path, os.O_RDONLY)
        try:
            os.fsync(fd)
        finally:
            os.close(fd)


def atomic_bytes(path: Path, data: bytes) -> None:
    no_links(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent, prefix=".publication-tmp-", delete=False) as output:
            temporary = Path(output.name)
            output.write(data)
            output.flush()
            os.fsync(output.fileno())
        temporary.replace(path)
        sync_directory(path.parent)
    finally:
        if temporary is not None and temporary.exists():
            temporary.unlink()  # Only this invocation's unpublished temporary.


@contextmanager
def writer_lock(registry: Path):
    """OS-owned advisory lock releases even when the owning process dies."""
    path = no_links(registry.parent / ".asset-write.lock")
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a+b") as stream:
        if os.name == "nt":
            import msvcrt
            if path.stat().st_size == 0:
                stream.write(b"0")
                stream.flush()
            stream.seek(0)
            try:
                msvcrt.locking(stream.fileno(), msvcrt.LK_NBLCK, 1)
            except OSError as exc:
                raise ImportFailure("Another asset writer is running") from exc
        else:
            import fcntl
            try:
                fcntl.flock(stream, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError as exc:
                raise ImportFailure("Another asset writer is running") from exc
        try:
            yield
        finally:
            if os.name == "nt":
                stream.seek(0)
                msvcrt.locking(stream.fileno(), msvcrt.LK_UNLCK, 1)
            else:
                fcntl.flock(stream, fcntl.LOCK_UN)


def journal_path(registry: Path) -> Path:
    return no_links(registry.parent / ".promotion-pending.json")


def require_no_pending(registry: Path) -> None:
    if journal_path(registry).exists():
        raise ImportFailure("Pending promotion: repeat its original promote command first")


def frame_hashes(source: Path, candidate: dict) -> dict[str, str]:
    result = {}
    for clip in candidate["clips"].values():
        for name in clip["frames"]:
            path = Path(name)
            if (not isinstance(name, str) or "\\" in name or path.is_absolute()
                    or ".." in path.parts or path.parts[0] != "frames"
                    or path.suffix != ".png"
                    or any(part.startswith(".publication-tmp-") for part in path.parts)):
                raise ImportFailure("Noncanonical promotion frame path")
            relative = path.relative_to("frames").as_posix()
            result[relative] = digest(no_links(source / path).read_bytes())
    if not result:
        raise ImportFailure("No promotion frames")
    return result


def check_bytes(path: Path, allowed: tuple[bytes, ...]) -> bytes:
    data = no_links(path).read_bytes()
    if data not in allowed:
        raise ImportFailure("Publication input changed; retained journal requires manual review")
    return data


def tree_hashes(path: Path) -> dict[str, str]:
    no_links(path)
    files = {}
    for item in path.rglob("*"):
        no_links(item)
        if item.is_file():
            files[item.relative_to(path).as_posix()] = digest(item.read_bytes())
    return files


def publish(registry: Path, source: Path, runtime: Path, request: dict,
            registry_after: dict | None = None, candidate_after: dict | None = None) -> None:
    """Called under writer_lock, after fresh technical validation/review flags.

    Retry uses journal-bound bytes, never new review timestamps or mutable input.
    Existing receipts permit an exact no-op retry, not another activation.
    """
    pending = journal_path(registry)
    receipt = no_links(source / "promotion-receipt.json")
    completed = not pending.exists() and receipt.exists()
    record_path = pending if pending.exists() else receipt
    if record_path.exists():
        plan = json.loads(record_path.read_bytes())
        if (plan.get("schema") != 1 or plan.get("request") != request
                or plan.get("source") != str(source.absolute())
                or plan.get("runtime") != str(runtime.absolute())):
            raise ImportFailure("Pending/recorded promotion differs from this request")
    else:
        no_links(runtime)
        if runtime.exists():
            raise ImportFailure("Runtime destination already exists; never overwritten")
        before_candidate = no_links(source / "candidate.json").read_bytes()
        candidate = json.loads(before_candidate)
        if candidate.get("status") != "staging" or candidate_after is None or registry_after is None:
            raise ImportFailure("Only staging candidates can start a new promotion")
        plan = {
            "schema": 1, "token": uuid.uuid4().hex, "request": request,
            "source": str(source.absolute()), "runtime": str(runtime.absolute()),
            "candidate_before": before_candidate.decode("utf-8"),
            "candidate_after": encoded(candidate_after).decode("utf-8"),
            "registry_before": no_links(registry).read_bytes().decode("utf-8"),
            "registry_after": encoded(registry_after).decode("utf-8"),
            "frames": frame_hashes(source, candidate),
        }
        atomic_bytes(pending, encoded(plan))

    token = safe_id(plan["token"], "transaction token")
    before = plan["candidate_before"].encode("utf-8")
    after = plan["candidate_after"].encode("utf-8")
    reg_before = plan["registry_before"].encode("utf-8")
    reg_after = plan["registry_after"].encode("utf-8")
    check_bytes(source / "candidate.json", (before, after))
    check_bytes(registry, (reg_before, reg_after))
    if frame_hashes(source, json.loads(before)) != plan["frames"]:
        raise ImportFailure("Reviewed source frames changed; refusing recovery")

    # A unique journal-owned stage is never visible to the runtime registry.
    stage = no_links(runtime.parent / (".promotion-" + token))
    marker = encoded({"transaction": token})
    expected = {**plan["frames"], ".promotion-owner.json": digest(marker)}
    if not runtime.exists():
        if completed:
            raise ImportFailure("Completed promotion runtime is missing")
        stage.mkdir(parents=True, exist_ok=True)
        # A killed process may leave its unpublished atomic-write temporary.
        # Only reserved temporaries inside this UUID-journal-owned stage qualify.
        for temporary in stage.rglob(".publication-tmp-*"):
            no_links(temporary)
            if not temporary.is_file():
                raise ImportFailure("Unexpected temporary directory in promotion stage")
            temporary.unlink()
        existing = tree_hashes(stage)
        if any(name not in expected or value != expected[name] for name, value in existing.items()):
            raise ImportFailure("Promotion stage changed; refusing to overwrite")
        if ".promotion-owner.json" not in existing:
            atomic_bytes(stage / ".promotion-owner.json", marker)
        for name, expected_hash in plan["frames"].items():
            if name not in existing:
                data = no_links(source / "frames" / name).read_bytes()
                if digest(data) != expected_hash:
                    raise ImportFailure("Source changed during frame copy")
                atomic_bytes(stage / name, data)
        if tree_hashes(stage) != expected:
            raise ImportFailure("Staged runtime verification failed")
        stage.rename(runtime)
        sync_directory(runtime.parent)
    actual = tree_hashes(runtime)
    # Godot may generate adjacent import metadata after the directory publish.
    # Never treat those engine-owned sidecars as reviewed image bytes.
    for name in plan["frames"]:
        actual.pop(name + ".import", None)
    if actual != expected:
        raise ImportFailure("Published runtime differs from journal; refusing recovery")
    if frame_hashes(source, json.loads(before)) != plan["frames"]:
        raise ImportFailure("Source changed before registry commit; refusing publication")
    if completed:
        check_bytes(source / "candidate.json", (after,))
        check_bytes(registry, (reg_after,))
        return

    # Publish approval metadata before the sole runtime-visible commit point.
    if check_bytes(source / "candidate.json", (before, after)) != after:
        atomic_bytes(source / "candidate.json", after)
    if check_bytes(registry, (reg_before, reg_after)) != reg_after:
        atomic_bytes(registry, reg_after)
    atomic_bytes(receipt, encoded(plan))
    pending.unlink()
    sync_directory(pending.parent)
