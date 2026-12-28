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
WEAP = json.loads((ROOT / "data" / "weapons.json").read_text(encoding="utf-8"))
PASS = (ROOT / "scripts" / "passive_catalog.gd").read_text(encoding="utf-8")
OUT_MD = ROOT / "docs" / "meta-progress-flow.md"
OUT_JSON = ROOT / "site" / "docs" / "meta-progress-data.json"
OUT_PNG = ROOT / "docs" / "meta-progress-flow.png"
OUT_PNG_W = ROOT / "docs" / "meta-progress-flow-weapons.png"
OUT_PNG_S = ROOT / "docs" / "meta-progress-flow-supports.png"


def catalog_value(name: str):
    """Read JSON-compatible arrays and dictionaries from AugmentCatalog."""
    start = re.search(rf"^const {name}\s*:=\s*", AUG, re.M)
    if not start:
        raise ValueError(f"Missing AugmentCatalog.{name}")
    return json.JSONDecoder().raw_decode(AUG[start.end():])[0]


BANDS = catalog_value("BANDS")
BAND_KO = {"silver": "실버", "gold": "골드", "prism": "프리즘"}
STAT_PCT = {"silver": "+5%", "gold": "+10%", "prism": "+15%"}
TRAIT_PCT = {k: f"{v:+.0%}" for k, v in catalog_value("TRAIT_DAMAGE").items()}
SHOT_INTERVAL = catalog_value("SHOT_INTERVAL_SUPPORTS")
SHOT_MIN_SECONDS = catalog_value("SHOT_MIN_SECONDS")
NO_COOLDOWN = catalog_value("NO_COOLDOWN_SUPPORTS")
STAT_NAMES = {
    "stat_damage": "피해량", "stat_aspeed": "공격속도", "stat_ammo": "장탄수",
    "stat_reload": "장전속도", "stat_range": "공격범위", "stat_crit_dmg": "치명 피해",
    "dmg": "피해량", "cd": "쿨타임", "area": "공격범위",
}
WSTAT = [(k, STAT_NAMES[k]) for k in catalog_value("WEAPON_STAT_IDS")]
PSTAT = catalog_value("SUPPORT_STAT_KEYS")
RULES = [
    ("장비 획득", "장비 카드는 장비만 지급 · 이후 실버 특성을 따로 선택하면 첫 젬이 채워짐"),
    ("등급 진행", "실버 → 골드 → 프리즘 · 등급마다 특성 1개와 능력치 3개로 젬 4칸 완성"),
    ("능력치 후보", "등급마다 장비별 전체 후보에서 다시 추첨 · 같은 능력치도 여러 번 선택 가능"),
    ("누적 효과", "승급 후에도 기존 특성과 능력치 유지 · 같은 능력치의 보너스는 합산"),
    ("젬 툴팁", "같은 장비의 젬 4칸 모두에서 지금까지 얻은 특성 전체와 능력치 합계를 확인"),
    ("능력치 단위", "장탄수는 등급별로 5·10·15발 증가 · 치명 피해는 기본 배율 1.75에 0.25·0.50·0.75를 더해 계산"),
]


def stat_pool(item_id: str, support: bool) -> list[tuple[str, str]]:
    if not support:
        return [(k, name) for k, name in WSTAT if not (item_id == "sniper" and k == "stat_ammo")]
    return [
        (k, "발동 간격" if k == "cd" and item_id in SHOT_INTERVAL else STAT_NAMES[k])
        for k in PSTAT if not (k == "cd" and item_id in NO_COOLDOWN)
    ]


def stat_note(item_id: str) -> str:
    if item_id in SHOT_INTERVAL:
        seconds = SHOT_MIN_SECONDS[item_id]
        return f"발동에 필요한 사격 횟수가 등급별로 1·2·3발 줄어들어. 최소 {seconds:.2f}초 간격은 유지되고 1발 미만으로 줄어든 몫은 피해로 바뀌어."
    if item_id in NO_COOLDOWN:
        return "항상 따라다니는 장비라 쿨타임 카드가 나오지 않아."
    if item_id in passive_names():
        return "쿨타임 감소 한도는 65%야. 한도를 넘긴 만큼 피해가 증가해."
    if item_id == "sniper":
        return "장탄수 카드는 나오지 않아. 공격속도를 높이면 조준 시간이 줄어들어."
    if item_id == "taser":
        return "공격속도를 높이면 레이저 충전 시간이 줄어들어."
    return ""


def stat_label(item_id: str, support: bool) -> str:
    return " · ".join(name for _, name in stat_pool(item_id, support))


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
        out.append(fields)
    return out


def weapon_names() -> dict[str, str]:
    return {d["id"]: d["name"] for d in WEAP}


def passive_names() -> dict[str, str]:
    names = {}
    for d in parse_named_dicts(PASS):
        names[d["id"]] = d["name"]
    return names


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
        }
        if kind == "augment" and "weapon" in d:
            weapons[d["weapon"]][tier].append(entry)
        elif kind == "passive_augment" and "support" in d:
            supports[d["support"]][tier].append(entry)
    return weapons, supports


