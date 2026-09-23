"""Offline publication tests. All writes are in isolated synthetic repositories."""
from contextlib import contextmanager, ExitStack
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cli
import promotion as pub
import validator
from importer import ImportFailure


def png() -> bytes:
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    raw = b"".join(b"\0" + (b"\0\0\0\0" if y < 10 else b"\xff\xff\xff\xff") * 32 for y in range(32))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 32, 32, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


@contextmanager
def fixture():
    with tempfile.TemporaryDirectory(prefix="duskroots-promotion-test-") as temporary, ExitStack() as stack:
        root = Path(temporary).resolve()
        assets = root / "game/assets"
        registry = assets / "registry/assets.json"
        source = assets / "staging/fixture-candidate"
        runtime = assets / "runtime/characters/fixture-player/v001"
        for path in (registry.parent / "styles", source):
            path.mkdir(parents=True)
        required = {state: {"frame_count": 1 if state == "idle" else 8, "fps": 8, "loop": state != "action"}
                    for state in validator.REQUIRED_CLIPS}
        (registry.parent / "styles/fixture-style.json").write_bytes(pub.encoded({
            "id": "fixture-style", "version": 1, "character": {"required_clips": required}}))
        registry.write_bytes(pub.encoded({"assets": {"characters:preserved": {"id": "preserved"}},
                                        "active_assets": {"player": "preserved"}}))
        candidate = {"schema_version": 1, "candidate_id": source.name, "asset_id": "fixture-player",
                     "id": "fixture-player", "category": "characters", "domain": "player", "version": "v001",
                     "status": "staging", "format": "image_sequences", "provider": {"name": "synthetic-test"},
                     "style_profile": "fixture-style", "style_profile_version": 1,
                     "frame": {"width": 32, "height": 32, "anchor": [16, 31]},
                     "directions": validator.DIRECTIONS, "clips": {}}
        for state, settings in required.items():
            for direction in validator.DIRECTIONS:
                names = []
                for i in range(settings["frame_count"]):
                    name = f"frames/{state}/{direction}/frame_{i:03d}.png"
                    target = source / name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(png())
                    names.append(name)
                candidate["clips"][f"{state}_{direction}"] = {"frames": names, "fps": 8, "loop": settings["loop"]}
        (source / "candidate.json").write_bytes(pub.encoded(candidate))
        for module, name, value in [(cli, "REPO_ROOT", root), (validator, "REPO_ROOT", root),
                                    (cli, "REGISTRY_PATH", registry), (cli, "STAGING_ROOT", assets / "staging"),
                                    (cli, "RUNTIME_ROOT", assets / "runtime")]:
            stack.enter_context(patch.object(module, name, value))
        args = cli.parser().parse_args(["candidate", "promote", source.name, "--approved-by", "fixture-reviewer",
                                       "--rear-head-reviewed", "--body-preset-reviewed"])
        yield root, registry, source, runtime, args


