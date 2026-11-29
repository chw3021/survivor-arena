# -*- coding: utf-8 -*-
"""Generate 32x32 cultist-themed pixel augment/weapon icons (nearest-neighbor friendly)."""
from __future__ import annotations

from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets" / "icons" / "augments"
WEAPON_OUT = Path(__file__).resolve().parents[1] / "assets" / "icons"
BG_OUT = Path(__file__).resolve().parents[1] / "assets" / "ui"

# Cultist palette (not TFT gold/purple hex frames)
TRANSPARENT = (0, 0, 0, 0)
INK = (28, 18, 20, 255)
ASH = (120, 108, 102, 255)
BONE = (220, 205, 185, 255)
BLOOD = (160, 36, 42, 255)
EMBER = (196, 110, 48, 255)
VOID = (42, 24, 48, 255)
RITUAL = (140, 70, 150, 255)
PALE = (236, 224, 210, 255)
SOOT = (18, 12, 14, 255)
MOSS = (70, 110, 72, 255)
STEEL = (150, 155, 162, 255)
CYAN = (70, 150, 170, 255)


def new_img() -> Image.Image:
    return Image.new("RGBA", (32, 32), TRANSPARENT)


def px(img: Image.Image, x: int, y: int, c) -> None:
    if 0 <= x < 32 and 0 <= y < 32:
        img.putpixel((x, y), c)


def fill_rect(img, x0, y0, x1, y1, c) -> None:
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px(img, x, y, c)


def hline(img, x0, x1, y, c) -> None:
    for x in range(x0, x1 + 1):
        px(img, x, y, c)


def vline(img, x, y0, y1, c) -> None:
    for y in range(y0, y1 + 1):
        px(img, x, y, c)


def circle(img, cx, cy, r, c, fill=False) -> None:
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if fill:
                if d2 <= r * r:
                    px(img, x, y, c)
            else:
                if abs(d2 - r * r) <= r:
                    px(img, x, y, c)


def diamond(img, cx, cy, r, c) -> None:
    for y in range(-r, r + 1):
        for x in range(-r, r + 1):
            if abs(x) + abs(y) == r:
                px(img, cx + x, cy + y, c)


def frame_for_tier(img: Image.Image, tier: str) -> None:
    """Unique cult seal frames - ash ring / ember square / void diamond. Not TFT crests."""
    if tier == "silver":
        circle(img, 15, 15, 14, ASH)
        circle(img, 15, 15, 13, SOOT, fill=True)
        circle(img, 15, 15, 13, ASH)
    elif tier == "gold":
        fill_rect(img, 2, 2, 29, 29, SOOT)
        hline(img, 2, 29, 2, EMBER)
        hline(img, 2, 29, 29, EMBER)
        vline(img, 2, 2, 29, EMBER)
        vline(img, 29, 2, 29, EMBER)
        px(img, 2, 2, BLOOD)
        px(img, 29, 2, BLOOD)
        px(img, 2, 29, BLOOD)
        px(img, 29, 29, BLOOD)
    elif tier == "prism":
        fill_rect(img, 3, 3, 28, 28, SOOT)
        diamond(img, 15, 15, 14, RITUAL)
        diamond(img, 15, 15, 13, VOID)
        diamond(img, 15, 15, 12, RITUAL)
    elif tier == "weapon":
        fill_rect(img, 1, 1, 30, 30, SOOT)
        hline(img, 1, 30, 1, BLOOD)
        hline(img, 1, 30, 30, BLOOD)
        vline(img, 1, 1, 30, BLOOD)
        vline(img, 30, 1, 30, BLOOD)
    else:
        # basic / support
        fill_rect(img, 3, 3, 28, 28, SOOT)
        hline(img, 3, 28, 3, BONE)
        hline(img, 3, 28, 28, BONE)
        vline(img, 3, 3, 28, BONE)
        vline(img, 28, 3, 28, BONE)


def glyph_cross(img, c=BONE) -> None:
    hline(img, 10, 21, 15, c)
    vline(img, 15, 8, 23, c)
    hline(img, 13, 17, 10, c)


def glyph_eye(img, c=BONE) -> None:
    for x, y in [(11, 15), (12, 14), (13, 13), (14, 13), (15, 13), (16, 13), (17, 13), (18, 14), (19, 15),
                 (12, 16), (13, 17), (14, 17), (15, 17), (16, 17), (17, 16), (18, 15)]:
        px(img, x, y, c)
    fill_rect(img, 14, 14, 16, 16, BLOOD)


