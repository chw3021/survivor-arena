# -*- coding: utf-8 -*-
"""Regenerate docs/survivor-arena-systems.xmind from augment/weapon catalogs."""
from __future__ import annotations

import re
import uuid
import zipfile
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "survivor-arena-systems.xmind"
CATALOG = ROOT / "scripts" / "augment_catalog.gd"
WEAPON = ROOT / "scripts" / "weapon_catalog.gd"
WEAPON_ORDER = [
	"pierce_pistol", "shotgun", "assault_rifle", "flamethrower", "taser",
	"grenade_launcher", "sniper", "machine_gun", "emp_launcher",
]
WEAPON_FALLBACK = {
	"pierce_pistol": "관통 권총", "shotgun": "샷건", "assault_rifle": "자동화기",
	"flamethrower": "화염방사기", "taser": "레이저 소총", "grenade_launcher": "유탄발사기",
	"sniper": "저격총", "machine_gun": "기관총", "emp_launcher": "EMP발사기",
}
TIER_KO = {"silver": "실버", "gold": "골드", "prism": "프리즘"}


def nid() -> str:
	return uuid.uuid4().hex[:16]


def parse_dicts(text: str, const_name: str) -> list[dict]:
	m = re.search(rf"const {const_name} := \[(.*?)\n\]", text, re.S)
	if not m:
		return []
	items: list[dict] = []
	for block in re.finditer(r"\{([^{}]*)\}", m.group(1)):
		d: dict = {}
		chunk = block.group(1)
		for km in re.finditer(r'"(\w+)":\s*"([^"]*)"', chunk):
			d[km.group(1)] = km.group(2)
		for km in re.finditer(r'"(\w+)":\s*(\d+)', chunk):
			d[km.group(1)] = int(km.group(2))
		pm = re.search(r'"parts":\s*\[(.*?)\]', chunk)
		if pm:
			d["parts"] = re.findall(r'"([^"]+)"', pm.group(1))
		if d.get("id") or d.get("result") or d.get("base"):
			items.append(d)
	return items


def parse_weapon_names(text: str) -> dict[str, str]:
	return {
		m.group(1): m.group(2)
		for m in re.finditer(r'"id":\s*"([^"]+)"\s*,\s*\n\s*"name":\s*"([^"]+)"', text)
	}


def topic_xml(title: str, children: list[str] | None = None, note: str | None = None, labels: list[str] | None = None) -> str:
	parts = [f'<topic id="{nid()}">', f"<title>{escape(title)}</title>"]
	if labels:
		parts.append("<labels>" + "".join(f"<label>{escape(lb)}</label>" for lb in labels) + "</labels>")
	if note:
		parts.append("<notes><plain>" + escape(note) + "</plain></notes>")
	if children:
		parts.append('<children><topics type="attached">' + "".join(children) + "</topics></children>")
	parts.append("</topic>")
	return "".join(parts)


