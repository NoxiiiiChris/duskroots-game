"""Offline tests of the Meshy tools: a fake transport, no network, no credits.

    python3 -m unittest discover -s tools/meshy -p "test_*.py"
"""

from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))

import meshy_generate as gen  # noqa: E402
import preview_sheet  # noqa: E402
from glb_info import GlbError, info_from_bytes  # noqa: E402
from meshy_api import ApiError, MeshyClient, Response, check_asset_url  # noqa: E402

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 32


def make_glb(triangles: int = 2, declared_extra: int = 0) -> bytes:
    gltf = {
        "asset": {"version": "2.0", "generator": "test"},
        "accessors": [{"count": 4, "min": [0, 0, 0], "max": [1, 2, 3]}, {"count": triangles * 3}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}],
    }
    chunk = json.dumps(gltf).encode()
    chunk += b" " * (-len(chunk) % 4)
    length = 12 + 8 + len(chunk)
    return struct.pack("<4sII", b"glTF", 2, length + declared_extra) + struct.pack("<II", len(chunk), 0x4E4F534A) + chunk


class FakeTransport:
    """Answers by (method, path prefix); records every request."""

    def __init__(self, routes: dict[tuple[str, str], list[Response]]):
        self.routes = routes
        self.calls: list[tuple[str, str]] = []

    def send(self, method, url, headers, body, timeout):
        self.calls.append((method, url))
        for (m, prefix), answers in self.routes.items():
            if m == method and url.startswith(prefix):
                answer = answers.pop(0) if len(answers) > 1 else answers[0]
                if isinstance(answer, Exception):
                    raise answer
                return answer
        raise AssertionError(f"unexpected {method} {url}")


def ok(data: dict) -> Response:
    return Response(200, json.dumps(data).encode())


class GlbTests(unittest.TestCase):
    def test_counts_and_size(self):
        info = info_from_bytes(make_glb(triangles=5))
        self.assertEqual((info.triangles, info.vertices, info.size), (5, 4, [1.0, 2.0, 3.0]))

    def test_rejects_truncated_and_foreign(self):
        with self.assertRaises(GlbError):
            info_from_bytes(make_glb(declared_extra=4))
        with self.assertRaises(GlbError):
            info_from_bytes(b"PK\x03\x04" + b"\x00" * 40)


class ClientTests(unittest.TestCase):
    def client(self, routes):
        transport = FakeTransport(routes)
        return MeshyClient("k", transport, sleep=lambda s: None), transport

    def test_post_never_retried_after_a_lost_answer(self):
        client, transport = self.client({("POST", "https://api.meshy.ai"): [ConnectionError("reset")]})
        with self.assertRaises(ApiError):
            client.create_task("/openapi/v1/image-to-3d", {})
        self.assertEqual(len(transport.calls), 1)

    def test_post_retried_on_rate_limit_only(self):
        client, transport = self.client({("POST", "https://api.meshy.ai"): [Response(429, b""), ok({"result": "t1"})]})
        self.assertEqual(client.create_task("/openapi/v1/image-to-3d", {}), "t1")
        client, transport = self.client({("POST", "https://api.meshy.ai"): [Response(500, b"")]})
        with self.assertRaises(ApiError):
            client.create_task("/openapi/v1/image-to-3d", {})
        self.assertEqual(len(transport.calls), 1)

    def test_stop_codes_raise_with_code(self):
        client, _ = self.client({("POST", "https://api.meshy.ai"): [Response(402, b"no credits")]})
        with self.assertRaises(ApiError) as caught:
            client.create_task("/x", {})
        self.assertEqual(caught.exception.code, 402)

    def test_host_allowlist(self):
        check_asset_url("https://assets.meshy.ai/a/model.glb")
        for bad in ("http://assets.meshy.ai/x", "https://evil.example/x", "https://meshy.ai.evil.example/x",
                    "https://notmeshy.ai/x"):
            with self.assertRaises(ApiError):
                check_asset_url(bad)