def glyph_flame(img, c=EMBER) -> None:
    pts = [(15, 8), (14, 10), (16, 10), (13, 13), (17, 13), (12, 16), (18, 16), (13, 19), (17, 19), (15, 22)]
    for x, y in pts:
        px(img, x, y, c)
    fill_rect(img, 14, 14, 16, 20, c)
    fill_rect(img, 15, 11, 15, 13, PALE)


def glyph_bolt(img, c=CYAN) -> None:
    pts = [(18, 8), (14, 14), (17, 14), (12, 23), (16, 16), (13, 16)]
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        for s in range(steps + 1):
            t = s / steps
            px(img, int(x0 + (x1 - x0) * t), int(y0 + (y1 - y0) * t), c)


def glyph_bullet(img, c=STEEL) -> None:
    fill_rect(img, 14, 8, 17, 20, c)
    fill_rect(img, 15, 6, 16, 7, BONE)
    fill_rect(img, 14, 21, 17, 23, EMBER)


def glyph_shotgun(img, c=STEEL) -> None:
    fill_rect(img, 8, 14, 24, 17, c)
    fill_rect(img, 22, 12, 25, 19, c)
    for i in range(5):
        px(img, 9 + i * 2, 13, BONE)
        px(img, 9 + i * 2, 18, BONE)


def glyph_rifle(img, c=STEEL) -> None:
    fill_rect(img, 7, 14, 25, 16, c)
    fill_rect(img, 18, 12, 22, 18, ASH)
    fill_rect(img, 10, 17, 14, 20, ASH)


def glyph_grenade(img, c=EMBER) -> None:
    circle(img, 15, 17, 6, c, fill=True)
    fill_rect(img, 13, 9, 17, 11, STEEL)
    px(img, 15, 8, BONE)


def glyph_laser(img, c=CYAN) -> None:
    hline(img, 6, 25, 15, c)
    hline(img, 6, 25, 16, c)
    fill_rect(img, 8, 13, 12, 18, ASH)
    for x in range(14, 26, 2):
        px(img, x, 14, PALE)
        px(img, x, 17, PALE)


def glyph_sniper(img, c=STEEL) -> None:
    fill_rect(img, 6, 15, 26, 16, c)
    circle(img, 12, 12, 3, BONE)
    fill_rect(img, 20, 13, 24, 18, ASH)


def glyph_mg(img, c=STEEL) -> None:
    fill_rect(img, 8, 13, 24, 18, c)
    for y in range(11, 21):
        px(img, 25, y, c)
    fill_rect(img, 10, 19, 16, 22, ASH)


def glyph_emp(img, c=CYAN) -> None:
    circle(img, 15, 15, 7, c)
    circle(img, 15, 15, 3, PALE, fill=True)
    for a in range(0, 360, 45):
        import math
        x = int(15 + 10 * math.cos(math.radians(a)))
        y = int(15 + 10 * math.sin(math.radians(a)))
        px(img, x, y, c)


def glyph_bag(img, c=EMBER) -> None:
    fill_rect(img, 10, 12, 21, 22, c)
    hline(img, 12, 19, 10, BONE)
    hline(img, 11, 20, 11, BONE)
    px(img, 15, 16, PALE)


def glyph_heart(img, c=BLOOD) -> None:
    fill_rect(img, 11, 12, 14, 15, c)
    fill_rect(img, 17, 12, 20, 15, c)
    fill_rect(img, 10, 14, 21, 18, c)
    fill_rect(img, 12, 19, 19, 21, c)
    fill_rect(img, 14, 22, 17, 23, c)


def glyph_boot(img, c=ASH) -> None:
    fill_rect(img, 12, 10, 18, 20, c)
    fill_rect(img, 12, 20, 22, 23, c)


def glyph_shield(img, c=STEEL) -> None:
    fill_rect(img, 11, 9, 20, 20, c)
    hline(img, 12, 19, 21, c)
    hline(img, 13, 18, 22, c)
    fill_rect(img, 14, 12, 17, 17, BLOOD)


def glyph_reload(img, c=BONE) -> None:
    circle(img, 15, 15, 7, c)
    fill_rect(img, 15, 8, 16, 15, SOOT)
    px(img, 17, 10, c)
    px(img, 18, 11, c)


