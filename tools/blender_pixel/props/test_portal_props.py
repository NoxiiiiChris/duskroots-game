"""Checks of the element portal set's data (no Blender, no render).

    python3 -m unittest discover -s tools/blender_pixel/props -p "test_portal_props.py"
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import portal_models as models  # noqa: E402
import portal_props  # noqa: E402


class PortalDataTests(unittest.TestCase):
    def test_no_element_colour_looks_like_a_shader_key(self):
        self.assertEqual(portal_props.key_like_colours(), [])

    def test_every_element_has_a_prop_with_veil_decal_and_clusters(self):
        self.assertEqual(set(portal_props.PROPS), set(models.ELEMENTS))
        for element, spec in portal_props.PROPS.items():
            self.assertTrue(spec["veil"], element)
            self.assertTrue(spec["decal"]["glow"], element)
            self.assertTrue(spec["decal"]["image"].endswith(f"symbol_{element}.png"), element)
            self.assertEqual(spec["clusters"], models.STONE_CLUSTERS + len(models.LOOKS[element]) + models.SYMBOL_CLUSTERS
                             + models.EXTRA_CLUSTERS.get(element, 0), element)

    def test_glowing_parts_are_in_the_glow_colours(self):
        for element, parts in models.GLOWING.items():
            for part in parts:
                self.assertIn(list(models.LOOKS[element][part]), portal_props.PROPS[element]["glow"]["colours"])

    def test_every_textured_part_has_a_pattern(self):
        for element, look in models.LOOKS.items():
            for part in look:
                if part in models.TEXTURED:
                    self.assertEqual(portal_props.decor_pattern(element, part).mode, "RGB", (element, part))

    def test_symbols_are_the_ui_symbols_at_their_size(self):
        images = portal_props.symbol_images()
        self.assertEqual(set(images), set(models.ELEMENTS))
        for element, image in images.items():
            self.assertEqual(image.size, (21, 21), element)
            solid = sum(1 for x in range(21) for y in range(21) if image.getpixel((x, y))[3] >= 128)
            self.assertGreater(solid, 40, element)


if __name__ == "__main__":
    unittest.main()
