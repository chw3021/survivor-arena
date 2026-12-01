# -*- coding: utf-8 -*-
"""Generate per-weapon / per-support meta flow docs from catalogs."""
from __future__ import annotations

import html
import re
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
AUG = (ROOT / "scripts" / "augment_catalog.gd").read_text(encoding="utf-8")
WEAP = (ROOT / "scripts" / "weapon_catalog.gd").read_text(encoding="utf-8")
PASS = (ROOT / "scripts" / "passive_catalog.gd").read_text(encoding="utf-8")
OUT_MD = ROOT / "docs" / "meta-progress-flow.md"
OUT_HTML = ROOT / "site" / "docs" / "meta-progress-flow.html"
OUT_PNG = ROOT / "docs" / "meta-progress-flow.png"
OUT_PNG_W = ROOT / "docs" / "meta-progress-flow-weapons.png"
OUT_PNG_S = ROOT / "docs" / "meta-progress-flow-supports.png"

BANDS = ("silver", "gold", "prism")
BAND_KO = {"silver": "실버", "gold": "골드", "prism": "프리즘"}
STAT_PCT = {"silver": "+4%", "gold": "+8%", "prism": "+12%"}

WSTAT = [
    ("stat_damage", "데미지"),
    ("stat_aspeed", "공격속도"),
    ("stat_ammo", "장탄수"),
    ("stat_reload", "장전속도"),
    ("stat_range", "사거리/범위"),
    ("stat_crit_dmg", "치명타 데미지"),
]
SNIPER_SKIP = {"stat_aspeed", "stat_ammo"}
PSTAT = [("dmg", "피해"), ("cd", "쿨타임"), ("area", "범위")]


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
    names = {}
    for d in parse_named_dicts(WEAP):
        names[d["id"]] = d["name"]
    return names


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
    lines = [
        "```mermaid",
        "flowchart TD",
        f"  acq_{sid}{mmd_label(f'장착: {title}')} --> silver_meta_{sid}",
        f"  silver_meta_{sid}{mmd_label('실버 메타: 기본 형태 자동 채움')} --> silver_stats_{sid}",
        (
            f"  silver_stats_{sid}{mmd_label(f'실버 능력치 3칸 / {stats_label} / +4% / 서로 다른 3종 고정')}"
            f" --> gold_meta_{sid}"
        ),
    ]
    for band in ("gold", "prism"):
        opts = traits.get(band, [])
        names = " / ".join(o["name"] for o in opts) if opts else "후보 없음"
        bko = BAND_KO[band]
        meta_id = f"{band}_meta_{sid}"
        stats_id = f"{band}_stats_{sid}"
        after_stats = f"prism_meta_{sid}" if band == "gold" else f"done_{sid}"
        lines.append(f"  {meta_id}{mmd_label(f'{bko} 메타 1택: {names}')} --> {stats_id}")
        lines.append(
            f"  {stats_id}{mmd_label(f'{bko} 능력치 3칸 / {stats_label} / {STAT_PCT[band]} / 실버 3종만 상승')}"
            f" --> {after_stats}"
        )
    lines.append(f"  done_{sid}{mmd_label('프리즘 밴드 완료')}")
    lines.append("```")
    return "\n".join(lines)


def trait_table(traits: dict[str, list], base_name: str) -> str:
    rows = ["| 티어 | 선택지 |", "|------|--------|"]
    # Silver = mount auto-fill. Catalog silver rows are unused at runtime.
    silver_refs = []
    for o in traits.get("silver", []):
        silver_refs.append(f"**{o['name']}** (`{o['id']}`)<br/>{o['desc']}")
    silver_cell = (
        f"**기본 형태: {base_name}** - 장착 1회로 실버 메타 젬 자동 채움<br/>"
        f"<br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>"
        + ("<br/><br/>".join(silver_refs) if silver_refs else "-")
    )
    rows.append(f"| 실버 | {silver_cell} |")
    for band in ("gold", "prism"):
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
        "| 실버 메타 | 무기/지원 **장착 1회 = 실버 메타 젬 자동** (기본 형태). 카탈로그 silver 특성은 런타임 미롤 |",
        "| 골드/프리즘 메타 | 레벨업 카드에서 해당 티어 메타 1택 |",
        "| 능력치 중복 | 같은 밴드 안 동일 능력치 재선택 불가 |",
        "| 티어 승급 후 | 실버에서 고른 능력치 3종만 계속 상승 |",
        "| 능력치 % | 실버 +4% / 골드 +8% / 프리즘 +12% - 동일 키 합산 |",
        "| 무기 골드 메타 | `mutex: gold_form` 무기당 1개 |",
        "| 지원 메타 | 지원별 `*_gold` / `*_prism` mutex |",
        "| 제외 | 낡은 권총(pistol), 각성 `aw_*` |",
        "",
        "> 무기와 지원 모두 동일: 첫 장착이 실버 메타 슬롯을 채운다. 그 다음 레벨업부터 능력치 3칸, 이후 골드/프리즘 메타.",
        "",
        "## 능력치 풀",
        "",
        "### 무기",
        "",
        "| id | 이름 | 비고 |",
        "|----|------|------|",
    ]
    for sid, sname in WSTAT:
        note = "저격총 제외" if sid in SNIPER_SKIP else ""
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
            stats_label = "데미지/장전/사거리/치명 중 3"
        else:
            stats_label = "데미지/공속/장탄/장전/사거리/치명 중 3"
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
        stats_label = "피해/쿨타임/범위 3종 - 실버에서 고정"
        parts.append(f"### {name} (`{pid}`)")
        parts.append("")
        parts.append(mermaid_item(f"s_{pid}", name, traits, stats_label))
        parts.append("")
        parts.append(trait_table(traits, name))
        parts.append("")

    return "\n".join(parts).rstrip() + "\n"


