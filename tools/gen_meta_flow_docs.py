# -*- coding: utf-8 -*-
"""Generate per-weapon / per-support meta flow docs from catalogs."""
from __future__ import annotations

import json
import re
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
AUG = (ROOT / "scripts" / "augment_catalog.gd").read_text(encoding="utf-8")
WEAP = (ROOT / "scripts" / "weapon_catalog.gd").read_text(encoding="utf-8")
PASS = (ROOT / "scripts" / "passive_catalog.gd").read_text(encoding="utf-8")
OUT_MD = ROOT / "docs" / "meta-progress-flow.md"
OUT_JSON = ROOT / "site" / "docs" / "meta-progress-data.json"
OUT_PNG = ROOT / "docs" / "meta-progress-flow.png"
OUT_PNG_W = ROOT / "docs" / "meta-progress-flow-weapons.png"
OUT_PNG_S = ROOT / "docs" / "meta-progress-flow-supports.png"

BANDS = ("silver", "gold", "prism")
BAND_KO = {"silver": "실버", "gold": "골드", "prism": "프리즘"}
STAT_PCT = {"silver": "+5%", "gold": "+10%", "prism": "+15%"}

WSTAT = [
    ("stat_damage", "데미지"),
    ("stat_aspeed", "공격속도"),
    ("stat_ammo", "장탄수"),
    ("stat_reload", "장전속도"),
    ("stat_range", "사거리/범위"),
    ("stat_crit_dmg", "치명타 데미지"),
]
SNIPER_SKIP = {"stat_ammo"}
PSTAT = [("dmg", "피해"), ("cd", "쿨타임"), ("area", "범위")]
DTYPE_KO = {
    "NONE": "일반",
    "EXPLOSION": "폭발",
    "PIERCE": "관통",
    "ELECTRIC": "전격",
}


def parse_named_dicts(text: str, id_key: str = "id") -> list[dict]:
    out = []
    for m in re.finditer(r"\{([^{}]+)\}", text):
        body = m.group(1)
        fields = dict(re.findall(r'"(\w+)":\s*"((?:\\.|[^"\\])*)"', body))
        if id_key not in fields or "name" not in fields:
            continue
        for key in ("kind", "tier", "weapon", "support", "mutex", "desc"):
            if key not in fields:
                mm = re.search(rf'"{key}":\s*"((?:\\.|[^"\\])*)"', body)
                if mm:
                    fields[key] = mm.group(1)
        dm = re.search(r"DamageTypes\.Type\.(\w+)", body)
        if dm:
            fields["dtype"] = DTYPE_KO.get(dm.group(1), dm.group(1))
        out.append(fields)
    return out


def weapon_names() -> dict[str, str]:
    names = {}
    for d in parse_named_dicts(WEAP):
        names[d["id"]] = d["name"]
    return names


def weapon_dtypes() -> dict[str, str]:
    out = {}
    for d in parse_named_dicts(WEAP):
        out[d["id"]] = d.get("dtype", "일반")
    return out


def passive_names() -> dict[str, str]:
    names = {}
    for d in parse_named_dicts(PASS):
        names[d["id"]] = d["name"]
    return names


def passive_dtypes() -> dict[str, str]:
    out = {}
    for d in parse_named_dicts(PASS):
        out[d["id"]] = d.get("dtype", "일반")
    return out


def collect_traits() -> tuple[dict, dict]:
    weapons: dict[str, dict[str, list]] = defaultdict(lambda: defaultdict(list))
    supports: dict[str, dict[str, list]] = defaultdict(lambda: defaultdict(list))
    for d in parse_named_dicts(AUG):
        kind = d.get("kind", "")
        tier = d.get("tier", "")
        if tier not in BANDS:
            continue
        entry = {
            "id": d["id"],
            "name": d["name"],
            "desc": d.get("desc", ""),
            "mutex": d.get("mutex", ""),
            "dtype": d.get("dtype", ""),
        }
        if kind == "augment" and "weapon" in d:
            weapons[d["weapon"]][tier].append(entry)
        elif kind == "passive_augment" and "support" in d:
            supports[d["support"]][tier].append(entry)
    return weapons, supports


