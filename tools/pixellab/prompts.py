from __future__ import annotations

import json
from pathlib import Path
from typing import Any


DIRECTIONS = [
    "north", "north-east", "east", "south-east",
    "south", "south-west", "west", "north-west",
]
MAX_SUBJECT_LENGTH = 280


class StyleProfileError(ValueError):
    pass


def load_style_profile(repo_root: Path, style_id: str) -> dict[str, Any]:
    path = repo_root / "game" / "assets" / "registry" / "styles" / f"{style_id}.json"
    try:
        profile = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError as error:
        raise StyleProfileError(f"Unknown style profile: {style_id}") from error
    except json.JSONDecodeError as error:
        raise StyleProfileError(f"Invalid style profile JSON: {path}") from error
    if profile.get("id") != style_id or not isinstance(profile.get("version"), int):
        raise StyleProfileError("Style profile id/version contract is invalid")
    required = profile.get("character", {}).get("required_clips", {})
    if set(required) != {"idle", "walk", "run", "action"}:
        raise StyleProfileError("Character profile must define idle, walk, run and action")
    if profile.get("character", {}).get("directions") != DIRECTIONS:
        raise StyleProfileError("Character profile must define the canonical eight directions")
    presets = profile.get("body_presets")
    if presets is not None:
        default_preset = profile.get("character", {}).get("default_body_preset")
        if not isinstance(presets, dict) or default_preset not in presets:
            raise StyleProfileError("Style profile body-preset contract is invalid")
    reference_sets = profile.get("character", {}).get("reference_sets")
    if reference_sets is not None:
        default_set = profile["character"].get("default_reference_set")
        if not isinstance(reference_sets, dict) or default_set not in reference_sets:
            raise StyleProfileError("Style profile reference-set contract is invalid")
        if set(reference_sets[default_set].get("directions", {})) != set(DIRECTIONS):
            raise StyleProfileError("Default reference set must contain all eight directions")
    return profile


def _subject(description: str) -> str:
    subject = " ".join(description.strip().split())
    if not subject:
        raise StyleProfileError("Character description must not be empty")
    if len(subject) > MAX_SUBJECT_LENGTH:
        raise StyleProfileError(f"Character description exceeds {MAX_SUBJECT_LENGTH} characters")
    return subject


def body_preset(profile: dict[str, Any], preset_id: str | None = None) -> tuple[str, dict[str, Any]]:
    presets = profile.get("body_presets", {})
    resolved = preset_id or profile.get("character", {}).get("default_body_preset", "neutral")
    if not presets:
        return "legacy-unspecified", {"prompt": "", "forbidden": []}
    preset = presets.get(resolved)
    if not isinstance(preset, dict) or not isinstance(preset.get("prompt"), str):
        raise StyleProfileError(f"Unknown body preset: {resolved}")
    return resolved, preset


def compose_character_prompt(
    profile: dict[str, Any],
    description: str,
    body_preset_id: str | None = None,
) -> str:
    subject = _subject(description)
    visual = profile["visual_language"]
    _preset_id, preset = body_preset(profile, body_preset_id)
    anatomy = profile.get("anatomy_contract", {})
    parts = [
        f"{subject}.",
        "Duskroots Rifthollow character.",
        f"{preset.get('edit_prompt', preset['prompt'])}." if preset.get("prompt") else "",
        f"{visual['silhouette']}. {visual['rifts']}. {visual['palette']}.",
        f"{visual['rendering']}. {visual['composition']}.",
    ]
    if anatomy:
        parts.append(
            "Non-negotiable anatomy: "
            f"{anatomy.get('edit_head', anatomy['head'])}. "
            "The selected body preset must visibly change the silhouette in every direction. "
            f"{anatomy['consistency']}."
        )
    forbidden = [*profile["forbidden"], *preset.get("forbidden", [])]
    parts.append(f"Avoid: {', '.join(forbidden)}.")
    prompt = " ".join(part for part in parts if part)
    if len(prompt) > 2000:
        raise StyleProfileError("Composed PixelLab prompt exceeds 2000 characters")
    return prompt


def compose_variant_edit_prompt(
    profile: dict[str, Any],
    description: str,
    body_preset_id: str | None = None,
) -> str:
    subject = _subject(description)
    preset_id, preset = body_preset(profile, body_preset_id)
    anatomy = profile.get("anatomy_contract", {})
    if not anatomy:
        raise StyleProfileError("Multi-view variants require an anatomy contract")
    prompt = (
        f"Create a new {preset_id} variant of the existing Rifthollow across all eight rotations. "
        f"User request: {subject}. Body: {preset.get('edit_prompt', preset['prompt'])}. "
        f"Head: {anatomy.get('edit_head', anatomy['head'])}. "
        "Make the body silhouette visibly different in front, side, three-quarter and rear; "
        "do not only recolor. Preserve identity, palette, rift placement, scale, foot line and handedness."
    )
    if len(prompt) > 1000:
        raise StyleProfileError("Variant edit prompt exceeds PixelLab's 1000-character limit")
    return prompt


def _repository_file(repo_root: Path, relative: str, label: str) -> Path:
    if not isinstance(relative, str) or not relative or relative.startswith(("/", "~")):
        raise StyleProfileError(f"{label} path is missing or unsafe")
    path = (repo_root / relative).resolve()
    if repo_root.resolve() not in path.parents or not path.is_file():
        raise StyleProfileError(f"{label} does not exist inside the repository")
    return path


def curated_reference_set(
    repo_root: Path,
    profile: dict[str, Any],
    reference_set_id: str | None = None,
) -> dict[str, Any]:
    character = profile.get("character", {})
    sets = character.get("reference_sets", {})
    resolved = reference_set_id or character.get("default_reference_set")
    reference = sets.get(resolved) if isinstance(sets, dict) else None
    if not isinstance(reference, dict):
        raise StyleProfileError(f"Unknown reference set: {resolved}")
    direction_paths = reference.get("directions", {})
    if list(direction_paths) != DIRECTIONS:
        raise StyleProfileError("Reference set directions must use canonical order")
    paths = {
        direction: _repository_file(repo_root, direction_paths[direction], f"Reference {direction}")
        for direction in DIRECTIONS
    }
    provenance = _repository_file(repo_root, reference.get("provenance", ""), "Reference provenance")
    provider_character_id = reference.get("provider_character_id")
    if not isinstance(provider_character_id, str) or not provider_character_id:
        raise StyleProfileError("Reference set is missing its provider character id")
    return {
        "id": resolved,
        "label": reference.get("label", resolved),
        "provider": reference.get("provider"),
        "provider_character_id": provider_character_id,
        "provenance": provenance,
        "directions": paths,
    }


def curated_reference_path(repo_root: Path, profile: dict[str, Any]) -> Path:
    if profile.get("character", {}).get("reference_sets"):
        return curated_reference_set(repo_root, profile)["directions"]["south"]
    relative = profile.get("character", {}).get("curated_reference", "")
    return _repository_file(repo_root, relative, "Curated reference")