def pickable_weapons(wnames: dict[str, str], wtraits: dict) -> list[str]:
    order = []
    for wid in wnames:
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
    lines = ["```mermaid", "flowchart TD", f"  acq_{sid}{mmd_label(f'{title} 획득')} --> silver_meta_{sid}"]
    for band in BANDS:
        opts = traits.get(band, [])
        names = " / ".join(o["name"] for o in opts) if opts else "후보 없음"
        bko = BAND_KO[band]
        meta_id = f"{band}_meta_{sid}" if band != "silver" else f"silver_meta_{sid}"
        stats_id = f"{band}_stats_{sid}"
        after_stats = f"{BANDS[BANDS.index(band) + 1]}_meta_{sid}" if band != "prism" else f"done_{sid}"
        note = "장비 획득 후 특성 1개 선택" if band == "silver" else "특성 1개 선택"
        lines.append(f"  {meta_id}{mmd_label(f'{bko} · {note}<br/>{names}')} --> {stats_id}")
        lines.append(
            f"  {stats_id}{mmd_label(f'{bko} 능력치 3회 · {STAT_PCT[band]} · 중복 선택 가능<br/>{stats_label}')}"
            f" --> {after_stats}"
        )
    lines.append(f"  done_{sid}{mmd_label('프리즘 완료 · 모든 선택 효과 누적')}")
    lines.append("```")
    return "\n".join(lines)


def trait_table(traits: dict[str, list]) -> str:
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
        "# 무기와 지원 장비의 증강 트리",
        "",
        "카탈로그 · `scripts/augment_catalog.gd`, `data/weapons.json`, `scripts/passive_catalog.gd`",
        "",
        "미리보기 · [주무기](meta-progress-flow-weapons.png) / [지원 장비](meta-progress-flow-supports.png) / [전체](meta-progress-flow.png)",
        "",
        "## 공통 규칙",
        "",
        "| 구분 | 규칙 |",
        "|------|------|",
        *(f"| {label} | {text} |" for label, text in RULES),
        "| 특성 피해 | " + " / ".join(f"{BAND_KO[b]} {TRAIT_PCT[b]}" for b in BANDS) + " · 해당 장비에만 합산 |",
        "| 기본 강화량 | " + " / ".join(f"{BAND_KO[b]} {STAT_PCT[b]}" for b in BANDS) + " |",
        "| 제외 | 낡은 권총(`pistol`), 각성 `aw_*` |",
        "",
        "> 실버에서 공격속도만 세 번 골라도 골드에서 피해량이나 장전속도를 고를 수 있어. 실버에서 얻은 공격속도 보너스는 그대로 남아.",
        "",
        "## 주무기 능력치",
        "",
        "| ID | 이름 | 비고 |",
        "|----|------|------|",
    ]
    for sid, sname in WSTAT:
        note = "저격총 제외" if sid == "stat_ammo" else ""
        if sid == "stat_aspeed":
            note = "저격총과 레이저 소총은 조준·충전 속도에 반영"
        parts.append(f"| `{sid}` | {sname} | {note} |")
    parts += ["", "## 지원 장비별 능력치", "", "| 장비 | 후보 | 비고 |", "|------|------|------|"]
    for pid, name in pnames.items():
        parts.append(f"| {name} | {stat_label(pid, True)} | {stat_note(pid)} |")
    for label, prefix, names, traits, order in [
        ("주무기", "w", wnames, wtraits, worder),
        ("지원 장비", "s", pnames, straits, pnames),
    ]:
        parts += ["", f"## {label}별 흐름", ""]
        for item_id in order:
            name = names[item_id]
            cards = traits[item_id]
            stats = stat_label(item_id, prefix == "s")
            parts.extend([
                f"### {name} (`{item_id}`)", "",
                mermaid_item(f"{prefix}_{item_id}", name, cards, stats), "",
                trait_table(cards), "",
            ])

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
                "icon": icon_for_item(o["id"], trait_kind, parent_id),
            })
        out[band] = rows
    return out


def write_json(wnames, pnames, wtraits, straits, worder) -> None:
    def item(item_id, name, traits, support):
        kind = "support" if support else "weapon"
        return {
            "id": item_id,
            "name": name,
            "kind": kind,
            "icon": icon_for_item(item_id, kind),
            "stats": [{"id": key, "name": label} for key, label in stat_pool(item_id, support)],
            "stats_note": stat_note(item_id),
            "bands": trait_payload(traits, item_id, "passive_augment" if support else "augment"),
        }

    payload = {
        "rules": [text for _, text in RULES],
        "stat_pct": STAT_PCT,
        "trait_pct": TRAIT_PCT,
        "weapons": [item(w, wnames[w], wtraits[w], False) for w in worder],
        "supports": [item(p, name, straits[p], True) for p, name in pnames.items()],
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
            label = f"{BAND_KO[band]} 특성 1개    {opts}"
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
        "등급별 특성 1개 + 능력치 3개  ·  장비별 후보에서 매 등급 재추첨  ·  중복 선택 가능  ·  젬 4칸 모두 누적 특성·능력치 표시",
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
            label = f"{BAND_KO[band]} 특성 1개    {opts}"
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
            label = f"{BAND_KO[band]} 특성 1개    {opts}"
            for line in wrap(draw, label, body_font, col_w - 48):
                draw.text((pad + 20, y), line, font=body_font, fill=band_colors[band])
                y += 22
            draw.text(
                (pad + 28, y),
                f"능력치 3회  {STAT_PCT[band]}    {stats_note}",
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
    wtraits, straits = collect_traits()
    worder = pickable_weapons(wnames, wtraits)

    md = build_md(wnames, pnames, wtraits, straits, worder)
    OUT_MD.write_text(md, encoding="utf-8")
    print(f"wrote {OUT_MD} ({len(md)} chars)")
    write_json(wnames, pnames, wtraits, straits, worder)

    weapon_items = []
    for wid in worder:
        stats_note = stat_label(wid, False)
        weapon_items.append((wnames.get(wid, wid), wid, wtraits[wid], stats_note))
    support_items = []
    for pid, pname in pnames.items():
        if pid in straits:
            support_items.append((pname, pid, straits[pid], stat_label(pid, True)))

    render_section_png(OUT_PNG_W, "주무기 증강 트리", weapon_items)
    render_section_png(OUT_PNG_S, "지원 장비 증강 트리", support_items)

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