def pickable_weapons(wnames: dict[str, str], wtraits: dict) -> list[str]:
    order = []
    for d in parse_named_dicts(WEAP):
        wid = d["id"]
        if wid.startswith("aw_") or wid == "pistol":
            continue
        if wid in wtraits:
            order.append(wid)
    for wid in wtraits:
        if wid not in order:
            order.append(wid)
    return order


def mmd_label(text: str) -> str:
    """Quoted node label - avoids mermaid parse breaks from (), /, commas."""
    safe = text.replace('"', "'").replace("\n", "<br/>")
    return f'["{safe}"]'


def mermaid_item(prefix: str, title: str, traits: dict[str, list], stats_label: str) -> str:
    sid = re.sub(r"[^a-zA-Z0-9_]", "_", prefix)
    lines = ["```mermaid", "flowchart TD", f"  acq_{sid}{mmd_label(f'획득: {title}')} --> silver_meta_{sid}"]
    for band in BANDS:
        opts = traits.get(band, [])
        names = " / ".join(o["name"] for o in opts) if opts else "후보 없음"
        bko = BAND_KO[band]
        meta_id = f"{band}_meta_{sid}" if band != "silver" else f"silver_meta_{sid}"
        stats_id = f"{band}_stats_{sid}"
        after_stats = f"{BANDS[BANDS.index(band) + 1]}_meta_{sid}" if band != "prism" else f"done_{sid}"
        note = "장비+메타 동시" if band == "silver" else "메타 1택"
        lines.append(f"  {meta_id}{mmd_label(f'{bko} {note}: {names}')} --> {stats_id}")
        lock = "서로 다른 3종 고정" if band == "silver" else "실버 3종만 상승"
        lines.append(
            f"  {stats_id}{mmd_label(f'{bko} 능력치 3칸 / {stats_label} / {STAT_PCT[band]} / {lock}')}"
            f" --> {after_stats}"
        )
    lines.append(f"  done_{sid}{mmd_label('프리즘 밴드 완료')}")
    lines.append("```")
    return "\n".join(lines)


def trait_table(traits: dict[str, list], base_name: str) -> str:
    _ = base_name
    rows = ["| 티어 | 선택지 |", "|------|--------|"]
    for band in BANDS:
        cells = []
        for o in traits.get(band, []):
            mutex = f" `[mutex:{o['mutex']}]`" if o.get("mutex") else ""
            cells.append(f"**{o['name']}** (`{o['id']}`){mutex}<br/>{o['desc']}")
        rows.append(f"| {BAND_KO[band]} | " + ("<br/><br/>".join(cells) if cells else "-") + " |")
    return "\n".join(rows)