def md_to_html_body(md: str) -> str:
    """Minimal markdown -> HTML for headings/tables/mermaid/paragraphs."""
    out: list[str] = []
    lines = md.splitlines()
    i = 0
    in_table = False
    while i < len(lines):
        line = lines[i]
        if line.startswith("```mermaid"):
            i += 1
            block: list[str] = []
            while i < len(lines) and lines[i].strip() != "```":
                block.append(lines[i])
                i += 1
            i += 1  # closing fence
            code = html.escape("\n".join(block))
            out.append(f'<pre class="mermaid">{code}</pre>')
            in_table = False
            continue
        if line.startswith("```"):
            i += 1
            block = []
            while i < len(lines) and lines[i].strip() != "```":
                block.append(html.escape(lines[i]))
                i += 1
            i += 1
            out.append("<pre><code>" + "\n".join(block) + "</code></pre>")
            in_table = False
            continue
        if line.startswith("|") and i + 1 < len(lines) and re.match(r"^\|[\s\-:|]+\|$", lines[i + 1]):
            headers = [c.strip() for c in line.strip("|").split("|")]
            i += 2
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                rows.append([c.strip() for c in lines[i].strip("|").split("|")])
                i += 1
            out.append("<table><thead><tr>" + "".join(f"<th>{_inline(h)}</th>" for h in headers) + "</tr></thead><tbody>")
            for row in rows:
                out.append("<tr>" + "".join(f"<td>{_inline(c)}</td>" for c in row) + "</tr>")
            out.append("</tbody></table>")
            in_table = False
            continue
        if line.startswith("### "):
            out.append(f"<h3 id=\"{html.escape(_slug(line[4:]))}\">{_inline(line[4:])}</h3>")
        elif line.startswith("## "):
            out.append(f"<h2 id=\"{html.escape(_slug(line[3:]))}\">{_inline(line[3:])}</h2>")
        elif line.startswith("# "):
            out.append(f"<h1>{_inline(line[2:])}</h1>")
        elif line.startswith("> "):
            out.append(f'<p class="note">{_inline(line[2:])}</p>')
        elif line.strip() == "":
            pass
        else:
            out.append(f"<p>{_inline(line)}</p>")
        i += 1
        _ = in_table
    return "\n".join(out)


def _slug(text: str) -> str:
    return re.sub(r"[^a-zA-Z0-9가-힣_-]+", "-", text).strip("-").lower()


def _inline(text: str) -> str:
    text = html.escape(text)
    text = re.sub(r"`([^`]+)`", r"<code>\1</code>", text)
    text = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(
        r"\[([^\]]+)\]\(([^)]+)\)",
        r'<a class="ext" href="\2">\1</a>',
        text,
    )
    text = text.replace("&lt;br/&gt;", "<br/>").replace("&lt;br&gt;", "<br/>")
    return text