def glyph_star(img, c=PALE) -> None:
    vline(img, 15, 8, 22, c)
    hline(img, 8, 22, 15, c)
    for d in range(1, 6):
        px(img, 15 + d, 15 + d, c)
        px(img, 15 - d, 15 + d, c)
        px(img, 15 + d, 15 - d, c)
        px(img, 15 - d, 15 - d, c)


def glyph_mine(img, c=EMBER) -> None:
    circle(img, 15, 17, 6, c, fill=True)
    px(img, 15, 17, PALE)
    for dx, dy in [(-5, 0), (5, 0), (0, -5), (0, 5)]:
        px(img, 15 + dx, 17 + dy, STEEL)


def glyph_drone(img, c=STEEL) -> None:
    fill_rect(img, 12, 13, 19, 18, c)
    fill_rect(img, 8, 14, 11, 17, ASH)
    fill_rect(img, 20, 14, 23, 17, ASH)
    px(img, 15, 15, CYAN)


def glyph_coil(img, c=CYAN) -> None:
    for i in range(4):
        circle(img, 15, 15, 4 + i * 2, c)


def glyph_orbit(img, c=BONE) -> None:
    circle(img, 15, 15, 9, c)
    fill_rect(img, 14, 6, 16, 10, EMBER)
    fill_rect(img, 14, 20, 16, 24, EMBER)


def glyph_pistol(img, c=STEEL) -> None:
    fill_rect(img, 10, 13, 22, 16, c)
    fill_rect(img, 10, 16, 14, 22, ASH)
    fill_rect(img, 20, 11, 23, 14, c)


GLYPHS = {
    "cross": glyph_cross,
    "eye": glyph_eye,
    "flame": glyph_flame,
    "bolt": glyph_bolt,
    "bullet": glyph_bullet,
    "shotgun": glyph_shotgun,
    "rifle": glyph_rifle,
    "grenade": glyph_grenade,
    "laser": glyph_laser,
    "sniper": glyph_sniper,
    "mg": glyph_mg,
    "emp": glyph_emp,
    "bag": glyph_bag,
    "heart": glyph_heart,
    "boot": glyph_boot,
    "shield": glyph_shield,
    "reload": glyph_reload,
    "star": glyph_star,
    "mine": glyph_mine,
    "drone": glyph_drone,
    "coil": glyph_coil,
    "orbit": glyph_orbit,
    "pistol": glyph_pistol,
}


