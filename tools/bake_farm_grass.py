"""Bake stable grass roots from the island UV atlas; leave the model untouched."""
from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

from bake_farm_ground_grid import ASSET, glb_meshes, sample

OUTPUT = ASSET / "farm_grass_roots.json"
SPACING = 0.30


def smooth_noise(x, z, scale):
    x, z = x / scale, z / scale
    ix, iz = math.floor(x), math.floor(z)
    fx, fz = x - ix, z - iz
    fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)

    def value(a, b):
        n = math.sin(a * 127.1 + b * 311.7 + 73.8) * 43758.5453
        return n - math.floor(n)

    return ((1 - fx) * value(ix, iz) + fx * value(ix + 1, iz)) * (1 - fz) + ((1 - fx) * value(ix, iz + 1) + fx * value(ix + 1, iz + 1)) * fz


def rock_near(mesh, x, z, radius=0.16):
    lo, hi = np.array([x - radius, z - radius]), np.array([x + radius, z + radius])
    ids = set()
    for bx in range(math.floor(lo[0]), math.floor(hi[0]) + 1):
        for bz in range(math.floor(lo[1]), math.floor(hi[1]) + 1):
            ids.update(mesh["bins"].get((bx, bz), []))
    if not ids:
        return False
    ids = np.array(list(ids), dtype=int)
    valid = np.all(mesh["high"][ids] >= lo, axis=1) & np.all(mesh["low"][ids] <= hi, axis=1)
    tri = mesh["projected"][ids[valid]] - np.array([x, z])
    if not len(tri):
        return False
    edges = np.roll(tri, -1, axis=1) - tri
    axes = np.stack((-edges[:, :, 1], edges[:, :, 0]), axis=2)
    projection = np.einsum("nvc,nac->nav", tri, axes)
    extent = np.abs(axes).sum(axis=2) * radius
    separated = (projection.min(axis=2) > extent) | (projection.max(axis=2) < -extent)
    return bool((~separated.any(axis=1)).any())


def bake():
    meshes = glb_meshes(ASSET / "farm_island.glb")
    terrain, rocks = meshes["FarmBase_Terrain"], meshes["FarmBase_Rocks_Decor"]
    image = np.asarray(Image.open(ASSET / "farm_island_albedo.jpg").convert("RGB"))
    rng = np.random.default_rng(58417)
    roots = []
    rejects = {"density": 0, "surface": 0, "rock": 0}
    variants = [0, 0, 0]
    for zi in range(math.floor(-27 / SPACING), math.ceil(28 / SPACING)):
        for xi in range(math.floor(-25 / SPACING), math.ceil(24 / SPACING)):
            # Jittered roots plus coherent patches; visual grass never follows cell borders.
            x, z = (xi + rng.uniform(0.06, 0.94)) * SPACING, (zi + rng.uniform(0.06, 0.94)) * SPACING
            field = smooth_noise(x + 15, z - 23, 4.8)
            small = smooth_noise(x - 14, z + 19, 1.35)
            patch = np.clip((field - 0.28) / 0.44, 0.0, 1.0)
            patch = patch * patch * (3.0 - 2.0 * patch)
            density = 0.012 + patch * (0.12 + 0.58 * small)
            if rng.random() > density:
                rejects["density"] += 1
                continue
            point = sample(terrain, x, z)
            if point is None or point[0] < -0.90 or point[1] > 28:
                rejects["surface"] += 1
                continue
            colors = []
            valid = True
            for dx, dz in [(0, 0), (-0.12, 0), (0.12, 0), (0, -0.12), (0, 0.12)]:
                hit = sample(terrain, x + dx, z + dz)
                if hit is None or abs(hit[0] - point[0]) > 0.09:
                    valid = False
                    break
                uv = hit[2]
                color = image[int(np.clip(uv[1] * image.shape[0], 0, image.shape[0] - 1)),
                              int(np.clip(uv[0] * image.shape[1], 0, image.shape[1] - 1))].astype(float) / 255.0
                if color[1] - color[0] < 0.028 or color[1] - color[2] < 0.04:
                    valid = False
                    break
                colors.append(color)
            if not valid:
                rejects["surface"] += 1
                continue
            if rock_near(rocks, x, z):
                rejects["rock"] += 1
                continue
            # Three silhouettes share patches, with tall accents concentrated in lush spots.
            roll = rng.random()
            arrival_distance = math.hypot(x - 3.0, z - 4.0)
            if small > 0.55 and field > 0.42 and roll > 0.80 and point[1] < 15.0 and arrival_distance > 3.0:
                style = 2
            elif roll < 0.43 and small > 0.28 and arrival_distance > 1.4:
                style = 1
            else:
                style = 0
            height = 0.80 + field * 0.25 + rng.uniform(-0.10, 0.10)
            palette = smooth_noise(x + 43, z - 39, 3.0)
            roots.append([round(x, 4), round(point[0] - 0.008, 4), round(z, 4),
                          round(rng.uniform(0, math.tau), 4), round(height, 4),
                          round(0.83 + rng.random() * 0.30, 4), round(rng.random(), 4), style, round(palette, 4)])
            variants[style] += 1
    result = {"version": 2, "seed": 58417, "spacing": SPACING, "source_sha256": hashlib.sha256((ASSET / "farm_island.glb").read_bytes()).hexdigest(),
              "roots": roots, "count": len(roots), "variants": variants, "rejected": rejects}
    OUTPUT.write_text(json.dumps(result, separators=(",", ":")), encoding="utf-8")
    print("FARM_GRASS_ROOTS_BAKED", len(roots), "variants=", variants, rejects, "bytes=", OUTPUT.stat().st_size)


if __name__ == "__main__":
    bake()
