#!/usr/bin/env python3
"""
Synthesizes real 512x512 seamless PBR texture sets (Albedo, Normal, Roughness, Emission)
and high-detail Godot 4 Decal textures (Wet Blood Splat, Scorched Blast Crater, Toxic Acid Pool).
"""
import os
import math
import numpy as np
from PIL import Image

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures")
os.makedirs(OUT_DIR, exist_ok=True)


def tileable_noise(size, freq, seed=0):
    rng = np.random.default_rng(seed)
    grid = rng.random((freq, freq), dtype=np.float32)
    coords = np.linspace(0, freq, size, endpoint=False, dtype=np.float32)
    x0 = np.floor(coords).astype(np.int32) % freq
    x1 = (x0 + 1) % freq
    fx = coords - np.floor(coords)
    u = fx * fx * (3.0 - 2.0 * fx)

    y0 = x0[:, None]
    y1 = x1[:, None]
    x0m = x0[None, :]
    x1m = x1[None, :]
    ux = u[None, :]
    uy = u[:, None]

    c00 = grid[y0, x0m]
    c10 = grid[y0, x1m]
    c01 = grid[y1, x0m]
    c11 = grid[y1, x1m]
    nx0 = c00 * (1.0 - ux) + c10 * ux
    nx1 = c01 * (1.0 - ux) + c11 * ux
    return nx0 * (1.0 - uy) + nx1 * uy


def fbm_tileable(size, base_freq=8, octaves=5, seed=0):
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 0.5
    norm = 0.0
    freq = base_freq
    for i in range(octaves):
        acc += tileable_noise(size, min(freq, size), seed + i * 31) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return acc / norm


def height_to_normal(height, strength=4.0):
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    r = ((nx / length) * 0.5 + 0.5) * 255.0
    g = ((ny / length) * 0.5 + 0.5) * 255.0
    b = ((nz / length) * 0.5 + 0.5) * 255.0
    return np.stack([r, g, b], axis=-1).clip(0, 255).astype(np.uint8)


def save_rgb(name, arr):
    Image.fromarray(arr.clip(0, 255).astype(np.uint8), mode="RGB").save(os.path.join(OUT_DIR, name))


def save_rgba(name, arr):
    Image.fromarray(arr.clip(0, 255).astype(np.uint8), mode="RGBA").save(os.path.join(OUT_DIR, name))


def save_gray(name, arr):
    Image.fromarray(arr.clip(0, 255).astype(np.uint8), mode="L").save(os.path.join(OUT_DIR, name))


def gen_asphalt(size=512):
    grain = fbm_tileable(size, 24, 5, seed=11)
    macro = fbm_tileable(size, 6, 4, seed=29)
    cracks_raw = np.abs(fbm_tileable(size, 8, 4, seed=47) - 0.5)
    cracks = np.clip(1.0 - cracks_raw * 24.0, 0.0, 1.0)
    speck = tileable_noise(size, 128, seed=71)

    height = grain * 0.65 + speck * 0.25 - cracks * 0.45
    base = 24.0 + grain * 28.0 + macro * 18.0 + speck * 10.0 - cracks * 18.0
    alb = np.stack([base * 0.96, base * 1.0, base * 1.06], axis=-1)
    rough = np.clip(0.86 - macro * 0.22 + grain * 0.14, 0.35, 0.96) * 255.0

    save_rgb("asphalt_albedo.png", alb)
    save_rgb("asphalt_normal.png", height_to_normal(height, 5.5))
    save_gray("asphalt_roughness.png", rough)


