"""Reads a GLB's header and JSON chunk as plain data (nothing in the file is executed).

Used to validate every downloaded model before it is written, and by the intake to
describe a model: triangles, vertices, skins, animations, embedded images, size.
"""

from __future__ import annotations

import json
import struct
from dataclasses import asdict, dataclass, field
from pathlib import Path

GLB_MAGIC = b"glTF"
GLB_VERSION = 2
CHUNK_JSON = 0x4E4F534A
HEADER_BYTES = 12
CHUNK_HEADER_BYTES = 8
MAX_JSON_BYTES = 64 * 1024 * 1024


class GlbError(ValueError):
    pass


@dataclass
class GlbInfo:
    bytes: int
    generator: str
    meshes: int
    triangles: int
    vertices: int
    skins: int
    joints: int
    animations: int
    nodes: int
    materials: int
    images: list[dict] = field(default_factory=list)
    size: list[float] = field(default_factory=list)

    def to_dict(self) -> dict:
        return asdict(self)


def parse_header(head: bytes, total_bytes: int) -> dict:
    """Returns the GLB's JSON chunk. `head` holds at least the header and the whole JSON chunk."""
    if len(head) < HEADER_BYTES + CHUNK_HEADER_BYTES:
        raise GlbError("too short for a GLB")
    magic, version, length = struct.unpack_from("<4sII", head, 0)
    if magic != GLB_MAGIC:
        raise GlbError("not a GLB (magic)")
    if version != GLB_VERSION:
        raise GlbError(f"GLB version {version}, expected {GLB_VERSION}")
    if length != total_bytes:
        raise GlbError(f"GLB declares {length} bytes but has {total_bytes} (truncated or padded)")
    chunk_len, chunk_type = struct.unpack_from("<II", head, HEADER_BYTES)
    if chunk_type != CHUNK_JSON:
        raise GlbError("first chunk is not JSON")
    if chunk_len > MAX_JSON_BYTES or HEADER_BYTES + CHUNK_HEADER_BYTES + chunk_len > len(head):
        raise GlbError("JSON chunk too large or cut off")
    start = HEADER_BYTES + CHUNK_HEADER_BYTES
    try:
        data = json.loads(head[start:start + chunk_len].decode("utf-8"))
    except ValueError:
        raise GlbError("JSON chunk unreadable") from None
    if not isinstance(data, dict):
        raise GlbError("JSON chunk is not an object")
    return data


def describe(gltf: dict, total_bytes: int) -> GlbInfo:
    accessors = gltf.get("accessors", [])
    views = gltf.get("bufferViews", [])
    triangles = vertices = 0
    low = [float("inf")] * 3
    high = [float("-inf")] * 3
    try:
        for mesh in gltf.get("meshes", []):
            for prim in mesh.get("primitives", []):
                position = accessors[prim["attributes"]["POSITION"]]
                vertices += int(position["count"])
                if "min" in position and "max" in position:
                    low = [min(a, float(b)) for a, b in zip(low, position["min"])]
                    high = [max(a, float(b)) for a, b in zip(high, position["max"])]
                if "indices" in prim:
                    triangles += int(accessors[prim["indices"]]["count"]) // 3
                else:
                    triangles += int(position["count"]) // 3
        images = []
        for image in gltf.get("images", []):
            entry = {"mime": image.get("mimeType", "")}
            if "bufferView" in image:
                entry["kib"] = int(views[image["bufferView"]]["byteLength"]) // 1024
            images.append(entry)
    except (KeyError, IndexError, TypeError, ValueError):
        raise GlbError("mesh or image tables malformed") from None
    size = [round(b - a, 3) for a, b in zip(low, high)] if vertices else []
    return GlbInfo(
        bytes=total_bytes,
        generator=str(gltf.get("asset", {}).get("generator", "")),
        meshes=len(gltf.get("meshes", [])),
        triangles=triangles,
        vertices=vertices,
        skins=len(gltf.get("skins", [])),
        joints=sum(len(s.get("joints", [])) for s in gltf.get("skins", [])),
        animations=len(gltf.get("animations", [])),
        nodes=len(gltf.get("nodes", [])),
        materials=len(gltf.get("materials", [])),
        images=images,
        size=size,
    )


def info_from_bytes(data: bytes) -> GlbInfo:
    return describe(parse_header(data, len(data)), len(data))


def info_from_file(path: Path) -> GlbInfo:
    total = path.stat().st_size
    with path.open("rb") as handle:
        head = handle.read(HEADER_BYTES + CHUNK_HEADER_BYTES)
        if len(head) == HEADER_BYTES + CHUNK_HEADER_BYTES:
            chunk_len = struct.unpack_from("<I", head, HEADER_BYTES)[0]
            if chunk_len <= MAX_JSON_BYTES:
                head += handle.read(chunk_len)
    return describe(parse_header(head, total), total)
