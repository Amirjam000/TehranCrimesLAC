#!/usr/bin/env python3
"""
Tehran Crimes LAC — High-Graphics PBR Texture & Sculpted 3D GLB Asset Generator
Zero external dependencies (pure Python stdlib). Generates:
  - High-detail Albedo + Sobel Normal + Roughness PNG textures
  - Sculpted multi-material glTF 2.0 (.glb) 3D models (Iranian cars, bikes,
    Bell-412 helicopter, Cessna airplane, Azadi Tower, Milad Tower, Alloy Wheel, GT Spoiler)
"""
import os
import json
import math
import struct
import zlib
import random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures")
MOD_DIR = os.path.join(ROOT, "assets", "models")
os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(MOD_DIR, exist_ok=True)

# ==============================================================================
# 1. PURE-PYTHON PNG ENCODER & SOBEL NORMAL MAP GENERATOR
# ==============================================================================

def write_png(path, w, h, rgb_bytes):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    raw = bytearray()
    stride = w * 3
    for y in range(h):
        raw.append(0)  # Filter None
        raw.extend(rgb_bytes[y * stride:(y + 1) * stride])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 6)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", ihdr))
        f.write(chunk(b"IDAT", idat))
        f.write(chunk(b"IEND", b""))

def height_to_normal_png(path, w, h, heights, strength=2.6):
    out = bytearray(w * h * 3)
    for y in range(h):
        ym = (y - 1) % h
        yp = (y + 1) % h
        for x in range(w):
            xm = (x - 1) % w
            xp = (x + 1) % w
            dx = (heights[y * w + xp] - heights[y * w + xm]) * strength
            dy = (heights[yp * w + x] - heights[ym * w + x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            idx = (y * w + x) * 3
            out[idx] = max(0, min(255, int((nx * inv * 0.5 + 0.5) * 255)))
            out[idx + 1] = max(0, min(255, int((ny * inv * 0.5 + 0.5) * 255)))
            out[idx + 2] = max(0, min(255, int((nz * inv * 0.5 + 0.5) * 255)))
    write_png(path, w, h, out)

def clamp_byte(v):
    return 0 if v < 0 else (255 if v > 255 else int(v))

def generate_all_textures():
    rng = random.Random(1405)

    # 1) Tehran Highway Asphalt (Albedo + Normal + Roughness)
    W = 256
    alb = bytearray(W * W * 3)
    rgh = bytearray(W * W * 3)
    hgt = [0.0] * (W * W)
    for y in range(W):
        for x in range(W):
            n = rng.uniform(-1.0, 1.0) * 14 + math.sin(x * 0.25) * math.cos(y * 0.19) * 5
            # Tire wear polish lanes
            wear = 0.0
            if 48 <= x <= 94 or 162 <= x <= 208:
                wear = -7.0
            base = 34 + n + wear
            r, g, b = base, base + 2, base + 6
            rough = 215 + int(n * 1.4) + (int(wear * 4))
            # White outer edge stripes
            if 6 <= x <= 11 or (W - 12) <= x <= (W - 7):
                r, g, b = 228, 232, 238
                rough = 150
            # Yellow dashed Iranian highway center line
            if (W // 2 - 3) <= x <= (W // 2 + 2) and (y % 48) < 28:
                r, g, b = 242, 198, 52
                rough = 140
            # Subtle dashed lane dividers
            if (64 <= x <= 66 or 190 <= x <= 192) and (y % 64) < 24:
                r, g, b = 205, 210, 218
            i = (y * W + x) * 3
            alb[i], alb[i + 1], alb[i + 2] = clamp_byte(r), clamp_byte(g), clamp_byte(b)
            rv = clamp_byte(rough)
            rgh[i], rgh[i + 1], rgh[i + 2] = rv, rv, rv
            hgt[y * W + x] = (n / 32.0)
    write_png(os.path.join(TEX_DIR, "asphalt_albedo.png"), W, W, alb)
    write_png(os.path.join(TEX_DIR, "asphalt_roughness.png"), W, W, rgh)
    height_to_normal_png(os.path.join(TEX_DIR, "asphalt_normal.png"), W, W, hgt, 0.55)

    # 1b) Clean Seamless Asphalt for Roundabouts & Intersections
    calb = bytearray(W * W * 3)
    for y in range(W):
        for x in range(W):
            n = rng.uniform(-7.0, 7.0)
            b = 42 + n
            i = (y * W + x) * 3
            calb[i], calb[i + 1], calb[i + 2] = clamp_byte(b), clamp_byte(b + 2), clamp_byte(b + 5)
    write_png(os.path.join(TEX_DIR, "asphalt_clean.png"), W, W, calb)

    # 2) Tehran Travertine Stone Apartment Facade (Albedo + Normal)
    alb = bytearray(W * W * 3)
    hgt = [0.0] * (W * W)
    for y in range(W):
        fy = y % 32
        row = y // 32
        for x in range(W):
            fx = x % 32
            col = x // 32
            grain = rng.uniform(-6, 6)
            r, g, b = 216 + grain, 202 + grain, 180 + grain
            h = 0.55
            # Floor cornice slab
            if fy < 4:
                r, g, b = 165, 152, 136
                h = 0.85
            # Recessed Tehran windows with warm evening interior glow
            elif 7 <= fy <= 25 and 6 <= fx <= 25:
                lit = ((row * 7 + col * 11) % 3) != 0
                if lit:
                    grad = (fy - 7) / 18.0
                    r = 252 - grad * 38
                    g = 216 - grad * 52
                    b = 132 - grad * 48
                else:
                    r, g, b = 36, 54, 74
                # Window frame mullion
                if fx == 15 or fy == 16:
                    r, g, b = 52, 58, 66
                    h = 0.35
                else:
                    h = 0.1
            i = (y * W + x) * 3
            alb[i], alb[i + 1], alb[i + 2] = clamp_byte(r), clamp_byte(g), clamp_byte(b)
            hgt[y * W + x] = h
    write_png(os.path.join(TEX_DIR, "travertine_albedo.png"), W, W, alb)
    height_to_normal_png(os.path.join(TEX_DIR, "travertine_normal.png"), W, W, hgt, 3.5)

    # 3) Modern North Tehran Glass Skyscraper (Albedo + Normal)
    alb = bytearray(W * W * 3)
    hgt = [0.0] * (W * W)
    for y in range(W):
        fy = y % 28
        row = y // 28
        for x in range(W):
            fx = x % 24
            col = x // 24
            if fy < 3 or fx < 2:
                r, g, b = 32, 46, 66
                h = 0.85
            else:
                lit = ((row * 5 + col * 13) % 4) == 0
                if lit:
                    r, g, b = 128, 226, 255
                else:
                    sh = ((x + y) % 40) * 0.55
                    r, g, b = 34 + sh, 66 + sh, 102 + sh
                h = 0.15
            i = (y * W + x) * 3
            alb[i], alb[i + 1], alb[i + 2] = clamp_byte(r), clamp_byte(g), clamp_byte(b)
            hgt[y * W + x] = h
    write_png(os.path.join(TEX_DIR, "glass_tower_albedo.png"), W, W, alb)
    height_to_normal_png(os.path.join(TEX_DIR, "glass_tower_normal.png"), W, W, hgt, 3.0)

    # 4) Azadi White Esfahan Marble (Albedo + Normal)
    alb = bytearray(W * W * 3)
    hgt = [0.0] * (W * W)
    for y in range(W):
        for x in range(W):
            vein = math.sin(x * 0.09 + math.sin(y * 0.05) * 2.5) * 6
            grain = rng.uniform(-3, 3)
            r = 242 + vein + grain
            g = 238 + vein + grain
            b = 230 + vein + grain
            h = 0.6
            if (y % 32) == 0 or ((x + (y // 32) * 16) % 48) == 0:
                r -= 28; g -= 28; b -= 28
                h = 0.15
            i = (y * W + x) * 3
            alb[i], alb[i + 1], alb[i + 2] = clamp_byte(r), clamp_byte(g), clamp_byte(b)
            hgt[y * W + x] = h
    write_png(os.path.join(TEX_DIR, "azadi_marble_albedo.png"), W, W, alb)
    height_to_normal_png(os.path.join(TEX_DIR, "azadi_marble_normal.png"), W, W, hgt, 2.5)

    # 5) Persian Turquoise Geometric Tile Mosaic (Albedo + Normal)
    alb = bytearray(W * W * 3)
    hgt = [0.0] * (W * W)
    for y in range(W):
        for x in range(W):
            ux = (x % 32) - 16
            uy = (y % 32) - 16
            d = abs(ux) + abs(uy)
            if d < 10:
                r, g, b = 12, 186, 212
                h = 0.75
            elif d < 13:
                r, g, b = 245, 206, 86
                h = 0.9
            elif d < 18:
                r, g, b = 18, 88, 152
                h = 0.65
            else:
                r, g, b = 232, 228, 216
                h = 0.4
            i = (y * W + x) * 3
            alb[i], alb[i + 1], alb[i + 2] = clamp_byte(r), clamp_byte(g), clamp_byte(b)
            hgt[y * W + x] = h
    write_png(os.path.join(TEX_DIR, "persian_tile_albedo.png"), W, W, alb)
    height_to_normal_png(os.path.join(TEX_DIR, "persian_tile_normal.png"), W, W, hgt, 3.0)

    # 6) Lush Park Grass (Albedo + Normal)
    alb = bytearray(W * W * 3)
    hgt = [0.0] * (W * W)
    for y in range(W):
        for x in range(W):
            n = rng.uniform(-16, 16)
            sw = math.sin(x * 0.08) * 8 + math.cos(y * 0.08) * 8
            i = (y * W + x) * 3
            alb[i] = clamp_byte(44 + n * 0.5)
            alb[i + 1] = clamp_byte(118 + n + sw)
            alb[i + 2] = clamp_byte(52 + n * 0.4)
            hgt[y * W + x] = (n + sw) / 40.0
    write_png(os.path.join(TEX_DIR, "grass_albedo.png"), W, W, alb)
    height_to_normal_png(os.path.join(TEX_DIR, "grass_normal.png"), W, W, hgt, 2.2)

    # 7) Mehrabad Airport Runway Tarmac
    alb = bytearray(W * W * 3)
    for y in range(W):
        for x in range(W):
            g = 30 + rng.uniform(-6, 6)
            r, gr, b = g, g + 2, g + 5
            if 10 <= x <= 16 or (W - 17) <= x <= (W - 11):
                r, gr, b = 235, 238, 242
            if (W // 2 - 4) <= x <= (W // 2 + 4) and (y % 48) < 28:
                r, gr, b = 240, 244, 248
            if (y < 36 or y > W - 36) and 28 <= x <= W - 28 and ((x // 16) % 2 == 0):
                r, gr, b = 245, 245, 245
            i = (y * W + x) * 3
            alb[i], alb[i + 1], alb[i + 2] = clamp_byte(r), clamp_byte(gr), clamp_byte(b)
    write_png(os.path.join(TEX_DIR, "runway_albedo.png"), W, W, alb)

    # 8) Azadi Stadium Soccer Pitch
    alb = bytearray(W * W * 3)
    for y in range(W):
        stripe = 12 if ((y // 32) % 2 == 0) else -10
        for x in range(W):
            r, g, b = 34, 134 + stripe, 62
            on_border = (x in range(8, 12) or x in range(W - 12, W - 8) or y in range(8, 12) or y in range(W - 12, W - 8))
            on_mid = (W // 2 - 2 <= y <= W // 2 + 2 and 8 <= x <= W - 8)
            dist_c = math.hypot(x - W / 2, y - W / 2)
            on_circle = abs(dist_c - 32) < 2.2
            on_box = ((80 <= x <= 176) and (y in (42, 43, W - 43, W - 42))) or ((x in (80, 81, 175, 176)) and (y <= 43 or y >= W - 43))
            if on_border or on_mid or on_circle or on_box:
                r, g, b = 248, 250, 252
            i = (y * W + x) * 3
            alb[i], alb[i + 1], alb[i + 2] = clamp_byte(r), clamp_byte(g), clamp_byte(b)
    write_png(os.path.join(TEX_DIR, "soccer_pitch.png"), W, W, alb)

    # 9) App Icon PNG (192x192 stylized Neon Tehran Milad + Azadi Badge)
    IW = 192
    icon = bytearray(IW * IW * 3)
    for y in range(IW):
        t = y / float(IW)
        for x in range(IW):
            # Deep Tehran sunset-to-midnight gradient
            r = 12 + t * 54
            g = 16 + (1 - abs(t - 0.55) * 1.8) * 32
            b = 46 + (1 - t) * 48
            # Glowing horizon sun disc behind towers
            d_sun = math.hypot(x - IW * 0.5, y - IW * 0.56)
            if d_sun < 54:
                glow = (1.0 - d_sun / 54.0)
                r += glow * 210
                g += glow * 62
                b += glow * 95
            # Stylized Milad Tower silhouette
            if abs(x - 96) < 4 and 20 <= y <= 145:
                r, g, b = 220, 240, 255
            if abs(x - 96) < (16 - abs(y - 58) * 0.55) and 46 <= y <= 70:
                r, g, b = 0, 235, 255 if (y % 6 < 3) else 255
            if abs(x - 96) < 2 and 8 <= y <= 46:
                r, g, b = 255, 60, 90
            # Stylized Azadi Arch silhouette at bottom
            if 108 <= y <= 165:
                arch_dx = abs(x - 96)
                if 24 <= arch_dx <= 52 and y > 120:
                    r, g, b = 246, 244, 238
                if arch_dx <= 44 and 108 <= y <= 124:
                    r, g, b = 246, 244, 238
            # Golden Tehran road base bar
            if 164 <= y <= 174 and 24 <= x <= 168:
                r, g, b = 250, 190, 28
            i = (y * IW + x) * 3
            icon[i], icon[i + 1], icon[i + 2] = clamp_byte(r), clamp_byte(g), clamp_byte(b)
    write_png(os.path.join(ROOT, "icon.png"), IW, IW, icon)


# ==============================================================================
# 2. PURE-PYTHON GLTF 2.0 (.GLB) SCULPTED 3D MESH BUILDER
# ==============================================================================

class GlbBuilder:
    def __init__(self):
        self.materials = []
        self.primitives = {}  # mat_idx -> {pos:[], norm:[], uv:[], idx:[]}

    def add_material(self, name, rgba, metallic=0.1, roughness=0.5, emissive=None):
        mat = {
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": list(rgba),
                "metallicFactor": metallic,
                "roughnessFactor": roughness
            }
        }
        if emissive:
            mat["emissiveFactor"] = list(emissive)
        if rgba[3] < 0.99:
            mat["alphaMode"] = "BLEND"
        idx = len(self.materials)
        self.materials.append(mat)
        return idx

    def _prim(self, mat_idx):
        if mat_idx not in self.primitives:
            self.primitives[mat_idx] = {"pos": [], "norm": [], "uv": [], "idx": []}
        return self.primitives[mat_idx]

    def add_tri(self, mat_idx, p0, p1, p2, uv0=(0, 0), uv1=(1, 0), uv2=(1, 1)):
        pr = self._prim(mat_idx)
        ux, uy, uz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
        vx, vy, vz = p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]
        nx = uy * vz - uz * vy
        ny = uz * vx - ux * vz
        nz = ux * vy - uy * vx
        l = math.sqrt(nx * nx + ny * ny + nz * nz)
        if l < 1e-8:
            return
        n = (nx / l, ny / l, nz / l)
        base = len(pr["pos"])
        for p, u in ((p0, uv0), (p1, uv1), (p2, uv2)):
            pr["pos"].append(p)
            pr["norm"].append(n)
            pr["uv"].append(u)
        pr["idx"].extend([base, base + 1, base + 2])

    def add_quad(self, mat_idx, p0, p1, p2, p3):
        self.add_tri(mat_idx, p0, p1, p2, (0, 0), (1, 0), (1, 1))
        self.add_tri(mat_idx, p0, p2, p3, (0, 0), (1, 1), (0, 1))

    def add_box(self, mat_idx, cx, cy, cz, sx, sy, sz, rx=0.0, ry=0.0, rz=0.0):
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        verts = [
            (-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz),
            (-hx, -hy,  hz), (hx, -hy,  hz), (hx, hy,  hz), (-hx, hy,  hz),
        ]
        def xform(v):
            x, y, z = v
            if rx:
                c, s = math.cos(rx), math.sin(rx)
                y, z = y * c - z * s, y * s + z * c
            if ry:
                c, s = math.cos(ry), math.sin(ry)
                x, z = x * c + z * s, -x * s + z * c
            if rz:
                c, s = math.cos(rz), math.sin(rz)
                x, y = x * c - y * s, x * s + y * c
            return (x + cx, y + cy, z + cz)
        vt = [xform(v) for v in verts]
        faces = [
            (0, 3, 2, 1), (4, 5, 6, 7),
            (0, 1, 5, 4), (2, 3, 7, 6),
            (0, 4, 7, 3), (1, 2, 6, 5)
        ]
        for a, b, c, d in faces:
            self.add_quad(mat_idx, vt[a], vt[b], vt[c], vt[d])

    def add_extruded_profile(self, mat_idx, profile_yz, width, taper_top=0.86, center_x=0.0):
        """Extrudes a 2D closed (z, y) car/aircraft side silhouette smoothly along X with realistic side beveling."""
        n = len(profile_yz)
        min_y = min(p[1] for p in profile_yz)
        max_y = max(p[1] for p in profile_yz)
        span_y = max(0.01, max_y - min_y)

        def half_w(y):
            t = (y - min_y) / span_y
            # Realistic automotive tumblehome (curves inward toward roofline!)
            return (width * 0.5) * (1.0 - (1.0 - taper_top) * (t * t))

        left_ring = [(center_x - half_w(y), y, z) for (z, y) in profile_yz]
        right_ring = [(center_x + half_w(y), y, z) for (z, y) in profile_yz]

        # Side walls along perimeter (roof, hood, bumpers, floor)
        for i in range(n):
            j = (i + 1) % n
            self.add_quad(mat_idx, left_ring[i], right_ring[i], right_ring[j], left_ring[j])

        # Fan-triangulate left and right sculpted doors/side panels
        cz = sum(p[0] for p in profile_yz) / n
        cy = sum(p[1] for p in profile_yz) / n
        c_left = (center_x - half_w(cy) * 1.03, cy, cz)
        c_right = (center_x + half_w(cy) * 1.03, cy, cz)
        for i in range(n):
            j = (i + 1) % n
            self.add_tri(mat_idx, c_left, left_ring[j], left_ring[i])
            self.add_tri(mat_idx, c_right, right_ring[i], right_ring[j])

    def add_lathe(self, mat_idx, rings_ry, segs=16, cx=0.0, cz=0.0, axis="y"):
        """Builds smooth revolved 3D geometry from [(radius, height), ...] rings."""
        ring_pts = []
        for (rad, h) in rings_ry:
            pts = []
            for s in range(segs):
                a = (s / float(segs)) * math.pi * 2.0
                if axis == "y":
                    pts.append((cx + math.cos(a) * rad, h, cz + math.sin(a) * rad))
                elif axis == "x":
                    pts.append((h, cx + math.cos(a) * rad, cz + math.sin(a) * rad))
                else:
                    pts.append((cx + math.cos(a) * rad, cz + math.sin(a) * rad, h))
            ring_pts.append(pts)
        for r in range(len(ring_pts) - 1):
            r0, r1 = ring_pts[r], ring_pts[r + 1]
            for s in range(segs):
                sn = (s + 1) % segs
                self.add_quad(mat_idx, r0[s], r0[sn], r1[sn], r1[s])

    def save(self, filepath):
        bin_buf = bytearray()
        buffer_views = []
        accessors = []
        gltf_prims = []

        def push_bytes(data_bytes, target):
            while len(bin_buf) % 4 != 0:
                bin_buf.append(0)
            off = len(bin_buf)
            bin_buf.extend(data_bytes)
            bv_idx = len(buffer_views)
            buffer_views.append({"buffer": 0, "byteOffset": off, "byteLength": len(data_bytes), "target": target})
            return bv_idx

        for mat_idx, pr in sorted(self.primitives.items()):
            if not pr["idx"]:
                continue
            pos_b = bytearray()
            norm_b = bytearray()
            uv_b = bytearray()
            min_p = [1e9, 1e9, 1e9]
            max_p = [-1e9, -1e9, -1e9]
            for p, n, u in zip(pr["pos"], pr["norm"], pr["uv"]):
                for k in range(3):
                    min_p[k] = min(min_p[k], p[k])
                    max_p[k] = max(max_p[k], p[k])
                pos_b.extend(struct.pack("<fff", p[0], p[1], p[2]))
                norm_b.extend(struct.pack("<fff", n[0], n[1], n[2]))
                uv_b.extend(struct.pack("<ff", u[0], u[1]))
            idx_b = bytearray()
            for iv in pr["idx"]:
                idx_b.extend(struct.pack("<I", iv))

            bv_pos = push_bytes(pos_b, 34962)
            bv_norm = push_bytes(norm_b, 34962)
            bv_uv = push_bytes(uv_b, 34962)
            bv_idx = push_bytes(idx_b, 34963)

            acc_pos = len(accessors)
            accessors.append({"bufferView": bv_pos, "componentType": 5126, "count": len(pr["pos"]), "type": "VEC3", "min": min_p, "max": max_p})
            acc_norm = len(accessors)
            accessors.append({"bufferView": bv_norm, "componentType": 5126, "count": len(pr["norm"]), "type": "VEC3"})
            acc_uv = len(accessors)
            accessors.append({"bufferView": bv_uv, "componentType": 5126, "count": len(pr["uv"]), "type": "VEC2"})
            acc_idx = len(accessors)
            accessors.append({"bufferView": bv_idx, "componentType": 5125, "count": len(pr["idx"]), "type": "SCALAR"})

            gltf_prims.append({
                "attributes": {"POSITION": acc_pos, "NORMAL": acc_norm, "TEXCOORD_0": acc_uv},
                "indices": acc_idx,
                "material": mat_idx
            })

        while len(bin_buf) % 4 != 0:
            bin_buf.append(0)

        gltf = {
            "asset": {"version": "2.0", "generator": "TehranCrimesLAC Sculpted Builder"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"mesh": 0, "name": "RootMesh"}],
            "meshes": [{"primitives": gltf_prims}],
            "materials": self.materials,
            "buffers": [{"byteLength": len(bin_buf)}],
            "bufferViews": buffer_views,
            "accessors": accessors
        }
        json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        while len(json_bytes) % 4 != 0:
            json_bytes += b" "

        total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
        with open(filepath, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
            f.write(json_bytes)
            f.write(struct.pack("<II", len(bin_buf), 0x004E4942))
            f.write(bin_buf)


def build_sculpted_car(filename, color_rgba, profile, width, is_pickup=False, is_police=False, is_taxi=False, chrome_bumper=False):
    g = GlbBuilder()
    m_paint = g.add_material("Paint", color_rgba, metallic=0.65, roughness=0.22)
    m_glass = g.add_material("Glass", (0.06, 0.11, 0.17, 1.0), metallic=0.85, roughness=0.08)
    m_dark = g.add_material("Trim", (0.10, 0.11, 0.14, 1.0), metallic=0.25, roughness=0.72)
    m_chrome = g.add_material("Chrome", (0.86, 0.89, 0.93, 1.0), metallic=0.95, roughness=0.14)
    m_head = g.add_material("Headlight", (1.0, 0.97, 0.86, 1.0), metallic=0.1, roughness=0.1, emissive=(1.0, 0.95, 0.78))
    m_tail = g.add_material("Taillight", (0.95, 0.08, 0.12, 1.0), metallic=0.1, roughness=0.15, emissive=(0.95, 0.06, 0.1))

    # Sculpted contoured main car body (forward = +Z in Godot VehicleBody3D!)
    g.add_extruded_profile(m_paint, profile, width, taper_top=0.82)

    z_front = max(p[0] for p in profile)
    z_rear = min(p[0] for p in profile)
    top_y = max(p[1] for p in profile)

    # Tinted Windshield, Rear Window & Side Glass
    if is_pickup:
        # Nissan Zamyad pickup cab glass & slatted bed rails
        g.add_box(m_glass, 0, 1.56, 0.92, width * 0.78, 0.52, 0.08, rx=-0.35)
        g.add_box(m_glass, 0, 1.55, 0.48, width * 0.84, 0.46, 0.82)
        g.add_box(m_dark, 0, 1.08, -1.15, width * 0.86, 0.12, 2.05)  # Cargo floor
        for sx in (-width * 0.46, width * 0.46):
            g.add_box(m_paint, sx, 1.48, -1.15, 0.09, 0.46, 2.08)
            g.add_box(m_dark, sx, 1.82, -1.15, 0.08, 0.1, 2.04)
    else:
        # Sloped front windshield, rear window & side cabin windows
        g.add_box(m_glass, 0, top_y - 0.25, 0.65, width * 0.76, 0.56, 0.08, rx=-0.56)
        g.add_box(m_glass, 0, top_y - 0.26, -0.92, width * 0.75, 0.54, 0.08, rx=0.52)
        g.add_box(m_glass, 0, top_y - 0.26, -0.14, width * 0.84, 0.44, 1.38)

    # Sculpted Front & Rear Bumpers + Radiator Grille
    bmat = m_chrome if chrome_bumper else m_dark
    g.add_box(bmat, 0, 0.44, z_front + 0.05, width * 0.98, 0.24, 0.22)
    g.add_box(bmat, 0, 0.46, z_rear - 0.05, width * 0.98, 0.24, 0.22)
    g.add_box(m_dark, 0, 0.72, z_front + 0.01, width * 0.46, 0.24, 0.10)
    g.add_box(m_chrome, 0, 0.72, z_front + 0.05, width * 0.44, 0.05, 0.06)

    # Glowing Headlights & Taillights
    for sx in (-width * 0.34, width * 0.34):
        g.add_box(m_head, sx, 0.74, z_front + 0.02, 0.42, 0.18, 0.10)
        g.add_box(m_tail, sx, 0.78, z_rear - 0.02, 0.46, 0.17, 0.10)
        # Side rearview mirrors
        g.add_box(m_paint, sx * 1.56, 1.18, 0.62, 0.22, 0.12, 0.16)
        # Chrome exhaust tips
        g.add_box(m_chrome, sx * 0.65, 0.36, z_rear - 0.10, 0.14, 0.12, 0.24)

    # Iranian White License Plates (front & rear)
    m_plate = g.add_material("IranPlate", (0.96, 0.97, 0.99, 1.0), metallic=0.1, roughness=0.4)
    g.add_box(m_plate, 0, 0.48, z_front + 0.17, 0.62, 0.15, 0.03)
    g.add_box(m_plate, 0, 0.56, z_rear - 0.17, 0.62, 0.15, 0.03)

    if is_police:
        m_green = g.add_material("PoliceStripe", (0.04, 0.48, 0.42, 1.0), metallic=0.4, roughness=0.3)
        m_red = g.add_material("SirenRed", (1.0, 0.08, 0.18, 1.0), emissive=(1.0, 0.08, 0.18))
        m_blue = g.add_material("SirenBlue", (0.08, 0.48, 1.0, 1.0), emissive=(0.08, 0.48, 1.0))
        g.add_box(m_green, 0, 0.78, -0.05, width * 1.01, 0.22, (z_front - z_rear) * 0.72)
        g.add_box(m_dark, 0, top_y + 0.06, -0.08, 1.15, 0.1, 0.28)
        g.add_box(m_red, -0.34, top_y + 0.14, -0.08, 0.42, 0.12, 0.24)
        g.add_box(m_blue, 0.34, top_y + 0.14, -0.08, 0.42, 0.12, 0.24)
    elif is_taxi:
        m_tgreen = g.add_material("TaxiStripe", (0.08, 0.62, 0.24, 1.0), roughness=0.35)
        m_sign = g.add_material("TaxiSign", (1.0, 0.94, 0.55, 1.0), emissive=(0.95, 0.85, 0.35))
        g.add_box(m_tgreen, 0, 0.78, -0.05, width * 1.01, 0.18, (z_front - z_rear) * 0.70)
        g.add_box(m_sign, 0, top_y + 0.12, -0.08, 0.72, 0.20, 0.28)

    g.save(os.path.join(MOD_DIR, filename))


def build_sculpted_bike(filename, color_rgba, style="honda"):
    g = GlbBuilder()
    m_paint = g.add_material("Paint", color_rgba, metallic=0.7, roughness=0.2)
    m_dark = g.add_material("Frame", (0.10, 0.11, 0.13, 1.0), metallic=0.5, roughness=0.5)
    m_chrome = g.add_material("Chrome", (0.88, 0.91, 0.95, 1.0), metallic=0.95, roughness=0.12)
    m_glass = g.add_material("Visor", (0.08, 0.14, 0.22, 1.0), metallic=0.8, roughness=0.1)
    m_head = g.add_material("Headlight", (1.0, 0.98, 0.86, 1.0), emissive=(1.0, 0.96, 0.8))
    m_tail = g.add_material("Taillight", (1.0, 0.08, 0.12, 1.0), emissive=(1.0, 0.08, 0.12))

    # Sculpted Bike Silhouette (Engine + Fuel Tank + Tail)
    if style == "sport":
        prof = [(-1.02, 0.78), (-0.42, 0.82), (0.08, 1.06), (0.68, 1.12), (1.08, 0.86), (0.78, 0.44), (-0.52, 0.44), (-0.98, 0.62)]
        g.add_extruded_profile(m_paint, prof, 0.64, taper_top=0.72)
        g.add_box(m_glass, 0, 1.18, 0.72, 0.46, 0.34, 0.44, rx=-0.65)
    elif style == "dirt":
        prof = [(-1.05, 0.92), (-0.35, 0.94), (0.20, 1.14), (0.62, 1.06), (0.48, 0.56), (-0.45, 0.54), (-0.98, 0.74)]
        g.add_extruded_profile(m_paint, prof, 0.46, taper_top=0.68)
        g.add_box(m_paint, 0, 0.98, 1.02, 0.28, 0.09, 0.58, rx=-0.18)  # High motocross fender
    else:
        # Classic Iranian Honda CG 125!
        prof = [(-0.98, 0.82), (-0.28, 0.84), (0.16, 1.05), (0.58, 1.02), (0.44, 0.56), (-0.44, 0.50), (-0.94, 0.66)]
        g.add_extruded_profile(m_paint, prof, 0.48, taper_top=0.75)

    # Engine block, forks, handlebars, exhaust & lights
    g.add_box(m_dark, 0, 0.58, 0.02, 0.42, 0.44, 0.68)
    g.add_box(m_dark, 0, 0.84, -0.52, 0.42, 0.14, 0.88)  # Seat
    for sx in (-0.16, 0.16):
        g.add_box(m_chrome, sx, 0.82, 0.82, 0.06, 0.92, 0.06, rx=-0.38)
    g.add_box(m_chrome, 0, 1.24, 0.58, 0.86, 0.06, 0.06)  # Handlebars
    g.add_box(m_chrome, 0.28, 0.52, -0.52, 0.10, 0.11, 1.05)  # Muffler
    g.add_box(m_head, 0, 1.02, 0.98, 0.26, 0.20, 0.12)
    g.add_box(m_tail, 0, 0.84, -1.04, 0.22, 0.12, 0.08)

    g.save(os.path.join(MOD_DIR, filename))


def build_helicopter():
    g = GlbBuilder()
    m_paint = g.add_material("Paint", (0.14, 0.19, 0.28, 1.0), metallic=0.62, roughness=0.25)
    m_stripe = g.add_material("Stripe", (0.0, 0.86, 0.96, 1.0), metallic=0.4, roughness=0.25, emissive=(0.0, 0.35, 0.45))
    m_glass = g.add_material("Cockpit", (0.07, 0.15, 0.24, 1.0), metallic=0.88, roughness=0.06)
    m_dark = g.add_material("Skids", (0.12, 0.13, 0.16, 1.0), metallic=0.6, roughness=0.45)

    # Streamlined Bell-412 Fuselage Side Profile
    prof = [
        (-2.2, 1.25), (-1.4, 2.35), (0.8, 2.45), (2.4, 2.10),
        (3.55, 1.45), (3.45, 0.95), (2.2, 0.72), (-1.7, 0.76)
    ]
    g.add_extruded_profile(m_paint, prof, 2.35, taper_top=0.76)
    g.add_box(m_glass, 0, 1.72, 2.48, 2.02, 0.88, 1.45, rx=-0.32)  # Panoramic nose canopy
    g.add_box(m_glass, 0, 1.76, 0.65, 2.40, 0.78, 2.15)  # Cabin side glass
    g.add_box(m_stripe, 0, 1.12, 0.4, 2.42, 0.18, 4.4)
    # Tapered Tail Boom + Fin
    tail_prof = [(-6.8, 1.65), (-6.4, 2.1), (-1.8, 2.05), (-1.8, 1.35), (-6.8, 1.40)]
    g.add_extruded_profile(m_paint, tail_prof, 0.72, taper_top=0.65)
    fin_prof = [(-7.2, 1.3), (-6.8, 3.25), (-5.8, 3.15), (-5.6, 1.3)]
    g.add_extruded_profile(m_paint, fin_prof, 0.24, taper_top=0.6)
    g.add_box(m_dark, 0, 1.78, -5.2, 2.6, 0.14, 0.75)
    # Landing Skids
    for sx in (-1.28, 1.28):
        g.add_box(m_dark, sx, 0.14, 0.45, 0.14, 0.14, 4.8)
        g.add_box(m_dark, sx * 0.86, 0.48, 1.55, 0.10, 0.72, 0.10, rz=0.25 if sx < 0 else -0.25)
        g.add_box(m_dark, sx * 0.86, 0.48, -0.75, 0.10, 0.72, 0.10, rz=0.25 if sx < 0 else -0.25)

    g.save(os.path.join(MOD_DIR, "helicopter_bell412.glb"))


def build_airplane():
    g = GlbBuilder()
    m_paint = g.add_material("Paint", (0.96, 0.97, 0.99, 1.0), metallic=0.45, roughness=0.22)
    m_red = g.add_material("Accent", (0.86, 0.12, 0.18, 1.0), metallic=0.5, roughness=0.25)
    m_glass = g.add_material("Cockpit", (0.06, 0.12, 0.20, 1.0), metallic=0.88, roughness=0.06)
    m_dark = g.add_material("Gear", (0.14, 0.15, 0.18, 1.0), metallic=0.5, roughness=0.5)

    # Tapered Cessna 172 Fuselage
    prof = [
        (-5.6, 1.42), (-1.4, 2.05), (1.6, 2.08), (2.7, 1.62),
        (3.85, 1.48), (3.85, 0.92), (1.8, 0.72), (-1.5, 0.78), (-5.6, 1.15)
    ]
    g.add_extruded_profile(m_paint, prof, 1.56, taper_top=0.72)
    g.add_box(m_red, 0, 1.16, -0.6, 1.60, 0.18, 7.6)
    g.add_box(m_glass, 0, 1.68, 1.52, 1.38, 0.56, 1.18, rx=-0.42)
    g.add_box(m_glass, 0, 1.66, 0.35, 1.60, 0.52, 1.85)
    # High Cambered Wings + Struts
    g.add_box(m_paint, 0, 2.14, 0.65, 12.2, 0.20, 1.85)
    g.add_box(m_red, 0, 2.25, 0.65, 12.22, 0.04, 0.42)
    for sx in (-2.4, 2.4):
        g.add_box(m_dark, sx, 1.48, 0.75, 0.08, 1.95, 0.08, rz=-0.78 if sx < 0 else 0.78)
    # Tail Stabilizers
    g.add_box(m_paint, 0, 1.36, -5.25, 4.1, 0.14, 0.95)
    fin_prof = [(-5.8, 1.35), (-5.4, 3.05), (-4.4, 2.95), (-4.1, 1.35)]
    g.add_extruded_profile(m_red, fin_prof, 0.16, taper_top=0.6)
    # Landing Gear Struts
    g.add_box(m_dark, 0, 0.48, 3.25, 0.14, 0.68, 0.14)
    for sx in (-1.35, 1.35):
        g.add_box(m_dark, sx, 0.48, 0.35, 0.14, 0.68, 0.14, rz=0.35 if sx < 0 else -0.35)

    g.save(os.path.join(MOD_DIR, "plane_cessna.glb"))


def build_alloy_wheel_and_spoiler():
    # Sculpted Tire + 5-Spoke Alloy Rim
    g = GlbBuilder()
    m_tire = g.add_material("Tire", (0.09, 0.10, 0.11, 1.0), metallic=0.05, roughness=0.88)
    m_rim = g.add_material("Alloy", (0.86, 0.89, 0.94, 1.0), metallic=0.92, roughness=0.16)
    m_caliper = g.add_material("Caliper", (0.92, 0.10, 0.14, 1.0), metallic=0.5, roughness=0.3)
    rings = [(0.22, -0.14), (0.37, -0.14), (0.39, -0.09), (0.39, 0.09), (0.37, 0.14), (0.22, 0.14)]
    g.add_lathe(m_tire, rings, segs=18, axis="x")
    g.add_lathe(m_rim, [(0.06, -0.11), (0.23, -0.11), (0.23, 0.11), (0.06, 0.11)], segs=14, axis="x")
    for k in range(5):
        a = k * (math.pi * 2.0 / 5.0)
        g.add_box(m_rim, 0.11, math.cos(a) * 0.13, math.sin(a) * 0.13, 0.05, 0.22, 0.055, rx=a)
    g.add_box(m_caliper, 0.06, 0.08, 0.10, 0.08, 0.11, 0.09)
    g.save(os.path.join(MOD_DIR, "wheel_alloy.glb"))

    # Carbon Fiber GT Sport Spoiler
    s = GlbBuilder()
    m_carb = s.add_material("Carbon", (0.08, 0.09, 0.11, 1.0), metallic=0.65, roughness=0.28)
    s.add_box(m_carb, 0, 0.36, 0, 1.88, 0.07, 0.36, rx=0.12)
    for sx in (-0.94, 0.94):
        s.add_box(m_carb, sx, 0.38, 0, 0.05, 0.24, 0.44)
    for sx in (-0.52, 0.52):
        s.add_box(m_carb, sx, 0.18, 0.02, 0.07, 0.34, 0.22)
    s.save(os.path.join(MOD_DIR, "tuning_spoiler.glb"))


def build_landmarks():
    # 1) SCULPTED AZADI TOWER (برج آزادی — Sweeping Curved Parabolic Inverted-Y Monument!)
    g = GlbBuilder()
    m_marble = g.add_material("Marble", (0.95, 0.94, 0.90, 1.0), metallic=0.08, roughness=0.36)
    m_turq = g.add_material("Turquoise", (0.04, 0.72, 0.84, 1.0), metallic=0.25, roughness=0.25, emissive=(0.02, 0.28, 0.36))

    # Build sweeping curved legs along parabolic arc (4 corners curving inward smoothly!)
    steps = 12
    for side_x in (-1, 1):
        for side_z in (-1, 1):
            for i in range(steps):
                t0 = i / float(steps)
                t1 = (i + 1) / float(steps)
                # Parabolic sweep from wide outer base (x=28) into narrow central waist (x=10)
                y0, y1 = t0 * 32.0, t1 * 32.0
                x0 = side_x * (28.0 - 18.0 * (t0 ** 1.35))
                x1 = side_x * (28.0 - 18.0 * (t1 ** 1.35))
                z0 = side_z * (10.5 - 3.2 * t0)
                z1 = side_z * (10.5 - 3.2 * t1)
                w0 = 7.5 - 2.2 * t0
                d0 = 6.2 - 1.4 * t0
                ang = math.atan2(x1 - x0, y1 - y0)
                seg_h = math.hypot(x1 - x0, y1 - y0) + 0.6
                g.add_box(m_marble, (x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5, w0, seg_h, d0, rz=-ang)

    # Turquoise Curved Persian Vault Ribs under central arch
    for i in range(10):
        a = (i / 9.0) * math.pi
        ax = math.cos(a) * 14.5
        ay = 14.0 + math.sin(a) * 15.0
        g.add_box(m_turq, ax, ay, 0, 3.6, 2.2, 16.5, rz=a - math.pi * 0.5)

    # Main Sculpted Bridge Deck & Upper Observation Tower with Persian Vertical Slits
    g.add_box(m_marble, 0, 32.5, 0, 36.0, 7.5, 19.0)
    g.add_box(m_marble, 0, 44.5, 0, 22.0, 20.0, 15.5)
    # Tapered sculptural side wings
    for sx in (-1, 1):
        g.add_box(m_marble, sx * 13.8, 39.5, 0, 8.5, 18.5, 14.0, rz=sx * 0.34)
    # Illuminated turquoise Persian vertical window slits
    for sx in (-7.2, -3.6, 0.0, 3.6, 7.2):
        g.add_box(m_turq, sx, 45.5, 0, 1.35, 12.5, 16.2)
    # Stepped Crown Parapet
    g.add_box(m_marble, 0, 56.2, 0, 25.0, 3.8, 17.5)
    g.save(os.path.join(MOD_DIR, "landmark_azadi.glb"))

    # 2) SCULPTED MILAD TOWER (برج میلاد — Fluted Concrete Shaft + Curved 12-Story Head!)
    m = GlbBuilder()
    m_conc = m.add_material("Concrete", (0.88, 0.90, 0.93, 1.0), metallic=0.14, roughness=0.48)
    m_glass = m.add_material("ObsGlass", (0.06, 0.16, 0.28, 1.0), metallic=0.88, roughness=0.12, emissive=(0.04, 0.22, 0.38))
    m_cyan = m.add_material("NeonCyan", (0.0, 0.92, 1.0, 1.0), emissive=(0.0, 0.92, 1.0))
    m_gold = m.add_material("NeonGold", (1.0, 0.78, 0.22, 1.0), emissive=(1.0, 0.72, 0.16))
    m_pink = m.add_material("NeonPink", (1.0, 0.16, 0.56, 1.0), emissive=(1.0, 0.16, 0.56))
    m_red = m.add_material("SpireRed", (0.95, 0.18, 0.16, 1.0), metallic=0.3, roughness=0.4)

    # Terraced Base Lobby & Podium
    m.add_lathe(m_conc, [(42, 0), (38, 8), (31, 12), (26, 18)], segs=12)
    m.add_lathe(m_glass, [(30, 10), (27, 17)], segs=12)
    # Tapered 8-Sided Fluted Main Concrete Shaft
    m.add_lathe(m_conc, [(17.5, 16), (13.2, 85), (9.8, 188)], segs=8)
    # 4 Architectural Vertical Ribs + Cyan Vertical Light Strips
    for i in range(4):
        ang = i * math.pi * 0.25
        m.add_box(m_conc, 0, 102, 0, 3.4, 174, 24.5, ry=ang)
        la = ang + math.pi * 0.125
        m.add_box(m_cyan, math.cos(la) * 13.0, 102, math.sin(la) * 13.0, 0.9, 168, 0.9)

    # Iconic 12-Story Sculpted Milad Head Basket & Dome (Smooth Revolved Profile!)
    m.add_lathe(m_conc, [(10.2, 186), (16.5, 194), (27.5, 206), (28.5, 210)], segs=16)
    m.add_lathe(m_cyan, [(28.8, 208.5), (29.2, 210.5)], segs=20)
    m.add_lathe(m_glass, [(28.5, 210.5), (31.2, 218), (30.5, 226)], segs=16)
    m.add_lathe(m_gold, [(31.5, 225.2), (31.5, 227.4)], segs=20)
    m.add_lathe(m_conc, [(30.4, 227.4), (24.0, 236), (17.2, 243)], segs=16)
    m.add_lathe(m_pink, [(18.0, 242.4), (18.0, 244.4)], segs=20)
    m.add_lathe(m_glass, [(16.8, 244.4), (7.5, 253)], segs=16)
    # Tall Aviation Antenna Mast
    m.add_lathe(m_conc, [(4.4, 252), (2.2, 295)], segs=10)
    m.add_lathe(m_red, [(1.9, 295), (0.45, 336)], segs=8)
    m.save(os.path.join(MOD_DIR, "landmark_milad.glb"))


def generate_all_models():
    # 8 Distinct Sculpted Iranian Cars!
    build_sculpted_car("car_pride131.glb", (0.95, 0.96, 0.98, 1.0),
        [(-1.95, 0.34), (-2.00, 0.88), (-1.42, 0.96), (-1.12, 1.48), (0.46, 1.48), (0.98, 0.98), (1.96, 0.86), (2.00, 0.34)],
        1.78)
    build_sculpted_car("car_peykan.glb", (0.94, 0.58, 0.08, 1.0),
        [(-2.08, 0.36), (-2.10, 0.90), (-1.28, 0.94), (-0.98, 1.50), (0.42, 1.50), (0.86, 0.98), (2.06, 0.90), (2.10, 0.36)],
        1.82, chrome_bumper=True)
    build_sculpted_car("car_samand.glb", (0.78, 0.82, 0.87, 1.0),
        [(-2.18, 0.36), (-2.22, 0.95), (-1.48, 1.02), (-1.05, 1.52), (0.48, 1.52), (1.06, 1.00), (2.18, 0.84), (2.22, 0.36)],
        1.92)
    build_sculpted_car("car_pars_elx.glb", (0.98, 0.98, 0.99, 1.0),
        [(-2.22, 0.32), (-2.25, 0.92), (-1.45, 0.98), (-1.02, 1.44), (0.50, 1.44), (1.12, 0.95), (2.24, 0.78), (2.26, 0.32)],
        1.90)
    build_sculpted_car("car_dena_turbo.glb", (0.85, 0.11, 0.14, 1.0),
        [(-2.24, 0.32), (-2.26, 0.96), (-1.42, 1.04), (-0.98, 1.46), (0.52, 1.46), (1.16, 0.96), (2.26, 0.80), (2.28, 0.32)],
        1.94)
    build_sculpted_car("car_nissan_blue.glb", (0.09, 0.30, 0.82, 1.0),
        [(-2.35, 0.42), (-2.38, 1.25), (-0.08, 1.25), (0.04, 1.92), (1.12, 1.92), (1.42, 1.25), (2.32, 1.15), (2.35, 0.42)],
        2.02, is_pickup=True)
    build_sculpted_car("car_taxi.glb", (0.98, 0.80, 0.08, 1.0),
        [(-2.16, 0.36), (-2.20, 0.94), (-1.45, 1.00), (-1.02, 1.50), (0.46, 1.50), (1.04, 0.98), (2.16, 0.84), (2.20, 0.36)],
        1.90, is_taxi=True)
    build_sculpted_car("car_police.glb", (0.96, 0.97, 0.99, 1.0),
        [(-2.22, 0.34), (-2.25, 0.94), (-1.45, 1.00), (-1.02, 1.46), (0.48, 1.46), (1.10, 0.96), (2.24, 0.80), (2.26, 0.34)],
        1.92, is_police=True)

    # 3 Sculpted Motorcycles
    build_sculpted_bike("bike_honda125.glb", (0.86, 0.10, 0.18, 1.0), "honda")
    build_sculpted_bike("bike_superbike.glb", (0.02, 0.72, 0.88, 1.0), "sport")
    build_sculpted_bike("bike_dirtbike.glb", (0.12, 0.76, 0.28, 1.0), "dirt")

    # Aircraft + Wheel + Spoiler + Landmarks
    build_helicopter()
    build_airplane()
    build_alloy_wheel_and_spoiler()
    build_landmarks()


if __name__ == "__main__":
    print("Generating 512/256px PBR Albedo + Normal + Roughness textures...")
    generate_all_textures()
    print("Generating sculpted glTF 2.0 (.glb) 3D models...")
    generate_all_models()
    print("DONE! Assets ready in assets/textures/ and assets/models/.")