# id -> (tier, glyph_key)
ICONS: dict[str, tuple[str, str]] = {
    # stats / support
    "stat_damage": ("basic", "cross"),
    "stat_aspeed": ("basic", "bolt"),
    "stat_ammo": ("basic", "bag"),
    "stat_reload": ("basic", "reload"),
    "stat_range": ("basic", "eye"),
    "stat_crit_dmg": ("basic", "star"),
    "bomb_support": ("support", "grenade"),
    "auto_mine": ("support", "mine"),
    "explosive_rounds": ("support", "flame"),
    "sniper_support": ("support", "sniper"),
    "auto_turret": ("support", "mg"),
    "orbit_laser": ("support", "orbit"),
    "combat_drone": ("support", "drone"),
    "tesla_coil": ("support", "coil"),
    "emp_shockwave": ("support", "emp"),
    # pierce pistol
    "pp_ricochet": ("silver", "bullet"),
    "pp_precise_load": ("silver", "reload"),
    "pp_focus_fire": ("silver", "eye"),
    "pp_tactical_reload": ("silver", "boot"),
    "pp_dual": ("gold", "pistol"),
    "pp_magnum": ("gold", "bullet"),
    "pp_revolver": ("gold", "reload"),
    "pp_golden": ("gold", "star"),
    "pp_dodge_shot": ("prism", "boot"),
    "pp_style": ("prism", "star"),
    "pp_last_round": ("prism", "flame"),
    "pp_incendiary": ("prism", "flame"),
    # shotgun
    "sg_explosive": ("silver", "flame"),
    "sg_auto_reload": ("silver", "reload"),
    "sg_frag": ("silver", "cross"),
    "sg_heavy": ("silver", "bullet"),
    "sg_double": ("gold", "shotgun"),
    "sg_slug": ("gold", "bullet"),
    "sg_auto": ("gold", "shotgun"),
    "sg_riot": ("gold", "shield"),
    "sg_recoil": ("prism", "boot"),
    "sg_split": ("prism", "star"),
    "sg_dragon": ("prism", "flame"),
    "sg_lifesteal": ("prism", "heart"),
    # assault
    "ar_roulette": ("silver", "star"),
    "ar_light": ("silver", "boot"),
    "ar_opening": ("silver", "cross"),
    "ar_adrenaline": ("silver", "heart"),
    "ar_ak": ("gold", "rifle"),
    "ar_mp5": ("gold", "eye"),
    "ar_p90": ("gold", "flame"),
    "ar_mac10": ("gold", "bolt"),
    "ar_lucky7": ("prism", "star"),
    "ar_bullettime": ("prism", "eye"),
    "ar_momentum": ("prism", "boot"),
    # flamethrower
    "ft_vacuum": ("silver", "orbit"),
    "ft_blast": ("silver", "bolt"),
    "ft_reserve": ("silver", "bag"),
    "ft_efficient": ("silver", "reload"),
    "ft_jet": ("gold", "flame"),
    "ft_heart": ("gold", "heart"),
    "ft_super": ("gold", "bolt"),
    "ft_chain": ("gold", "flame"),
    "ft_melt": ("prism", "flame"),
    "ft_protocol": ("prism", "eye"),
    "ft_overload": ("prism", "grenade"),
    "ft_armageddon": ("prism", "cross"),
    # laser / taser
    "lz_cool": ("silver", "coil"),
    "lz_gravity": ("silver", "orbit"),
    "lz_mark": ("silver", "eye"),
    "lz_homing": ("silver", "bolt"),
    "lz_repeater": ("gold", "laser"),
    "lz_focus": ("gold", "eye"),
    "lz_high": ("gold", "star"),
    "lz_push": ("gold", "bolt"),
    "lz_afterimage": ("prism", "orbit"),
    "lz_plasma": ("prism", "flame"),
    "lz_trail": ("prism", "flame"),
    "lz_split": ("prism", "star"),
    # grenade
    "gl_impact": ("silver", "bolt"),
    "gl_delay": ("silver", "reload"),
    "gl_belt": ("silver", "bag"),
    "gl_fast": ("silver", "bolt"),
    "gl_napalm": ("gold", "flame"),
    "gl_gravity": ("gold", "orbit"),
    "gl_thermobaric": ("gold", "grenade"),
    "gl_cluster_small": ("gold", "bag"),
    "gl_ap": ("prism", "bullet"),
    "gl_spread": ("prism", "star"),
    "gl_barrage": ("prism", "flame"),
    "gl_chain": ("prism", "grenade"),
    # sniper
    "sn_steady": ("silver", "shield"),
    "sn_spotter": ("silver", "eye"),
    "sn_ap": ("silver", "bullet"),
    "sn_quick": ("silver", "reload"),
    "sn_antimater": ("gold", "sniper"),
    "sn_semi": ("gold", "rifle"),
    "sn_rail": ("gold", "laser"),
    "sn_ghost": ("gold", "eye"),
    "sn_execute": ("prism", "cross"),
    "sn_shockwave": ("prism", "grenade"),
    "sn_overwatch": ("prism", "eye"),
    "sn_pierce_all": ("prism", "orbit"),
    # mg
    "mg_belt": ("silver", "bag"),
    "mg_cool": ("silver", "coil"),
    "mg_brace": ("silver", "shield"),
    "mg_tracer": ("silver", "star"),
    "mg_gatling": ("gold", "mg"),
    "mg_suppress": ("gold", "cross"),
    "mg_ap": ("gold", "bullet"),
    "mg_incendiary": ("gold", "flame"),
    "mg_storm": ("prism", "bolt"),
    "mg_overheat": ("prism", "flame"),
    "mg_anchor": ("prism", "shield"),
    "mg_lead": ("prism", "bag"),
    # emp
    "em_fast": ("silver", "bolt"),
    "em_wide": ("silver", "orbit"),
    "em_stun": ("silver", "coil"),
    "em_cell": ("silver", "bag"),
    "em_chain": ("gold", "bolt"),
    "em_orb_slow": ("gold", "emp"),
    "em_mine": ("gold", "mine"),
    "em_focus": ("gold", "eye"),
    "em_blackout": ("prism", "cross"),
    "em_feedback": ("prism", "reload"),
    "em_storm": ("prism", "coil"),
    "em_overcharge": ("prism", "star"),
}