def build_md(wnames, pnames, wtraits, straits, worder) -> str:
    parts = [
        "# 무기 / 지원 메타 진행 흐름 (전수)",
        "",
        "소스: `scripts/augment_catalog.gd`, `weapon_catalog.gd`, `passive_catalog.gd`",
        "",
        "미리보기 이미지: [weapons](meta-progress-flow-weapons.png) / [supports](meta-progress-flow-supports.png) / [all](meta-progress-flow.png)",
        "",
        "## 공통 규칙",
        "",
        "| 구분 | 규칙 |",
        "|------|------|",
        "| 밴드 | 실버 -> 골드 -> 프리즘 |",
        "| 밴드 구성 | 메타특성 1 + 능력치 3 = 젬 4 |",
        "| 실버 메타 | 미보유 무기/지원은 **실버 특성 카드**로 등장. 고르면 장비+실버 메타 동시 획득 |",
        "| 골드/프리즘 메타 | 레벨업 카드에서 해당 티어 메타 1택 |",
        "| 능력치 중복 | 같은 밴드 안 동일 능력치 재선택 가능 |",
        "| 티어 승급 후 | 실버에서 고른 능력치 슬롯 3개(중복 포함)만 계속 상승 |",
        "| 특성 피해 | 실버 +10% / 골드 +20% / 프리즘 +35% - 해당 장비에만 합산 |",
        "| 능력치 % | 실버 +5% / 골드 +10% / 프리즘 +15% - 동일 키 합산 |",
        "| 무기 골드 메타 | `mutex: gold_form` 무기당 1개 |",
        "| 지원 메타 | 지원별 `*_gold` / `*_prism` mutex |",
        "| 제외 | 낡은 권총(pistol), 각성 `aw_*` |",
        "",
        "> 무기/지원 모두 동일: 레벨업에 장비별 실버 메타 중 랜덤 1장씩 섞여 나오고, 고르면 장비와 실버 메타를 함께 얻는다.",
        "",
        "## 능력치 풀",
        "",
        "### 무기",
        "",
        "| id | 이름 | 비고 |",
        "|----|------|------|",
    ]
    for sid, sname in WSTAT:
        note = "저격총 제외 (장탄 고정)" if sid in SNIPER_SKIP else ""
        if sid == "stat_aspeed":
            note = "저격/레이저는 충전·조준 속도에 반영"
        parts.append(f"| `{sid}` | {sname} | {note} |")
    parts += [
        "",
        "### 지원 - 모든 지원 동일",
        "",
        "| key | 이름 |",
        "|-----|------|",
    ]
    for key, sname in PSTAT:
        parts.append(f"| `{key}` | {sname} |")

    parts += ["", "## 무기별 흐름", ""]
    for wid in worder:
        name = wnames.get(wid, wid)
        traits = wtraits[wid]
        if wid == "sniper":
            stats_label = "데미지/공속/장전/사거리/치명 중 3 - 중복 가능"
        else:
            stats_label = "데미지/공속/장탄/장전/사거리/치명 중 3 - 중복 가능"
        parts.append(f"### {name} (`{wid}`)")
        parts.append("")
        parts.append(mermaid_item(f"w_{wid}", name, traits, stats_label))
        parts.append("")
        parts.append(trait_table(traits, name))
        parts.append("")

    parts += ["## 지원별 흐름", ""]
    for pid in pnames:
        if pid not in straits:
            continue
        name = pnames[pid]
        traits = straits[pid]
        stats_label = "피해/쿨타임/범위 - 중복 가능 - 실버에서 고정"
        parts.append(f"### {name} (`{pid}`)")
        parts.append("")
        parts.append(mermaid_item(f"s_{pid}", name, traits, stats_label))
        parts.append("")
        parts.append(trait_table(traits, name))
        parts.append("")

    return "\n".join(parts).rstrip() + "\n"


def _web_icon(rel: str) -> str | None:
    disk = ROOT / "assets" / "icons" / rel
    if disk.exists():
        return f"icons/{rel.replace(chr(92), '/')}"
    return None


def icon_for_item(item_id: str, kind: str, parent_id: str = "") -> str:
    """Resolve a browser-relative icon path under docs/icons/."""
    if kind == "weapon":
        return _web_icon(f"held/{item_id}.png") or _web_icon(f"{item_id}.png") or ""
    if kind == "support":
        return _web_icon(f"augments/{item_id}.png") or _web_icon(f"{item_id}.png") or ""
    # trait / augment
    exact = _web_icon(f"augments/{item_id}.png")
    if exact:
        return exact
    if parent_id:
        return icon_for_item(parent_id, "weapon" if kind == "augment" else "support")
    return ""


def trait_payload(traits: dict[str, list], parent_id: str, trait_kind: str) -> dict:
    out = {}
    for band in BANDS:
        rows = []
        for o in traits.get(band, []):
            rows.append({
                "id": o["id"],
                "name": o["name"],
                "desc": o.get("desc", ""),
                "mutex": o.get("mutex", ""),
                "dtype": o.get("dtype", ""),
                "icon": icon_for_item(o["id"], trait_kind, parent_id),
            })
        out[band] = rows
    return out


