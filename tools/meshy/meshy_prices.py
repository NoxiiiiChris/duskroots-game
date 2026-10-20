"""Meshy endpoints, credit prices and the per-kind request defaults of the Duskroots tools.

Prices as read on docs.meshy.ai/en/api/pricing on 2026-10-20. They only feed the dry run and
the credit cap; the charge itself is what each task reports as consumed_credits.
"""

from __future__ import annotations

PRICES_READ = "2026-10-20"

IMAGE_TO_3D = "/openapi/v1/image-to-3d"
MULTI_IMAGE_TO_3D = "/openapi/v1/multi-image-to-3d"
RETEXTURE = "/openapi/v1/retexture"
RIGGING = "/openapi/v1/rigging"

AI_MODEL = "latest"  # meshy-7.1 on 2026-10-20

# Image (or multi-image) to 3D with meshy-7.1/meshy-6.
CREDITS_MESH_ONLY = 20
CREDITS_RETEXTURE = {"2k": 10, "4k": 10, "8k": 15}
CREDITS_RIG = 5
CREDITS_GEOMETRY_SURCHARGE = 5  # geometry_resolution 2k or 4k

KINDS = ("creature", "humanoid", "prop", "tree")

# Triangle targets match the pipeline's caps: props 10k (model_kit), trees 60k (split_sources),
# creatures like the Meshy creature sources in use.
POLYCOUNT = {"creature": 30000, "humanoid": 30000, "prop": 10000, "tree": 60000}
# Meshy rigs bipeds only; quadrupeds get the pipeline's own rig from guide points.
POSE_MODE = {"creature": "", "humanoid": "a-pose", "prop": "", "tree": ""}
RIGGABLE = {"humanoid"}

TEXTURE_RESOLUTION = "2k"
GEOMETRY_RESOLUTIONS = ("standard", "2k", "4k")


def mesh_payload(kind: str, geometry: str) -> dict:
    """The settings of a mesh-only image-to-3D task (the image goes in separately)."""
    payload = {
        "ai_model": AI_MODEL,
        "should_texture": False,
        "should_remesh": True,
        "topology": "triangle",
        "target_polycount": POLYCOUNT[kind],
        "target_formats": ["glb"],
        "multi_view_thumbnails": True,
        "image_enhancement": True,
    }
    if POSE_MODE[kind]:
        payload["pose_mode"] = POSE_MODE[kind]
    if geometry != "standard":
        payload["geometry_resolution"] = geometry
    return payload


def retexture_payload() -> dict:
    """Base colour only: the pipeline's toon material reads nothing else."""
    return {
        "ai_model": AI_MODEL,
        "enable_original_uv": False,
        "enable_pbr": False,
        "texture_resolution": TEXTURE_RESOLUTION,
        "target_formats": ["glb"],
    }


def mesh_cost(geometry: str) -> int:
    return CREDITS_MESH_ONLY + (CREDITS_GEOMETRY_SURCHARGE if geometry != "standard" else 0)


def texture_cost() -> int:
    return CREDITS_RETEXTURE[TEXTURE_RESOLUTION]