WEAPONS = {
    "pistol": ("weapon", "pistol"),
    "pierce_pistol": ("weapon", "pistol"),
    "flamethrower": ("weapon", "flame"),
    "shotgun": ("weapon", "shotgun"),
    "assault_rifle": ("weapon", "rifle"),
    "sniper": ("weapon", "sniper"),
    "machine_gun": ("weapon", "mg"),
    "taser": ("weapon", "laser"),
    "emp_launcher": ("weapon", "emp"),
    "grenade_launcher": ("weapon", "grenade"),
}


def render(tier: str, glyph: str) -> Image.Image:
    img = new_img()
    frame_for_tier(img, tier)
    fn = GLYPHS.get(glyph, glyph_cross)
    fn(img)
    return img


def write_godot_import(path: Path) -> None:
    imp = path.with_suffix(path.suffix + ".import")
    text = f"""[remap]

importer="texture"
type="CompressedTexture2D"
uid="uid://aug_{path.stem}"
path="res://.godot/imported/{path.name}-{path.stem}.ctex"
metadata={{
"vram_texture": false
}}

[deps]

source_file="res://assets/icons/augments/{path.name}"
dest_files=["res://.godot/imported/{path.name}-{path.stem}.ctex"]

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_fix=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
    # Simpler import that Godot will refresh; keep nearest-neighbor via project default filter=0
    imp.write_text(
        f"""[remap]

importer="texture"
type="CompressedTexture2D"
uid="uid://aug{abs(hash(path.stem)) % 10_000_000:07d}"
path="res://.godot/imported/{path.name}"

[deps]

source_file="res://{path.relative_to(path.parents[2]).as_posix()}"

[params]

compress/mode=0
mipmaps/generate=false
""",
        encoding="utf-8",
    )


def make_menu_bg() -> None:
    """Dark ritual hall background - ash, blood mist, not flat purple TFT."""
    w, h = 1280, 720
    img = Image.new("RGB", (w, h), (18, 12, 14))
    for y in range(h):
        for x in range(0, w, 4):
            # vignette + vertical pillars hint
            v = abs(x - w // 2) / (w / 2)
            shade = int(18 + 10 * (1 - (y / h)) + 8 * v)
            c = (min(40, shade + 4), min(28, shade), min(30, shade + 2))
            for dx in range(4):
                img.putpixel((min(w - 1, x + dx), y), c)
    # blood glow center bottom
    for y in range(h - 180, h):
        for x in range(w // 2 - 200, w // 2 + 200):
            if 0 <= x < w:
                r, g, b = img.getpixel((x, y))
                t = (y - (h - 180)) / 180
                img.putpixel((x, y), (min(255, int(r + 40 * t)), g, b))
    # faint seal ring
    cx, cy, rad = w // 2, int(h * 0.42), 160
    for a in range(0, 360):
        import math
        x = int(cx + rad * math.cos(math.radians(a)))
        y = int(cy + rad * math.sin(math.radians(a)))
        if 0 <= x < w and 0 <= y < h:
            img.putpixel((x, y), (90, 30, 34))
            if a % 15 == 0:
                for k in range(1, 6):
                    xx = int(cx + (rad - k) * math.cos(math.radians(a)))
                    yy = int(cy + (rad - k) * math.sin(math.radians(a)))
                    if 0 <= xx < w and 0 <= yy < h:
                        img.putpixel((xx, yy), (60, 22, 26))
    out = BG_OUT / "menu_bg_cult.jpg"
    BG_OUT.mkdir(parents=True, exist_ok=True)
    img.save(out, quality=88)
    print("wrote", out)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for aid, (tier, glyph) in ICONS.items():
        img = render(tier, glyph)
        path = OUT / f"{aid}.png"
        img.save(path)
    for wid, (tier, glyph) in WEAPONS.items():
        img = render(tier, glyph)
        path = WEAPON_OUT / f"{wid}.png"
        img.save(path)
        # keep svg weapons; png used as fallback
    make_menu_bg()
    print(f"icons={len(ICONS)} weapons={len(WEAPONS)} -> {OUT}")


if __name__ == "__main__":
    main()