def write_json(wnames, pnames, wdtypes, pdtypes, wtraits, straits, worder) -> None:
    weapons = []
    for wid in worder:
        name = wnames.get(wid, wid)
        stats = [s for s in WSTAT if not (wid == "sniper" and s[0] in SNIPER_SKIP)]
        weapons.append({
            "id": wid,
            "name": name,
            "kind": "weapon",
            "dtype": wdtypes.get(wid, "일반"),
            "icon": icon_for_item(wid, "weapon"),
            "stats": [{"id": sid, "name": sname} for sid, sname in stats],
            "stats_note": (
                "저격 5풀 중 3 / 그 외 6풀 중 3. 같은 밴드 중복 가능. 실버 슬롯 3개가 이후 티어에 고정."
                if wid == "sniper"
                else "6풀 중 3. 같은 밴드 중복 가능. 실버 슬롯 3개가 이후 티어에 고정."
            ),
            "bands": trait_payload(wtraits[wid], wid, "augment"),
        })
    supports = []
    for pid, pname in pnames.items():
        if pid not in straits:
            continue
        supports.append({
            "id": pid,
            "name": pname,
            "kind": "support",
            "dtype": pdtypes.get(pid, "일반"),
            "icon": icon_for_item(pid, "support"),
            "stats": [{"id": key, "name": sname} for key, sname in PSTAT],
            "stats_note": "피해/쿨타임/범위. 같은 밴드 중복 가능. 실버 슬롯 3개가 이후 티어에 고정.",
            "bands": trait_payload(straits[pid], pid, "passive_augment"),
        })
    payload = {
        "rules": [
            "미보유 무기/지원은 실버 메타 카드로 등장 - 고르면 장비+실버 메타 동시 획득",
            "장비별 실버 후보 중 랜덤 1장이 카드풀에 섞임",
            "밴드 = 메타 1 + 능력치 3",
            "같은 밴드에서 능력치 중복 선택 가능",
            "실버에서 고른 능력치 슬롯 3개(중복 포함)만 골드/프리즘에서 상승",
            "특성 피해 보너스는 해당 장비에만 실버 +10%, 골드 +20%, 프리즘 +35%로 합산",
            "능력치 증가량은 실버 +5%, 골드 +10%, 프리즘 +15%",
        ],
        "stat_pct": STAT_PCT,
        "weapons": weapons,
        "supports": supports,
    }
    OUT_JSON.parent.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {OUT_JSON}")


def find_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        ROOT / "fonts" / "NotoSansKR-Regular.ttf",
        Path(r"C:\Windows\Fonts\malgun.ttf"),
        Path(r"C:\Windows\Fonts\gulim.ttc"),
    ]
    for p in candidates:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size=size)
            except OSError:
                continue
    return ImageFont.load_default()


def wrap(draw: ImageDraw.ImageDraw, text: str, font, max_w: int) -> list[str]:
    words = text.split(" ")
    if len(words) == 1 and len(text) > 20:
        lines = []
        cur = ""
        for ch in text:
            trial = cur + ch
            if draw.textlength(trial, font=font) <= max_w:
                cur = trial
            else:
                if cur:
                    lines.append(cur)
                cur = ch
        if cur:
            lines.append(cur)
        return lines or [text]
    lines = []
    cur = ""
    for w in words:
        trial = (cur + " " + w).strip()
        if draw.textlength(trial, font=font) <= max_w:
            cur = trial
        else:
            if cur:
                lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines or [text]


