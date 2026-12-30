"""Render the same navigation into the static hub, guides and generated reports."""
import re
from pathlib import Path

SITE = Path(__file__).resolve().parents[1] / "site"
REPORTS = {
    "docs/arsenal-waves.html": "이전 실전 자동전투",
    "balance/index.html": "이전 전투 분석",
    "docs/synergy-balance.html": "이전 합동 공격 밸런스",
    "balance/battles.html": "이전 자동전투",
    "docs/arsenal-balance.html": "고정 표적",
    "docs/synergy-balance-archive.html": "통합 전 밸런스",
    "docs/joint-report.html": "이전 합동 공격",
    "docs/synergy-growth.html": "이전 연계 성장",
    "docs/synergy-report.html": "이전 시너지 실험",
}
ARCHIVE = next(iter(REPORTS))
CATEGORIES = {
    "docs/index.html": "게임 가이드",
    "docs/arsenal.html": "무기·증강 도감",
    "docs/synergies.html": "무기 시너지",
    "docs/monsters.html": "몬스터 도감",
    "docs/meta-progress-flow.html": "장비 성장",
    "docs/elemental-combat-plan.html": "전투 개편안",
    ARCHIVE: "이전 실험",
}


def menu(pages, selected, base, build):
    links = []
    for path, title in pages.items():
        current = ' aria-current="page"' if path == selected else ""
        links.append(f'<a href="{base}{path}?v={build}"{current}>{title}</a>')
    return "\n".join(links)


def navigation(page, base, build):
    category = page if page in CATEGORIES else ARCHIVE if page in REPORTS else None
    header = f"""<a class="arena-skip" href="#arena-main">본문 바로가기</a>
<header class="arena-bar" id="arena-top">
 <div class="wrap arena-row">
  <a class="arena-logo" href="{base}index.html?v={build}" aria-label="Survivor Arena 홈">
   <svg viewBox="0 0 24 24" aria-hidden="true" shape-rendering="crispEdges">
    <path d="M11 0h2v4h-2zM2 5h3v3H2zm17 0h3v3h-3zM8 6h8v2h2v2h2v5H4v-5h2V8h2zM0 12h2v2H0zm22 0h2v2h-2z"/>
    <path fill="#ff8462" d="M0 17h24v2H0zm5 4h14v2H5z"/>
   </svg>
   <span>SURVIVOR <b>ARENA</b></span>
  </a>
  <details class="arena-menu"><summary aria-label="사이트 메뉴" aria-controls="arena-links">
   <svg viewBox="0 0 20 20" aria-hidden="true"><path d="M1 3h18v2H1zM1 9h18v2H1zM1 15h18v2H1z"/></svg>
  </summary></details>
  <nav class="arena-links" id="arena-links" aria-label="정보 사이트">
   {menu(CATEGORIES, category, base, build)}
  </nav>
  <a class="arena-play" href="{base}play.html?v={build}"><svg viewBox="0 0 16 16" aria-hidden="true"><path d="M2 1h3v2h3v2h3v2h3v2h-3v2H8v2H5v2H2Z"/></svg>게임 시작</a>
 </div>
</header>"""
    if page in REPORTS:
        header += f'<aside class="wrap" style="padding:14px 16px;color:#ffe4a1;background:#392d2a;border-left:4px solid #f6bf68"><strong>속성 전투 개편 전 기록</strong> · 이 페이지의 무기, 조작 방식과 측정값은 이전 버전 기준입니다. <a href="{base}docs/arsenal.html?v={build}" style="text-decoration:underline">현재 무기 도감</a></aside>'
        header += f'\n<nav class="wrap arena-reports" aria-label="실험 기록">{menu(REPORTS, page, base, build)}</nav>'
    return header


def render(html, page, build):
    base = "./" if page == "index.html" else "../"
    for marker in ("<!--arena-header-->", "<main", "<head>"):
        if html.count(marker) != 1:
            raise ValueError(f"Expected a single {marker} in {page}")
    # Use the same cache key for links in the guide text as in the header.
    html = re.sub(r'href="(\.\.?/[\w./-]+\.html)(?=["#])', rf'href="\1?v={build}', html)
    if page == "index.html":
        html = html.replace("<!--arena-links-->", menu(CATEGORIES, None, base, build))
    else:
        if html.count("<!--arena-footer-->") != 1:
            raise ValueError(f"Missing guide footer in {page}")
        footer = f"""<footer class="arena-footer"><div class="wrap">
 <a href="{base}index.html?v={build}">Survivor Arena</a><a href="{base}docs/index.html?v={build}">게임 가이드</a>
 <a href="{base}{ARCHIVE}?v={build}">이전 실험</a><a href="#arena-top">맨 위로 ↑</a>
</div></footer>"""
        html = html.replace("<!--arena-footer-->", footer)
    style = f'<link rel="stylesheet" href="{base}guide.css?v={build}">'
    first_style = min(i for i in (html.find("<style"), html.find('<link rel="stylesheet"'), html.index("</head>")) if i >= 0)
    html = html.replace('href="./report.css"', f'href="./report.css?v={build}"')
    html = html[:first_style] + style + "\n" + html[first_style:]
    return html.replace("<!--arena-header-->", navigation(page, base, build)).replace("<main", '<main id="arena-main"', 1)


def combat_plan(template):
    from markdown import Markdown
    from markdown.extensions.toc import TocExtension

    source = SITE.parent / "docs" / "elemental-combat-plan.md"
    md = Markdown(extensions=["tables", TocExtension(toc_depth="2-3")])
    body = md.convert(source.read_text(encoding="utf-8-sig"))
    repo = "https://github.com/chw3021/survivor-arena/blob/main/"
    body = body.replace('href="../scripts/', f'href="{repo}scripts/')
    body = body.replace('href="arsenal-prototype.md"', f'href="{repo}docs/arsenal-prototype.md"')
    body = body.replace("<table>", '<div class="scroll" tabindex="0"><table>').replace("</table>", "</table></div>")
    return template.replace("<!--plan-toc-->", md.toc).replace("<!--plan-body-->", body)


def publish(out, build):
    (out / "guide.css").write_bytes((SITE / "guide.css").read_bytes())
    for page in CATEGORIES.keys() | REPORTS.keys():
        path = out / page
        html = path.read_text(encoding="utf-8")
        if page == "docs/elemental-combat-plan.html":
            html = combat_plan(html)
        path.write_text(render(html, page, build), encoding="utf-8")