class GenerateTests(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.image = self.tmp / "ref.png"
        self.image.write_bytes(PNG)
        self.plan = self.tmp / "plan.json"
        self.plan.write_text(json.dumps({"batch": "pilot", "date": "2026-10-20", "items": [
            {"id": "beast", "kind": "creature", "images": [str(self.image)], "variants": 2, "height_m": 2.6},
            {"id": "villager", "kind": "humanoid", "images": [str(self.image)], "variants": 1, "height_m": 1.7},
        ]}))
        self.out = self.tmp / "out"
        roots = mock.patch.object(gen, "ALLOWED_IMAGE_ROOTS", [self.tmp])
        roots.start()
        self.addCleanup(roots.stop)

    def run_main(self, *args, transport=None):
        client = MeshyClient("k", transport, sleep=lambda s: None) if transport else None
        with mock.patch.object(gen, "MeshyClient", lambda key: client), \
                mock.patch.object(gen, "read_key", lambda: "k"), \
                mock.patch("contact_sheet.batch_sheet", lambda m, d: d / "sheet.png"):
            return gen.main([str(self.plan), "--out", str(self.out), *args])

    def routes(self, balance=1000):
        task = {"status": "SUCCEEDED", "consumed_credits": 20,
                "model_urls": {"glb": "https://assets.meshy.ai/m.glb"},
                "thumbnail_urls": {"front": "https://assets.meshy.ai/f.png"}}
        return FakeTransport({
            ("GET", "https://api.meshy.ai/openapi/v1/balance"): [ok({"balance": balance})],
            ("POST", "https://api.meshy.ai"): [ok({"result": "t1"}), ok({"result": "t2"}), ok({"result": "t3"})],
            ("GET", "https://api.meshy.ai/openapi/v1/"): [ok(task)],
            ("GET", "https://assets.meshy.ai/m.glb"): [Response(200, make_glb())],
            ("GET", "https://assets.meshy.ai/f.png"): [Response(200, PNG)],
        })

    def test_dry_run_costs_and_sends_nothing(self):
        plan = gen.load_plan(self.plan)
        todo = gen.pending(plan, {}, "mesh", set())
        self.assertEqual(gen.new_spend("mesh", todo), 3 * 20)
        self.assertEqual(self.run_main("--stage", "mesh", "--dry-run"), 0)
        self.assertFalse((self.out / "manifest.json").exists())

    def test_refused_without_or_over_the_cap_and_over_the_balance(self):
        self.assertEqual(self.run_main("--stage", "mesh"), 2)
        self.assertEqual(self.run_main("--stage", "mesh", "--max-credits", "59"), 2)
        transport = self.routes(balance=10)
        self.assertEqual(self.run_main("--stage", "mesh", "--max-credits", "100", transport=transport), 2)
        self.assertFalse(any(m == "POST" for m, _ in transport.calls))

    def test_run_writes_originals_and_resume_creates_nothing_twice(self):
        transport = self.routes()
        self.assertEqual(self.run_main("--stage", "mesh", "--max-credits", "60", transport=transport), 0)
        manifest = json.loads((self.out / "manifest.json").read_text())
        record = manifest["items"]["beast"]["variants"]["1"]["mesh"]
        self.assertEqual(record["status"], "SUCCEEDED")
        self.assertNotIn("image_url", record["request"])  # the image is recorded by hash only
        self.assertTrue((self.out / "beast" / "beast_v1_mesh.glb").exists())
        self.assertIn("beast/beast_v1_mesh.glb", (self.out / "SHA256SUMS").read_text())
        posts = sum(1 for m, _ in transport.calls if m == "POST")
        self.assertEqual(posts, 3)
        transport2 = self.routes()
        self.assertEqual(self.run_main("--stage", "mesh", "--max-credits", "60", transport=transport2), 0)
        self.assertFalse(any(m == "POST" for m, _ in transport2.calls))

    def test_created_task_is_resumed_not_recreated(self):
        manifest = {"items": {"beast": {"picked": None, "variants": {"1": {"mesh": {
            "endpoint": "/openapi/v1/image-to-3d", "task_id": "old", "status": "PENDING"}}}}}}
        self.out.mkdir()
        (self.out / "manifest.json").write_text(json.dumps(manifest))
        plan = gen.load_plan(self.plan)
        todo = gen.pending(plan, manifest, "mesh", {"beast"})
        self.assertEqual(gen.new_spend("mesh", todo), 20)  # variant 1 is paid, variant 2 is new

    def posts(self, transport):
        return sum(1 for m, _ in transport.calls if m == "POST")

    def mesh_record(self, variant="1"):
        manifest = json.loads((self.out / "manifest.json").read_text())
        return manifest["items"]["beast"]["variants"][variant]["mesh"]

    def test_lost_create_answer_is_never_sent_again_across_starts(self):
        first = self.routes()
        first.routes[("POST", "https://api.meshy.ai")] = [ConnectionError("reset"), ok({"result": "t2"})]
        self.assertEqual(self.run_main("--stage", "mesh", "--only", "beast", "--max-credits", "40",
                                       transport=first), 1)
        self.assertEqual(self.posts(first), 2)
        self.assertEqual(self.mesh_record()["status"], "UNRESOLVED")
        self.assertNotIn("task_id", self.mesh_record())
        self.assertEqual(self.mesh_record("2")["status"], "SUCCEEDED")
        second = self.routes()
        self.assertEqual(self.run_main("--stage", "mesh", "--only", "beast", "--max-credits", "40",
                                       transport=second), 1)
        self.assertEqual(self.posts(second), 0)
        self.assertEqual(self.run_main("--adopt", "beast:mesh:1=0193bfc5-ee4f"), 0)
        third = self.routes()
        self.assertEqual(self.run_main("--stage", "mesh", "--only", "beast", "--max-credits", "0",
                                       transport=third), 0)
        self.assertEqual(self.posts(third), 0)
        self.assertEqual(self.mesh_record()["status"], "SUCCEEDED")

    def test_create_cut_off_mid_request_is_never_sent_again(self):
        manifest = {"items": {"beast": {"picked": None, "variants": {"1": {"mesh": {
            "endpoint": "/openapi/v1/image-to-3d", "status": "CREATING"}}}}}}
        self.out.mkdir()
        (self.out / "manifest.json").write_text(json.dumps(manifest))
        transport = self.routes()
        self.assertEqual(self.run_main("--stage", "mesh", "--only", "beast", "--max-credits", "20",
                                       transport=transport), 1)
        self.assertEqual(self.posts(transport), 1)  # variant 2 only
        self.assertEqual(self.mesh_record()["status"], "CREATING")

    def test_server_error_on_create_stays_unresolved_and_a_refusal_may_be_resent(self):
        transport = self.routes()
        transport.routes[("POST", "https://api.meshy.ai")] = [Response(502, b""), Response(402, b"no credits")]
        self.assertEqual(self.run_main("--stage", "mesh", "--only", "beast", "--max-credits", "40",
                                       transport=transport), 1)
        self.assertEqual(self.mesh_record()["status"], "UNRESOLVED")
        self.assertEqual(self.mesh_record("2")["status"], "REFUSED")  # 402 stopped the run
        again = self.routes()
        self.assertEqual(self.run_main("--stage", "mesh", "--only", "beast", "--max-credits", "20",
                                       transport=again), 1)
        self.assertEqual(self.posts(again), 1)  # the refused variant 2, never variant 1
        self.assertEqual(self.mesh_record("2")["status"], "SUCCEEDED")

    def test_abandon_allows_a_new_create_and_only_unresolved_creates_resolve(self):
        transport = self.routes()
        transport.routes[("POST", "https://api.meshy.ai")] = [ConnectionError("reset"), ok({"result": "t2"})]
        self.run_main("--stage", "mesh", "--only", "beast", "--max-credits", "40", transport=transport)
        self.assertEqual(self.run_main("--adopt", "beast:mesh:2=0193bfc5-ee4f"), 2)  # variant 2 succeeded
        self.assertEqual(self.run_main("--adopt", "beast:mesh:1=bad id"), 2)
        self.assertEqual(self.run_main("--abandon", "beast:mesh:1"), 0)
        again = self.routes()
        self.assertEqual(self.run_main("--stage", "mesh", "--only", "beast", "--max-credits", "20",
                                       transport=again), 0)
        self.assertEqual(self.posts(again), 1)

    def test_pick_needs_a_finished_mesh_and_texture_follows_the_pick(self):
        self.assertEqual(self.run_main("--pick", "beast=1"), 2)
        transport = self.routes()
        self.run_main("--stage", "mesh", "--max-credits", "60", transport=transport)
        self.assertEqual(self.run_main("--pick", "beast=2"), 0)
        manifest = json.loads((self.out / "manifest.json").read_text())
        todo = gen.pending(gen.load_plan(self.plan), manifest, "texture", set())
        self.assertEqual([(i["id"], v) for i, v, _ in todo], [("beast", 2)])
        self.assertEqual(gen.pending(gen.load_plan(self.plan), manifest, "rig", set()), [])

    def test_existing_original_is_never_overwritten(self):
        target = self.tmp / "a.glb"
        gen.write_once(target, b"one")
        with self.assertRaises(ApiError):
            gen.write_once(target, b"two")

    def test_image_outside_allowed_roots_is_refused(self):
        outside = Path(tempfile.mkdtemp()) / "x.png"
        outside.write_bytes(PNG)
        from meshy_api import image_data_uri
        with self.assertRaises(ApiError):
            image_data_uri(outside, [self.tmp])

    def test_plan_validation(self):
        bad = self.tmp / "bad.json"
        bad.write_text(json.dumps({"batch": "Pilot!", "date": "2026-10-20", "items": []}))
        with self.assertRaises(gen.PlanError):
            gen.load_plan(bad)


class PreviewTests(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.out = self.tmp / "preview"
        self.renders = 0

    def glb(self, folder: str, triangles: int) -> Path:
        path = self.tmp / folder / "model.glb"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(make_glb(triangles=triangles))
        return path

    def fake_blender(self, command, **_):
        self.renders += 1
        views_dir = Path(command[-1])
        views_dir.mkdir(parents=True, exist_ok=True)
        for view in preview_sheet.VIEW_NAMES:
            (views_dir / f"{view}.png").write_bytes(PNG)
        return mock.Mock(returncode=0, stderr="")

    def run_sheet(self, *paths: Path) -> list:
        rows = []
        with mock.patch.object(preview_sheet.subprocess, "run", self.fake_blender), \
                mock.patch.object(preview_sheet, "build_sheet", lambda r, target, *a: rows.extend(r) or target):
            self.assertEqual(preview_sheet.main(["--out", str(self.out), *map(str, paths)]), 0)
        return rows

    def test_same_stem_other_model_is_rendered_anew_and_captioned_by_hash(self):
        first, second = self.glb("a", 2), self.glb("b", 5)
        rows = self.run_sheet(first, second)
        self.assertEqual(self.renders, 2)
        self.assertNotEqual(rows[0][1][0].parent, rows[1][1][0].parent)
        self.assertIn("sha ", rows[1][0])

    def test_unchanged_model_reuses_its_views_and_a_changed_one_does_not(self):
        path = self.glb("a", 2)
        self.run_sheet(path)
        self.run_sheet(path)
        self.assertEqual(self.renders, 1)
        path.write_bytes(make_glb(triangles=7))
        rows = self.run_sheet(path)
        self.assertEqual(self.renders, 2)
        self.assertIn("7 triangles", rows[0][0])


if __name__ == "__main__":
    unittest.main()
