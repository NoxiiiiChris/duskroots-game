"""A rig without rig_setup.plan (the first build, or rig_scheme.py switching to the other rig) must build:
the actions of the Firnhauer and its calf load no gaits then and key every clip on the rest pose (no Blender:
bpy and mathutils are stubbed, the actions modules are imported from copies beside a character.json without
the plan).

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer -p "test_actions_bootstrap.py"
"""
from __future__ import annotations

import importlib.util
import json
import shutil
import sys
import tempfile
import types
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
GAITS_TRAP = 'raise ImportError("the gaits were loaded without rig_setup.plan")\n'


def _stub_blender() -> None:
    sys.modules.setdefault("bpy", types.ModuleType("bpy"))
    mathutils = sys.modules.setdefault("mathutils", types.ModuleType("mathutils"))
    if not hasattr(mathutils, "Vector"):
        mathutils.Vector = tuple


class BootstrapTests(unittest.TestCase):
    def setUp(self) -> None:
        _stub_blender()
        if str(TOOLS) not in sys.path:
            sys.path.insert(0, str(TOOLS))
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)

    def tearDown(self) -> None:
        for name in ("poses", "gaits", "idles", "combat", "frost", "endings", "rest", "herd", "calf_clips",
                     "fh_actions_bootstrap"):
            sys.modules.pop(name, None)
        self.tmp.cleanup()

    def _copy(self, creature: str) -> Path:
        """The creature's modules beside its character.json without the plan, and a gaits.py that fails
        on import; the adult's pose and clip modules where the actions look for them."""
        src = TOOLS / "characters" / creature
        dst = self.root / creature
        dst.mkdir(exist_ok=True)
        for folder, into in ((src, dst), (HERE, self.root / "firnhauer")):
            into.mkdir(exist_ok=True)
            for module in folder.glob("*.py"):
                if not module.name.startswith("test_") and module.name != "gaits.py":
                    shutil.copy(module, into / module.name)
            (into / "gaits.py").write_text(GAITS_TRAP)
        char = json.loads((src / "character.json").read_text())
        del char["rig_setup"]["plan"]
        (dst / "character.json").write_text(json.dumps(char))
        return dst

    def _check(self, creature: str) -> None:
        dst = self._copy(creature)
        spec = importlib.util.spec_from_file_location("fh_actions_bootstrap", dst / "actions.py")
        module = importlib.util.module_from_spec(spec)
        sys.modules[spec.name] = module
        spec.loader.exec_module(module)
        self.assertIsNone(module.gaits)
        self.assertFalse(module.PLANNED)
        keys = module.action_keys()
        anims = json.loads((dst / "character.json").read_text())["animations"]
        self.assertEqual(set(keys), {spec["action"] for spec in anims.values()})
        for spec in anims.values():
            poses = keys[spec["action"]]
            self.assertEqual(len(poses), len(spec["sample_frames"]))
            self.assertTrue(all(pose == {} for pose in poses.values()))
        self.assertEqual(module.planned_frames(), {})

    def test_adult_builds_without_a_plan(self):
        self._check("firnhauer")

    def test_calf_builds_without_a_plan(self):
        self._check("firnhauer_calf")


if __name__ == "__main__":
    unittest.main()