def write_html(md: str) -> None:
    body = md_to_html_body(md)
    page = f"""<!DOCTYPE html>
<html lang="ko">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>메타 진행 흐름 · Survivor Arena</title>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans+KR:wght@400;500;600;700&family=Syne:wght@700;800&display=swap" rel="stylesheet">
  <style>
    :root {{
      --bg: #0e1216; --panel: #161c23; --panel-2: #1b232c; --line: #2a3440;
      --text: #e8eef4; --muted: #9aa8b6; --accent: #3ecf8e; --accent-2: #5ec8ff;
    }}
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0; font-family: "IBM Plex Sans KR", system-ui, sans-serif; color: var(--text);
      background: radial-gradient(1000px 520px at 0% -5%, #1a2834 0%, transparent 55%), var(--bg);
      line-height: 1.65;
    }}
    .wrap {{ width: min(980px, calc(100% - 2rem)); margin: 0 auto; padding: 2rem 0 4rem; }}
    header.top {{
      display: flex; flex-wrap: wrap; gap: 0.75rem 1rem; align-items: baseline;
      justify-content: space-between; padding-bottom: 1rem; border-bottom: 1px solid var(--line);
      margin-bottom: 1.5rem;
    }}
    .brand {{ font-family: Syne, sans-serif; font-weight: 800; font-size: 1.5rem; margin: 0; }}
    .brand span {{ color: var(--accent-2); }}
    .links a {{ color: var(--muted); text-decoration: none; margin-left: 0.85rem; font-size: 0.92rem; }}
    .links a:hover {{ color: var(--text); }}
    article {{
      background: linear-gradient(180deg, var(--panel-2), var(--panel));
      border: 1px solid var(--line); border-radius: 14px; padding: 1.35rem 1.4rem 1.5rem;
    }}
    h1, h2, h3 {{ font-family: Syne, sans-serif; letter-spacing: -0.02em; }}
    h1 {{ margin-top: 0; }}
    h2 {{ margin-top: 2rem; border-top: 1px solid var(--line); padding-top: 1.2rem; }}
    h3 {{ margin-top: 1.6rem; color: var(--accent-2); }}
    p.note {{
      background: #141a14; border: 1px solid #2a4032; border-radius: 10px;
      padding: 0.85rem 1rem; color: #c7e6d3; font-size: 0.92rem;
    }}
    table {{ width: 100%; border-collapse: collapse; font-size: 0.9rem; margin: 0.6rem 0 1rem; }}
    th, td {{ border-top: 1px solid var(--line); padding: 0.55rem; vertical-align: top; text-align: left; }}
    th {{ color: var(--muted); font-size: 0.78rem; text-transform: uppercase; letter-spacing: 0.04em; }}
    code {{
      font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; font-size: 0.86em;
      background: #0b0f13; border: 1px solid var(--line); border-radius: 5px; padding: 0.05rem 0.35rem;
    }}
    a.ext {{ color: var(--accent-2); text-decoration: none; }}
    a.ext:hover {{ text-decoration: underline; }}
    .mermaid {{
      background: #0b0f13; border: 1px solid var(--line); border-radius: 10px;
      padding: 0.8rem; overflow-x: auto; margin: 0.6rem 0 1rem;
    }}
    .preview {{ display: grid; gap: 0.75rem; margin: 1rem 0; }}
    .preview img {{ width: 100%; border-radius: 10px; border: 1px solid var(--line); }}
  </style>
</head>
<body>
  <div class="wrap">
    <header class="top">
      <h1 class="brand">Survivor Arena <span>Meta Flow</span></h1>
      <div class="links">
        <a href="../">홈</a>
        <a href="../play.html">플레이</a>
        <a href="./">설계 레퍼런스</a>
      </div>
    </header>
    <div class="preview">
      <a class="ext" href="./meta-progress-flow-weapons.png">무기 흐름 PNG</a>
      <a class="ext" href="./meta-progress-flow-supports.png">지원 흐름 PNG</a>
      <a class="ext" href="./meta-progress-flow.png">전체 PNG</a>
    </div>
    <article>
{body}
    </article>
  </div>
  <script type="module">
    import mermaid from "https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.esm.min.mjs";
    mermaid.initialize({{ startOnLoad: true, theme: "dark", securityLevel: "loose" }});
  </script>
</body>
</html>
"""
    OUT_HTML.parent.mkdir(parents=True, exist_ok=True)
    OUT_HTML.write_text(page, encoding="utf-8")
    print(f"wrote {OUT_HTML}")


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
            if band == "silver":
                label = "실버 메타: 기본 형태 자동 채움"
            else:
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
        "장착=실버메타 자동 | 밴드=메타1+능력치3 | 능력치 중복금지 | 실버 3종 고정 후 골드/프리즘 상승",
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
            if band == "silver":
                label = "실버 메타: 기본 형태 자동 채움"
            else:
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
            if band == "silver":
                label = "실버 메타: 기본 형태 자동 채움"
            else:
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
    wtraits, straits = collect_traits()
    worder = pickable_weapons(wnames, wtraits)

    md = build_md(wnames, pnames, wtraits, straits, worder)
    OUT_MD.write_text(md, encoding="utf-8")
    print(f"wrote {OUT_MD} ({len(md)} chars)")
    write_html(md)

    weapon_items = []
    for wid in worder:
        stats_note = "4풀 중 3" if wid == "sniper" else "6풀 중 3"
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
