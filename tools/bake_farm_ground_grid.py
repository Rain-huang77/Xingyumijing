"""Bake aligned 1 m farm cells from island geometry/UVs. No source model edits.

Run with Blender's bundled Python (NumPy + Pillow), then run the Godot verifier.
"""
from __future__ import annotations

import hashlib
import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSET = ROOT / "assets/art/hd2d/farm/mesh/farm_mesh_island_f757"
OUTPUT = ASSET / "farm_ground_grid.json"
MAX_SLOPE = 10.0
MAX_HEIGHT_RANGE = 0.20
ROCK_CLEARANCE = 0.5
SLOPE_CLEARANCE = 0.15
SAMPLES = 9  # Include every corner and shared edge, not only the cell center.


def glb_meshes(path: Path) -> dict:
    raw = path.read_bytes()
    json_size = struct.unpack_from("<I", raw, 12)[0]
    document = json.loads(raw[20:20 + json_size])
    binary = raw[28 + json_size:]
    dtypes = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
    widths = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

    def accessor(index):
        a = document["accessors"][index]
        view = document["bufferViews"][a["bufferView"]]
        dtype = dtypes[a["componentType"]]
        width = widths[a["type"]]
        size = np.dtype(dtype).itemsize
        return np.ndarray((a["count"], width), dtype=dtype, buffer=binary,
                          offset=view.get("byteOffset", 0) + a.get("byteOffset", 0),
                          strides=(view.get("byteStride", size * width), size)).copy()

    meshes = {}
    for node in document["nodes"]:
        if "mesh" not in node:
            continue
        # The island importer applies every object transform before exporting.
        assert not any(key in node for key in ("matrix", "translation", "rotation", "scale")), "Apply island transforms before baking"
        triangles, uvs = [], []
        for primitive in document["meshes"][node["mesh"]]["primitives"]:
            vertices = accessor(primitive["attributes"]["POSITION"])
            indices = accessor(primitive["indices"]).reshape(-1, 3)
            triangles.append(vertices[indices])
            uvs.append(accessor(primitive["attributes"]["TEXCOORD_0"])[indices])
        triangles = np.concatenate(triangles).astype(np.float64)
        uvs = np.concatenate(uvs).astype(np.float64)
        normal = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
        normal /= np.maximum(np.linalg.norm(normal, axis=1)[:, None], 1e-12)
        slopes = np.degrees(np.arccos(np.clip(np.abs(normal[:, 1]), 0, 1)))
        projected = triangles[:, :, [0, 2]]
        low, high = projected.min(axis=1), projected.max(axis=1)
        bins = {}
        for index in range(len(triangles)):
            for x in range(math.floor(low[index, 0]), math.floor(high[index, 0]) + 1):
                for z in range(math.floor(low[index, 1]), math.floor(high[index, 1]) + 1):
                    bins.setdefault((x, z), []).append(index)
        meshes[node["name"]] = {"triangles": triangles, "uvs": uvs, "slopes": slopes,
                                "projected": projected, "low": low, "high": high, "bins": bins}
    return meshes


def sample(mesh: dict, x: float, z: float):
    indices = mesh["bins"].get((math.floor(x), math.floor(z)), [])
    if not indices:
        return None
    tri = mesh["triangles"][indices]
    px, pz = tri[:, :, 0], tri[:, :, 2]
    den = (pz[:, 1] - pz[:, 2]) * (px[:, 0] - px[:, 2]) + (px[:, 2] - px[:, 1]) * (pz[:, 0] - pz[:, 2])
    safe_den = np.where(np.abs(den) > 1e-12, den, 1)
    u = ((pz[:, 1] - pz[:, 2]) * (x - px[:, 2]) + (px[:, 2] - px[:, 1]) * (z - pz[:, 2])) / safe_den
    v = ((pz[:, 2] - pz[:, 0]) * (x - px[:, 2]) + (px[:, 0] - px[:, 2]) * (z - pz[:, 2])) / safe_den
    w = 1 - u - v
    valid = (u >= -1e-7) & (v >= -1e-7) & (w >= -1e-7) & (np.abs(den) > 1e-12)
    if not valid.any():
        return None
    y = u * tri[:, 0, 1] + v * tri[:, 1, 1] + w * tri[:, 2, 1]
    y[~valid] = -np.inf
    k = int(np.argmax(y))
    uv = u[k] * mesh["uvs"][indices[k], 0] + v[k] * mesh["uvs"][indices[k], 1] + w[k] * mesh["uvs"][indices[k], 2]
    return float(y[k]), float(mesh["slopes"][indices[k]]), uv