def render_section_png(
    path: Path,
    title: str,
    items: list[tuple[str, str, dict[str, list], str]],
) -> None:
    title_font = find_font(28)
    head_font = find_font(20)
    body_font = find_font(15)
    small_font = find_font(13)
    pad = 28
    col_w = 980
    measure = Image.new("RGB", (10, 10))
    md = ImageDraw.Draw(measure)
    h = pad + 40
    for name, _wid, traits, stats_note in items:
        h += 36
        for band in BANDS:
            opts = " / ".join(o["name"] for o in traits.get(band, []))
            label = f"{BAND_KO[band]} 메타: {opts}"
            lines = wrap(md, label, body_font, col_w - 40)
            h += 22 * len(lines) + 18
            h += 20
        h += 28
    h += pad

    img = Image.new("RGB", (col_w + pad * 2, max(h, 200)), (18, 22, 28))
    draw = ImageDraw.Draw(img)
    y = pad
    draw.text((pad, y), title, font=title_font, fill=(240, 244, 250))
    y += 44
    draw.text(
        (pad, y),
        "실버카드=장비+메타 동시 | 밴드=메타1+능력치3 | 능력치 중복가능 | 실버 슬롯3 고정 후 골드/프리즘 상승",
        font=small_font,
        fill=(160, 170, 185),
    )
    y += 32

    band_colors = {
        "silver": (180, 190, 205),
        "gold": (230, 190, 80),
        "prism": (170, 140, 255),
    }

    for name, wid, traits, stats_note in items:
        box_top = y
        box_h = 30
        for band in BANDS:
            opts = " / ".join(o["name"] for o in traits.get(band, []))
            label = f"{BAND_KO[band]} 메타: {opts}"
            box_h += 22 * len(wrap(draw, label, body_font, col_w - 48)) + 18
            box_h += 18
        box_h += 10
        draw.rounded_rectangle(
            (pad, box_top, pad + col_w, box_top + box_h),
            radius=12,
            fill=(28, 34, 44),
            outline=(55, 65, 80),
        )
        draw.text((pad + 16, y + 8), f"{name}  ({wid})", font=head_font, fill=(255, 255, 255))
        y += 36
        for band in BANDS:
            opts = " / ".join(o["name"] for o in traits.get(band, []))
            label = f"{BAND_KO[band]} 메타: {opts}"
            for line in wrap(draw, label, body_font, col_w - 48):
                draw.text((pad + 20, y), line, font=body_font, fill=band_colors[band])
                y += 22
            lock = "서로 다른 3종 확정" if band == "silver" else "고정 3종만 상승"
            draw.text(
                (pad + 28, y),
                f"-> 능력치 3칸 {STAT_PCT[band]} / {stats_note} / {lock}",
                font=small_font,
                fill=(140, 155, 175),
            )
            y += 22
        y = box_top + box_h + 16

    img.save(path)
    print(f"wrote {path} ({img.size[0]}x{img.size[1]})")


def main() -> None:
    wnames = weapon_names()
    pnames = passive_names()
    wdtypes = weapon_dtypes()
    pdtypes = passive_dtypes()
    wtraits, straits = collect_traits()
    worder = pickable_weapons(wnames, wtraits)

    md = build_md(wnames, pnames, wtraits, straits, worder)
    OUT_MD.write_text(md, encoding="utf-8")
    print(f"wrote {OUT_MD} ({len(md)} chars)")
    write_json(wnames, pnames, wdtypes, pdtypes, wtraits, straits, worder)

    weapon_items = []
    for wid in worder:
        stats_note = "5풀 중 3(중복가능)" if wid == "sniper" else "6풀 중 3(중복가능)"
        weapon_items.append((wnames.get(wid, wid), wid, wtraits[wid], stats_note))
    support_items = []
    for pid, pname in pnames.items():
        if pid in straits:
            support_items.append((pname, pid, straits[pid], "피해/쿨/범위"))

    render_section_png(OUT_PNG_W, "무기 메타 흐름 (전수)", weapon_items)
    render_section_png(OUT_PNG_S, "지원 메타 흐름 (전수)", support_items)

    w_img = Image.open(OUT_PNG_W)
    s_img = Image.open(OUT_PNG_S)
    width = max(w_img.width, s_img.width)
    canvas = Image.new("RGB", (width, w_img.height + s_img.height + 20), (18, 22, 28))
    canvas.paste(w_img, (0, 0))
    canvas.paste(s_img, (0, w_img.height + 20))
    canvas.save(OUT_PNG)
    print(f"wrote {OUT_PNG} ({canvas.size[0]}x{canvas.size[1]})")


if __name__ == "__main__":
    main()