class PromotionTests(unittest.TestCase):
    def assert_published(self, registry, source, runtime, active="preserved"):
        data = json.loads(registry.read_bytes())
        self.assertEqual(active, data["active_assets"]["player"])
        self.assertEqual({"id": "preserved"}, data["assets"]["characters:preserved"])
        self.assertEqual("approved", data["assets"]["characters:fixture-player"]["status"])
        candidate = json.loads((source / "candidate.json").read_bytes())
        self.assertEqual("approved", candidate["status"])
        self.assertEqual("fixture-reviewer", candidate["approved_by"])
        self.assertEqual(200, len(list(runtime.rglob("*.png"))))
        self.assertTrue((source / "promotion-receipt.json").is_file())
        self.assertFalse(pub.journal_path(registry).exists())

    def test_real_validator_publication_and_exact_retry(self):
        with fixture() as (_, registry, source, runtime, args):
            self.assertTrue(validator.validate_candidate(source)["passed"])
            cli.command_promote(args)
            self.assert_published(registry, source, runtime)
            before = (registry.read_bytes(), (source / "candidate.json").read_bytes(), pub.tree_hashes(runtime))
            cli.command_promote(args)
            self.assertEqual(before, (registry.read_bytes(), (source / "candidate.json").read_bytes(), pub.tree_hashes(runtime)))

    def test_failures_before_and_after_each_publication_write_resume(self):
        points = [".promotion-pending.json", ".promotion-owner.json", "frame_000.png",
                  "candidate.json", "assets.json", "promotion-receipt.json"]
        for point in points:
            for after in (False, True):
                with self.subTest(point=point, after=after), fixture() as (_, registry, source, runtime, args):
                    original = pub.atomic_bytes
                    fired = False
                    def fail(path, data):
                        nonlocal fired
                        trigger = not fired and path.name == point
                        if trigger:
                            fired = True
                            if not after:
                                raise OSError("injected before write")
                        original(path, data)
                        if trigger:
                            raise OSError("injected after write")
                    with patch.object(pub, "atomic_bytes", fail), self.assertRaises(OSError):
                        cli.command_promote(args)
                    self.assertTrue(fired)
                    # Any visible registry publication has complete approved metadata.
                    if "characters:fixture-player" in json.loads(registry.read_bytes())["assets"]:
                        self.assertEqual("approved", json.loads((source / "candidate.json").read_bytes())["status"])
                    cli.command_promote(args)
                    self.assert_published(registry, source, runtime)

    def test_runtime_directory_rename_failure_resumes(self):
        with fixture() as (_, registry, source, runtime, args):
            with patch.object(Path, "rename", side_effect=OSError("injected rename")), self.assertRaises(OSError):
                cli.command_promote(args)
            self.assertFalse(runtime.exists())
            cli.command_promote(args)
            self.assert_published(registry, source, runtime)

    def interrupt_before_registry(self, args, registry):
        original = pub.atomic_bytes
        def fail(path, data):
            if path == registry:
                raise OSError("injected commit failure")
            original(path, data)
        with patch.object(pub, "atomic_bytes", fail), self.assertRaises(OSError):
            cli.command_promote(args)

    def test_changed_registry_never_overwritten_during_recovery(self):
        with fixture() as (_, registry, source, runtime, args):
            self.interrupt_before_registry(args, registry)
            changed = registry.read_bytes() + b" "
            registry.write_bytes(changed)
            with self.assertRaisesRegex(ImportFailure, "input changed"):
                cli.command_promote(args)
            self.assertEqual(changed, registry.read_bytes())
            self.assertTrue(pub.journal_path(registry).exists())

    def test_changed_review_or_activation_refused(self):
        with fixture() as (_, registry, source, runtime, args):
            self.interrupt_before_registry(args, registry)
            args.activate = True
            with self.assertRaisesRegex(ImportFailure, "differs"):
                cli.command_promote(args)
            args.activate = False
            args.approved_by = "different-reviewer"
            with self.assertRaisesRegex(ImportFailure, "differs"):
                cli.command_promote(args)

    def test_source_metadata_and_runtime_mutation_refused(self):
        for target in ("source", "candidate", "runtime"):
            with self.subTest(target=target), fixture() as (_, registry, source, runtime, args):
                self.interrupt_before_registry(args, registry)
                before = registry.read_bytes()
                if target == "source":
                    path = next((source / "frames").rglob("*.png"))
                    path.write_bytes(path.read_bytes() + b"changed")
                elif target == "candidate":
                    path = source / "candidate.json"
                    path.write_bytes(path.read_bytes() + b" ")
                else:
                    next(runtime.rglob("*.png")).write_bytes(b"changed")
                with self.assertRaises(ImportFailure):
                    cli.command_promote(args)
                self.assertEqual(before, registry.read_bytes())

    def test_existing_runtime_preserved(self):
        with fixture() as (_, registry, source, runtime, args):
            runtime.mkdir(parents=True)
            (runtime / "foreign.txt").write_text("preserve")
            before = registry.read_bytes()
            with self.assertRaisesRegex(ImportFailure, "already exists"):
                cli.command_promote(args)
            self.assertEqual("preserve", (runtime / "foreign.txt").read_text())
            self.assertEqual(before, registry.read_bytes())

    def test_pending_transaction_blocks_other_cli_writers(self):
        with fixture() as (_, registry, source, runtime, args):
            self.interrupt_before_registry(args, registry)
            for command in (["candidate", "reject", source.name, "--reason", "test"], ["registry", "import-legacy"]):
                other = cli.parser().parse_args(command)
                with self.assertRaisesRegex(ImportFailure, "Pending promotion"):
                    other.run(other)

    def test_os_lock_rejects_another_writer(self):
        with fixture() as (_, registry, source, runtime, args):
            with pub.writer_lock(registry), self.assertRaisesRegex(ImportFailure, "writer"):
                cli.command_promote(args)
            cli.command_promote(args)
            self.assert_published(registry, source, runtime)

    def test_process_exit_after_commit_recovers_and_releases_lock(self):
        with fixture() as (root, registry, source, runtime, args):
            script = '''
import os,sys
from pathlib import Path
sys.path.insert(0,sys.argv[1])
import cli,promotion,validator
root=Path(sys.argv[2]); cli.REPO_ROOT=validator.REPO_ROOT=root
cli.REGISTRY_PATH=root/'game/assets/registry/assets.json'
cli.STAGING_ROOT=root/'game/assets/staging'; cli.RUNTIME_ROOT=root/'game/assets/runtime'
original=promotion.atomic_bytes
def die(path,data):
    original(path,data)
    if path==cli.REGISTRY_PATH: os._exit(73)
promotion.atomic_bytes=die
args=cli.parser().parse_args(['candidate','promote','fixture-candidate','--approved-by','fixture-reviewer','--rear-head-reviewed','--body-preset-reviewed'])
cli.command_promote(args)
'''
            process = subprocess.run([sys.executable, "-c", script, str(Path(cli.__file__).parent), str(root)], timeout=20)
            self.assertEqual(73, process.returncode)
            self.assertTrue(pub.journal_path(registry).exists())
            cli.command_promote(args)
            self.assert_published(registry, source, runtime)

    def test_activation_is_explicit(self):
        with fixture() as (_, registry, source, runtime, args):
            args.activate = True
            cli.command_promote(args)
            self.assert_published(registry, source, runtime, active="fixture-player")

    def test_crlf_registry_bytes_are_preserved_for_recovery_comparison(self):
        with fixture() as (_, registry, source, runtime, args):
            registry.write_bytes(registry.read_bytes().replace(b"\n", b"\r\n"))
            cli.command_promote(args)
            self.assert_published(registry, source, runtime)

    def test_active_stable_id_requires_explicit_activation(self):
        with fixture() as (_, registry, source, runtime, args):
            data = json.loads(registry.read_bytes())
            data["active_assets"]["player"] = "fixture-player"
            registry.write_bytes(pub.encoded(data))
            before = registry.read_bytes()
            with self.assertRaisesRegex(ImportFailure, "explicit --activate"):
                cli.command_promote(args)
            self.assertEqual(before, registry.read_bytes())
            self.assertFalse(runtime.exists())

    def test_pending_journal_removal_failure_is_idempotent(self):
        with fixture() as (_, registry, source, runtime, args):
            original = Path.unlink
            def fail(path, *a, **kw):
                if path == pub.journal_path(registry):
                    raise OSError("injected journal cleanup")
                return original(path, *a, **kw)
            with patch.object(Path, "unlink", fail), self.assertRaises(OSError):
                cli.command_promote(args)
            before = registry.read_bytes()
            cli.command_promote(args)
            self.assertEqual(before, registry.read_bytes())
            self.assert_published(registry, source, runtime)

    def test_source_change_after_copy_prevents_registry_commit(self):
        with fixture() as (_, registry, source, runtime, args):
            original = pub.atomic_bytes
            changed = False
            before = registry.read_bytes()
            def mutate(path, data):
                nonlocal changed
                original(path, data)
                if not changed and path.suffix == ".png":
                    changed = True
                    frame = source / "frames" / path.relative_to(next(runtime.parent.glob(".promotion-*")))
                    frame.write_bytes(frame.read_bytes() + b"changed")
            with patch.object(pub, "atomic_bytes", mutate), self.assertRaisesRegex(ImportFailure, "Source changed"):
                cli.command_promote(args)
            self.assertEqual(before, registry.read_bytes())
            self.assertEqual("staging", json.loads((source / "candidate.json").read_bytes())["status"])

    def test_import_sidecars_do_not_invalidate_completed_receipt(self):
        with fixture() as (_, registry, source, runtime, args):
            cli.command_promote(args)
            frame = next(runtime.rglob("*.png"))
            Path(str(frame) + ".import").write_text("synthetic engine metadata")
            cli.command_promote(args)
            self.assert_published(registry, source, runtime)

    def test_partial_atomic_temporary_in_owned_stage_is_recoverable(self):
        with fixture() as (_, registry, source, runtime, args):
            with patch.object(Path, "rename", side_effect=OSError("injected rename")), self.assertRaises(OSError):
                cli.command_promote(args)
            stage = next(runtime.parent.glob(".promotion-*"))
            temporary = stage / "idle/.publication-tmp-test"
            temporary.write_bytes(b"interrupted write")
            cli.command_promote(args)
            self.assert_published(registry, source, runtime)
            self.assertFalse((runtime / "idle/.publication-tmp-test").exists())

    def test_symlink_runtime_ancestor_refused(self):
        with fixture() as (root, registry, source, runtime, args):
            other = root / "unrelated"
            other.mkdir()
            runtime.parent.parent.mkdir(parents=True)
            runtime.parent.symlink_to(other, target_is_directory=True)
            with self.assertRaisesRegex(ImportFailure, "symlink"):
                cli.command_promote(args)
            self.assertEqual([], list(other.iterdir()))


if __name__ == "__main__":
    unittest.main()