def overlaps(mesh: dict, x: int, z: int, clearance: float, slope_only=False) -> bool:
    """Exact 2D triangle/expanded square SAT, also retaining thin rock edges."""
    lo = np.array([x - clearance, z - clearance])
    hi = np.array([x + 1 + clearance, z + 1 + clearance])
    ids = set()
    for bx in range(math.floor(lo[0]), math.floor(hi[0]) + 1):
        for bz in range(math.floor(lo[1]), math.floor(hi[1]) + 1):
            ids.update(mesh["bins"].get((bx, bz), []))
    if not ids:
        return False
    ids = np.array(list(ids), dtype=int)
    valid = np.all(mesh["high"][ids] >= lo, axis=1) & np.all(mesh["low"][ids] <= hi, axis=1)
    if slope_only:
        valid &= mesh["slopes"][ids] > MAX_SLOPE
    tri = mesh["projected"][ids[valid]]
    if not len(tri):
        return False
    center, extent = (lo + hi) * 0.5, (hi - lo) * 0.5
    tri = tri - center
    edges = np.roll(tri, -1, axis=1) - tri
    axes = np.stack((-edges[:, :, 1], edges[:, :, 0]), axis=2)
    projection = np.einsum("nvc,nac->nav", tri, axes)
    radius = np.abs(axes) @ extent
    separated = (projection.min(axis=2) > radius + 1e-9) | (projection.max(axis=2) < -radius - 1e-9)
    return bool((~separated.any(axis=1)).any())


def bake():
    meshes = glb_meshes(ASSET / "farm_island.glb")
    terrain, rocks = meshes["FarmBase_Terrain"], meshes["FarmBase_Rocks_Decor"]
    image = np.asarray(Image.open(ASSET / "farm_island_albedo.jpg").convert("RGB"))
    lo = np.floor(terrain["low"].min(axis=0)).astype(int)
    hi = np.ceil(terrain["high"].max(axis=0)).astype(int)
    cells, counts = [], {}
    for z in range(lo[1], hi[1]):
        for x in range(lo[0], hi[0]):
            samples = [sample(terrain, x + dx, z + dz) for dz in np.linspace(0, 1, SAMPLES) for dx in np.linspace(0, 1, SAMPLES)]
            present = [value for value in samples if value is not None]
            if not present:
                continue
            reason = "grass"
            if len(present) != SAMPLES * SAMPLES:
                reason = "edge"
            elif overlaps(rocks, int(x), int(z), ROCK_CLEARANCE):
                reason = "rock"
            elif max(value[1] for value in present) > MAX_SLOPE or max(value[0] for value in present) - min(value[0] for value in present) > MAX_HEIGHT_RANGE or overlaps(terrain, int(x), int(z), SLOPE_CLEARANCE, True):
                reason = "slope"
            else:
                for _, _, uv in samples:
                    color = image[int(np.clip(uv[1] * image.shape[0], 0, image.shape[0] - 1)), int(np.clip(uv[0] * image.shape[1], 0, image.shape[1] - 1))].astype(float) / 255.0
                    if color[1] - color[0] <= 0.025 or color[1] - color[2] <= 0.035:
                        reason = "surface"
                        break
            mean_height = round(float(np.mean([value[0] for value in present])), 5)
            heights = [round(value[0], 5) for value in samples] if reason == "grass" else []
            cells.append({"x": int(x), "z": int(z), "reason": reason, "height": mean_height, "heights": heights,
                          "max_slope": round(max(value[1] for value in present), 3)})
            counts[reason] = counts.get(reason, 0) + 1
    data = {"version": 1, "cell_size": 1.0, "origin": [0.0, 0.0], "samples_per_side": SAMPLES,
            "bounds": [int(lo[0]), int(lo[1]), int(hi[0] - lo[0]), int(hi[1] - lo[1])],
            "max_slope_degrees": MAX_SLOPE, "max_height_range": MAX_HEIGHT_RANGE,
            "rock_clearance": ROCK_CLEARANCE, "slope_clearance": SLOPE_CLEARANCE,
            "source_sha256": hashlib.sha256((ASSET / "farm_island.glb").read_bytes()).hexdigest(),
            "counts": counts, "cells": cells}
    OUTPUT.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("FARM_GROUND_GRID_BAKED", len(cells), counts, OUTPUT.stat().st_size)


if __name__ == "__main__":
    bake()