def main() -> None:
	cat = CATALOG.read_text(encoding="utf-8")
	wtxt = WEAPON.read_text(encoding="utf-8")
	choices = parse_dicts(cat, "CHOICES")
	awakenings = parse_dicts(cat, "AUGMENT_AWAKENINGS")
	weapon_aw = parse_dicts(cat, "WEAPON_AWAKENING_LIST")
	wnames = parse_weapon_names(wtxt)
	for k, v in WEAPON_FALLBACK.items():
		wnames.setdefault(k, v)
	by_id = {c["id"]: c for c in choices if "id" in c}
	stats = [c for c in choices if c.get("kind") == "stat"]
	supports = [c for c in choices if c.get("kind") == "support"]
	augments = [c for c in choices if c.get("kind") == "augment"]

	rules = topic_xml("시스템 규칙", [
		topic_xml("슬롯 6칸", [
			topic_xml("포함: 지원 / 무기증강 / 각성"),
			topic_xml("제외: 능력치(스탯), 체력회복"),
		]),
		topic_xml("티어 상호배타", [
			topic_xml("실버/골드/프리즘: 무기당 티어별 신규 1종만"),
			topic_xml("골드는 gold_form 상호배타도 유지"),
			topic_xml("이미 고른 티어는 보유분 강화만 가능"),
			topic_xml("마일스톤 부족분은 능력치/지원으로 보충 (다른 티어 금지)"),
		]),
		topic_xml("레벨업 선택", [
			topic_xml("비-5배수: 능력치 + 지원"),
			topic_xml("5배수: 티어 증강"),
			topic_xml("찍을 게 없으면: 체력 회복(heal_pack)"),
		]),
	])

	stat_nodes = [
		topic_xml(s["name"], note=f"id={s['id']}\n{s.get('desc','')}", labels=["능력치", "슬롯외"])
		for s in stats
	]
	stat_nodes.append(topic_xml(
		"체력 회복 (heal_pack)",
		note="선택지 고갈 시 폴백. 최대체력 30% 회복",
		labels=["힐", "슬롯외"],
	))
	stats_root = topic_xml("능력치 (슬롯 별도)", stat_nodes)

	support_aw = [a for a in awakenings if a.get("bag") == "support"]
	support_nodes = []
	for s in supports:
		partner_note = ""
		for a in support_aw:
			parts = a.get("parts", [])
			if s["id"] in parts:
				other = parts[0] if parts[1] == s["id"] else parts[1]
				partner_note = f"조합: {by_id.get(other, {}).get('name', other)} Lv5 -> {a['name']}"
				break
		support_nodes.append(topic_xml(
			s["name"],
			note=f"id={s['id']}\n{s.get('desc','')}\n{partner_note}",
			labels=["지원", "슬롯"],
		))
	saw_nodes = []
	for a in support_aw:
		p0 = by_id.get(a["parts"][0], {}).get("name", a["parts"][0])
		p1 = by_id.get(a["parts"][1], {}).get("name", a["parts"][1])
		saw_nodes.append(topic_xml(
			a["name"],
			[topic_xml(f"재료A: {p0} (Lv5)"), topic_xml(f"재료B: {p1} (Lv5)")],
			note=a.get("desc", ""),
			labels=["지원각성"],
		))
	support_root = topic_xml("지원 / 포격지원", [
		topic_xml("지원 목록", support_nodes),
		topic_xml("지원 각성 (5쌍)", saw_nodes),
	])

	weapon_branch = []
	for wid in WEAPON_ORDER:
		wname = wnames.get(wid, wid)
		w_augs = [a for a in augments if a.get("weapon") == wid]
		tier_map: dict[str, list] = {"silver": [], "gold": [], "prism": []}
		for a in w_augs:
			tier_map.setdefault(a.get("tier", "silver"), []).append(a)
		tier_nodes = []
		for tier in ("silver", "gold", "prism"):
			kids = []
			for a in tier_map.get(tier, []):
				labs = [TIER_KO.get(tier, tier), "티어1종"]
				if a.get("mutex"):
					labs.append("mutex:" + a["mutex"])
				kids.append(topic_xml(a["name"], note=f"id={a['id']}\n{a.get('desc','')}", labels=labs))
			tier_nodes.append(topic_xml(TIER_KO.get(tier, tier) + " (신규 1종)", kids))
		linked = []
		for a in awakenings:
			if a.get("bag") == "support":
				continue
			if any(by_id.get(p, {}).get("weapon") == wid for p in a.get("parts", [])):
				p0 = by_id.get(a["parts"][0], {}).get("name", a["parts"][0])
				p1 = by_id.get(a["parts"][1], {}).get("name", a["parts"][1])
				linked.append(topic_xml(
					a["name"],
					[topic_xml(f"{p0} + {p1} (둘 다 Lv5)")],
					note=a.get("desc", ""),
					labels=["증강각성"],
				))
		wa = next((x for x in weapon_aw if x.get("base") == wid), None)
		wa_nodes = []
		if wa:
			req = by_id.get(wa.get("require", ""), {}).get("name", wa.get("require", ""))
			wa_nodes.append(topic_xml(
				f"무기각성: {wa['name']}",
				[topic_xml("조건: 무기 Lv5"), topic_xml(f"조건: {req} Lv5")],
				note=wa.get("desc", ""),
				labels=["무기각성"],
			))
		weapon_branch.append(topic_xml(wname, [
			topic_xml("증강", tier_nodes),
			topic_xml("증강 조합 각성", linked or [topic_xml("(없음)")]),
			topic_xml("무기 강화/각성", wa_nodes or [topic_xml("무기 Lv1-5")]),
		], labels=["무기"]))

	all_aug_aw = [a for a in awakenings if a.get("bag") != "support"]
	aw_list = []
	for a in all_aug_aw:
		p0 = by_id.get(a["parts"][0], {}).get("name", a["parts"][0])
		p1 = by_id.get(a["parts"][1], {}).get("name", a["parts"][1])
		aw_list.append(topic_xml(a["name"], [topic_xml(f"{p0} + {p1}")], note=a.get("desc", ""), labels=["증강각성"]))
	waw_list = []
	for wa in weapon_aw:
		req = by_id.get(wa.get("require", ""), {}).get("name", wa.get("require", ""))
		base = wnames.get(wa["base"], wa["base"])
		waw_list.append(topic_xml(
			f"{base} -> {wa['name']}",
			[topic_xml(f"무기Lv5 + {req} Lv5")],
			note=wa.get("desc", ""),
			labels=["무기각성"],
		))

	root = topic_xml("Survivor Arena 시스템", [
		rules,
		stats_root,
		support_root,
		topic_xml("무기 / 증강 / 무기각성", weapon_branch),
		topic_xml("증강 조합 각성 전체", aw_list),
		topic_xml("무기 각성 전체", waw_list),
	], note="augment_catalog.gd 기준 자동 생성")

	content = (
		'<?xml version="1.0" encoding="UTF-8" standalone="no"?>'
		'<xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">'
		f'<sheet id="{nid()}">{root}</sheet></xmap-content>'
	)
	meta = (
		'<?xml version="1.0" encoding="UTF-8" standalone="no"?>'
		'<meta xmlns="urn:xmind:xmap:xmlns:meta:2.0" version="2.0">'
		"<Author><Name>survivor-arena</Name></Author></meta>"
	)
	manifest = (
		'<?xml version="1.0" encoding="UTF-8" standalone="no"?>'
		'<manifest xmlns="urn:xmind:xmap:xmlns:manifest:1.0">'
		'<file-entry full-path="content.xml" media-type="text/xml"/>'
		'<file-entry full-path="meta.xml" media-type="text/xml"/>'
		'<file-entry full-path="META-INF/" media-type=""/>'
		'<file-entry full-path="META-INF/manifest.xml" media-type="text/xml"/>'
		"</manifest>"
	)
	OUT.parent.mkdir(parents=True, exist_ok=True)
	with zipfile.ZipFile(OUT, "w", compression=zipfile.ZIP_DEFLATED) as zf:
		zf.writestr("content.xml", content.encode("utf-8"))
		zf.writestr("meta.xml", meta.encode("utf-8"))
		zf.writestr("META-INF/manifest.xml", manifest.encode("utf-8"))
	print("wrote", OUT)


if __name__ == "__main__":
	main()