def gen_concrete(size=512):
    n = fbm_tileable(size, 8, 5, seed=101)
    pits = np.clip((tileable_noise(size, 64, seed=113) - 0.78) * 4.5, 0.0, 1.0)
    # Concrete panel seams
    seam = np.zeros((size, size), dtype=np.float32)
    for k in (0, size // 2):
        seam[k:k+3, :] = 1.0
        seam[:, k:k+3] = 1.0
    stain = fbm_tileable(size, 4, 3, seed=137)

    height = n * 0.7 - pits * 0.35 - seam * 0.5
    base = (98.0 + n * 54.0 - stain * 24.0 - pits * 25.0 - seam * 36.0)
    alb = np.stack([base * 0.98, base * 1.0, base * 1.03], axis=-1)
    rough = np.clip(0.76 + (1.0 - n) * 0.2 + pits * 0.12, 0.55, 0.98) * 255.0

    save_rgb("concrete_albedo.png", alb)
    save_rgb("concrete_normal.png", height_to_normal(height, 5.0))
    save_gray("concrete_roughness.png", rough)


def gen_steel(size=512):
    # Brushed directional scratches + rust flecks + panel rivets
    n = fbm_tileable(size, 10, 5, seed=211)
    streak = tileable_noise(size, 64, seed=223)
    streak = np.roll(streak, 1, axis=1) * 0.33 + streak * 0.34 + np.roll(streak, -1, axis=1) * 0.33
    rust_mask = np.clip((fbm_tileable(size, 6, 4, seed=241) - 0.62) * 3.8, 0.0, 1.0)
    seam = np.zeros((size, size), dtype=np.float32)
    seam[0:2, :] = 1.0
    seam[:, 0:2] = 1.0

    height = n * 0.35 + streak * 0.45 + rust_mask * 0.2 - seam * 0.5
    steel_c = np.stack([88.0 + n * 38.0 + streak * 24.0,
                        95.0 + n * 40.0 + streak * 25.0,
                        104.0 + n * 42.0 + streak * 26.0], axis=-1)
    rust_c = np.array([108.0, 48.0, 26.0], dtype=np.float32)
    alb = steel_c * (1.0 - rust_mask[..., None] * 0.65) + rust_c * (rust_mask[..., None] * 0.65)
    alb *= (1.0 - seam[..., None] * 0.35)
    rough = np.clip(0.28 + rust_mask * 0.52 + (1.0 - streak) * 0.18, 0.15, 0.92) * 255.0

    save_rgb("steel_albedo.png", alb)
    save_rgb("steel_normal.png", height_to_normal(height, 4.2))
    save_gray("steel_roughness.png", rough)


def gen_flesh(size=512):
    rot = fbm_tileable(size, 8, 5, seed=307)
    veins = np.clip(1.0 - np.abs(fbm_tileable(size, 14, 4, seed=317) - 0.5) * 20.0, 0.0, 1.0)
    blood = np.clip((fbm_tileable(size, 6, 4, seed=331) - 0.54) * 3.4, 0.0, 1.0)

    height = rot * 0.65 + veins * 0.35
    skin = np.stack([78.0 + rot * 46.0, 92.0 + rot * 42.0, 70.0 + rot * 32.0], axis=-1)
    vein_c = np.array([56.0, 22.0, 32.0], dtype=np.float32)
    blood_c = np.array([92.0, 10.0, 12.0], dtype=np.float32)

    alb = skin * (1.0 - veins[..., None] * 0.45) + vein_c * (veins[..., None] * 0.45)
    alb = alb * (1.0 - blood[..., None] * 0.72) + blood_c * (blood[..., None] * 0.72)
    rough = np.clip(0.62 - blood * 0.42 + rot * 0.12, 0.14, 0.85) * 255.0

    save_rgb("flesh_albedo.png", alb)
    save_rgb("flesh_normal.png", height_to_normal(height, 5.5))
    save_gray("flesh_roughness.png", rough)


def gen_blood_decal(size=512):
    y, x = np.mgrid[-1:1:complex(0, size), -1:1:complex(0, size)]
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    n = fbm_tileable(size, 6, 5, seed=401)
    n2 = fbm_tileable(size, 16, 4, seed=419)

    # Organic splatter rays + droplets around perimeter
    rays = 0.18 * np.sin(ang * 7.0 + 0.8) + 0.12 * np.cos(ang * 13.0 - 1.2) + (n - 0.5) * 0.48
    dist = r + rays
    alpha = np.clip((0.76 - dist) * 7.5, 0.0, 1.0)

    # Satellite blood droplets
    rng = np.random.default_rng(433)
    for _ in range(38):
        da = rng.uniform(0, math.tau)
        dr = rng.uniform(0.55, 0.90)
        rad = rng.uniform(0.018, 0.065)
        dx = x - math.cos(da) * dr
        dy = y - math.sin(da) * dr
        drop = np.clip((rad - np.sqrt(dx * dx + dy * dy)) * 60.0, 0.0, 1.0)
        alpha = np.maximum(alpha, drop)

    thick = np.clip((0.62 - dist) * 2.4, 0.0, 1.0)
    red = 98.0 - thick * 56.0 + n2 * 18.0
    green = 8.0 - thick * 5.0
    blue = 10.0 - thick * 6.0

    rgba = np.stack([red, green, blue, alpha * 242.0], axis=-1)
    height = alpha * (0.65 + n2 * 0.35)
    # ORM texture: R=AO(1.0), G=Roughness(very wet glossy 0.08..0.22), B=Metallic(0.05)
    orm = np.stack([
        np.full((size, size), 255.0),
        (0.10 + (1.0 - thick) * 0.16) * 255.0,
        np.full((size, size), 14.0),
    ], axis=-1)

    save_rgba("decal_blood_albedo.png", rgba)
    save_rgb("decal_blood_normal.png", height_to_normal(height, 6.0))
    save_rgb("decal_blood_orm.png", orm)


def gen_crater_decal(size=512):
    y, x = np.mgrid[-1:1:complex(0, size), -1:1:complex(0, size)]
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    n = fbm_tileable(size, 8, 5, seed=503)
    radial_cracks = np.clip(1.0 - np.abs(np.sin(ang * 11.0 + n * 4.0)) * 5.0, 0.0, 1.0) * np.clip(1.0 - r, 0.0, 1.0)

    dist = r + (n - 0.5) * 0.25
    alpha = np.clip((0.92 - dist) * 4.5, 0.0, 1.0)
    scorch = np.clip(1.0 - dist * 1.1, 0.0, 1.0)

    # Dark charcoal crater with cracked rim
    c = 14.0 + (1.0 - scorch) * 32.0 + n * 16.0 - radial_cracks * 12.0
    rgba = np.stack([c, c * 0.96, c * 0.92, alpha * 248.0], axis=-1)

    # Glowing magma embers near center
    ember_mask = np.clip((0.46 - dist) * 3.0, 0.0, 1.0) * np.clip(n * 1.5 - 0.25 + radial_cracks * 0.8, 0.0, 1.0)
    emi = np.stack([ember_mask * 255.0, ember_mask * 92.0, ember_mask * 16.0], axis=-1)

    # Crater rim raised around r=0.55, depressed in center
    rim = np.exp(-((r - 0.56) ** 2) / 0.018) * 0.8 - np.exp(-(r ** 2) / 0.16) * 0.9
    height = rim + n * 0.25 - radial_cracks * 0.3

    save_rgba("decal_crater_albedo.png", rgba)
    save_rgb("decal_crater_normal.png", height_to_normal(height, 7.5))
    save_rgb("decal_crater_emission.png", emi)


def gen_acid_decal(size=512):
    y, x = np.mgrid[-1:1:complex(0, size), -1:1:complex(0, size)]
    r = np.sqrt(x * x + y * y)
    n = fbm_tileable(size, 7, 4, seed=607)
    dist = r + (n - 0.5) * 0.36
    alpha = np.clip((0.80 - dist) * 6.0, 0.0, 1.0)
    rgba = np.stack([
        np.full((size, size), 72.0) + n * 40.0,
        np.full((size, size), 215.0) + n * 35.0,
        np.full((size, size), 44.0) + n * 24.0,
        alpha * 225.0,
    ], axis=-1)
    emi = np.stack([alpha * 70.0, alpha * 235.0, alpha * 42.0], axis=-1)
    save_rgba("decal_acid_albedo.png", rgba)
    save_rgb("decal_acid_emission.png", emi)


if __name__ == "__main__":
    gen_asphalt()
    gen_concrete()
    gen_steel()
    gen_flesh()
    gen_blood_decal()
    gen_crater_decal()
    gen_acid_decal()
    print(f"[PBR TEXTURES] Generated 19 texture maps in {OUT_DIR}")
