class_name AugmentCatalog
extends Object

## 인게임 선택지 카탈로그.
## kind: weapon | stat | pstat | support | augment | passive_augment
## tier: weapon | basic | support | silver | gold | prism
## 무기메타/패시브메타: 밴드당 특성1 + 능력치3.
## 첫 무기 픽 / 첫 지원 장비 픽이 실버 특성1(젬1)을 채움. 이후 능력치3 → 다음 밴드.

const CHOICES := [
	# 도전 보상으로 추가되는 무기별 실버 특성
	{"id": "pp_sun", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "unlock": "last", "name": "일점 돌파", "desc": "관통 +2, 탄창 2발 감소", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_sun", "kind": "augment", "tier": "silver", "weapon": "shotgun", "unlock": "solo", "name": "좁은 길", "desc": "산탄 퍼짐 40% 감소, 피해 +15%", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ft_sun", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "unlock": "blood", "name": "붉은 숨결", "desc": "체력이 절반 이하면 피해 +45%", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ar_sun", "kind": "augment", "tier": "silver", "weapon": "assault_rifle", "unlock": "march", "name": "기동 사격", "desc": "이동 중 연사 속도 +25%", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_sun", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "unlock": "rise_4", "name": "예비 탄띠", "desc": "탄창 +35발, 재장전 시간 +10%", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_sun", "kind": "augment", "tier": "silver", "weapon": "sniper", "unlock": "rise_5", "name": "첫 빛", "desc": "탄창 첫 사격 피해 +35%", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "lz_sun", "kind": "augment", "tier": "silver", "weapon": "taser", "unlock": "rise_8", "name": "섬광", "desc": "충전 시간 -25%, 피해 -10%. 리피터는 대신 3발마다 충전탄", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "gl_sun", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "unlock": "silent", "name": "열풍", "desc": "폭발 범위 +30%, 탄창 1발 감소", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "em_sun", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "unlock": "fortune", "name": "자기 가속", "desc": "탄속 +45%, 피해 +10%", "dmg_type": DamageTypes.Type.ELECTRIC},
	# --- 무기 스탯 ---
	{"id": "stat_damage", "kind": "stat", "tier": "basic", "name": "데미지 상승", "desc": "무기 피해 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_aspeed", "kind": "stat", "tier": "basic", "name": "공격속도 상승", "desc": "공격속도 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_ammo", "kind": "stat", "tier": "basic", "name": "장탄수 증가", "desc": "탄창 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_reload", "kind": "stat", "tier": "basic", "name": "장전속도 상승", "desc": "재장전 시간 감소", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_range", "kind": "stat", "tier": "basic", "name": "사거리/범위 증가", "desc": "사거리와 범위 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_crit_dmg", "kind": "stat", "tier": "basic", "name": "치명타 데미지 증가", "desc": "치명타 피해 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},

	# --- 패시브 능력치는 런타임 id: pstat:{support}:{dmg|cd|area} (장비별, 중복 가능) ---

	# --- 공통 지원 (슬롯 최대 4). 메타 특성은 support 필드 참조 ---
	{"id": "bomb_support", "kind": "support", "tier": "support", "name": "폭격 지원", "desc": "가까운 시선에 넓고 느린 한 방", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "auto_mine", "kind": "support", "tier": "support", "name": "자동 지뢰", "desc": "발밑 자동 지뢰", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "explosive_rounds", "kind": "support", "tier": "support", "name": "폭발탄약 보급", "desc": "일정 발수마다 명중 지점 폭발 (최소 간격 0.65초)", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "sniper_support", "kind": "support", "tier": "support", "name": "저격 지원", "desc": "특성마다 저격 대상 +1. 첫 대상 이후 피해 55%", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "auto_turret", "kind": "support", "tier": "support", "name": "자동포탑", "desc": "주변 포탑 자동공격", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "orbit_laser", "kind": "support", "tier": "support", "name": "궤도 레이저", "desc": "하늘에서 직선 레이저", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "combat_drone", "kind": "support", "tier": "support", "name": "전투드론", "desc": "따라다니며 자동공격", "dmg_type": DamageTypes.Type.NONE},
	{"id": "tesla_coil", "kind": "support", "tier": "support", "name": "테슬라코일", "desc": "조준 방향에 코일을 설치하고 그 자리에서 방전", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "emp_shockwave", "kind": "support", "tier": "support", "name": "EMP충격파", "desc": "최소 0.60초 간격으로 EMP 방출. 프리즘은 범위 안 적이 하나면 집중 방전", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "mortar_support", "kind": "support", "tier": "support", "name": "박격포 지원", "desc": "플레이어 사방에 포탄이 떨어진다. 특성을 찍을수록 3발에서 8발", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 지원 메타 (고유 효과). 티어당 선택지 3개 ==========
	{"id": "am_chain", "kind": "passive_augment", "tier": "silver", "support": "auto_mine", "name": "연쇄 기폭", "desc": "지뢰 폭발 시 주변에 2차 파편 폭발", "effect": "mine_chain", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_decoy", "kind": "passive_augment", "tier": "silver", "support": "auto_mine", "name": "미끼 매설", "desc": "지뢰를 하나 더 심는다", "effect": "mine_twin", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_quick", "kind": "passive_augment", "tier": "silver", "support": "auto_mine", "name": "연막 매설", "desc": "매설 순간 주변 적을 둔화시킨다", "effect": "mine_smoke", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_cluster", "kind": "passive_augment", "tier": "gold", "support": "auto_mine", "mutex": "am_gold", "name": "집속 지뢰", "desc": "폭발이 짧게 3연타로 갈라진다", "effect": "mine_cluster", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_seek", "kind": "passive_augment", "tier": "gold", "support": "auto_mine", "mutex": "am_gold", "name": "추적 지뢰", "desc": "폭발 직전에 주변 적을 지뢰 중심으로 끌어당긴다", "effect": "mine_pull", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_wide", "kind": "passive_augment", "tier": "gold", "support": "auto_mine", "mutex": "am_gold", "name": "도약 지뢰", "desc": "설치할 때 가까운 적 쪽으로 지뢰가 도약한다", "effect": "mine_hop", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_nuke", "kind": "passive_augment", "tier": "prism", "support": "auto_mine", "mutex": "am_prism", "name": "전술핵 지뢰", "desc": "폭발 반경이 크게 커지고 화염 잔광", "effect": "mine_nuke", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_barrage", "kind": "passive_augment", "tier": "prism", "support": "auto_mine", "mutex": "am_prism", "name": "섬광 지뢰", "desc": "적을 둔화시키고 더 넓은 범위에 2차 폭발", "effect": "mine_flash", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_trapnet", "kind": "passive_augment", "tier": "prism", "support": "auto_mine", "mutex": "am_prism", "name": "함정망", "desc": "전방 양쪽에 소형 지뢰를 하나씩 추가 설치", "effect": "mine_trapnet", "dmg_type": DamageTypes.Type.EXPLOSION},

	{"id": "bs_dual", "kind": "passive_augment", "tier": "silver", "support": "bomb_support", "name": "쌍투하", "desc": "폭격을 한 번 더 떨어뜨린다", "effect": "bomb_dual", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_mark", "kind": "passive_augment", "tier": "silver", "support": "bomb_support", "name": "유도 표식", "desc": "가장 가까운 적을 추적. 핀포인트가 빗나가면 대신 유도", "effect": "bomb_home", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_fast", "kind": "passive_augment", "tier": "silver", "support": "bomb_support", "name": "파편 폭격", "desc": "폭격 직전 착탄점 주변에 십자형 파편 폭발", "effect": "bomb_shrapnel", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_napalm", "kind": "passive_augment", "tier": "gold", "support": "bomb_support", "mutex": "bs_gold", "name": "네이팜", "desc": "탄착 후 잔화 폭발이 한 번 더", "effect": "bomb_napalm", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_carpet", "kind": "passive_augment", "tier": "gold", "support": "bomb_support", "mutex": "bs_gold", "name": "융단 투하", "desc": "탄착점 주변에 소형 폭격 3발", "effect": "bomb_carpet", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_shock", "kind": "passive_augment", "tier": "gold", "support": "bomb_support", "mutex": "bs_gold", "name": "충격 폭격", "desc": "탄착 시 적을 강하게 밀어낸다", "effect": "bomb_shock", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_doomsday", "kind": "passive_augment", "tier": "prism", "support": "bomb_support", "mutex": "bs_prism", "name": "종말 투하", "desc": "초대형 폭심과 충격파", "effect": "bomb_doom", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_orbit", "kind": "passive_augment", "tier": "prism", "support": "bomb_support", "mutex": "bs_prism", "name": "고리 폭격", "desc": "착탄 뒤 고리 모양으로 잔해가 터진다", "effect": "bomb_ring", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_precision", "kind": "passive_augment", "tier": "prism", "support": "bomb_support", "mutex": "bs_prism", "name": "핀포인트", "desc": "조준선의 적에게 정밀 폭격 후 소형 폭탄을 추가 투하", "effect": "bomb_pin", "dmg_type": DamageTypes.Type.EXPLOSION},

	{"id": "er_ricochet", "kind": "passive_augment", "tier": "silver", "support": "explosive_rounds", "name": "도비 폭약", "desc": "폭발탄이 근처 적에게 한 번 더 튀김", "effect": "er_bounce", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_trail", "kind": "passive_augment", "tier": "silver", "support": "explosive_rounds", "name": "작열 궤적", "desc": "폭발 위치에 잔화 장판", "effect": "er_trail", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_pack", "kind": "passive_augment", "tier": "silver", "support": "explosive_rounds", "name": "연속 뇌관", "desc": "폭발이 전방으로 한 번 더 이어진다", "effect": "er_spread", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_burst", "kind": "passive_augment", "tier": "gold", "support": "explosive_rounds", "mutex": "er_gold", "name": "연발 뇌관", "desc": "폭발탄이 짧은 2연폭", "effect": "er_double", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_shock", "kind": "passive_augment", "tier": "gold", "support": "explosive_rounds", "mutex": "er_gold", "name": "충격 폭약", "desc": "폭발 시 강한 넉백", "effect": "er_knock", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_heat", "kind": "passive_augment", "tier": "gold", "support": "explosive_rounds", "mutex": "er_gold", "name": "고열 탄두", "desc": "폭발 직후 같은 자리가 한 번 더 타오른다", "effect": "er_heat", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_cataclysm", "kind": "passive_augment", "tier": "prism", "support": "explosive_rounds", "mutex": "er_prism", "name": "대격변 탄", "desc": "폭발 반경과 화염이 대폭 강화", "effect": "er_big", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_storm", "kind": "passive_augment", "tier": "prism", "support": "explosive_rounds", "mutex": "er_prism", "name": "폭염 폭풍", "desc": "폭발 주변에 불길이 세 갈래로 남는다", "effect": "er_storm", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_core", "kind": "passive_augment", "tier": "prism", "support": "explosive_rounds", "mutex": "er_prism", "name": "공명 코어", "desc": "폭발과 함께 전격이 퍼진다", "effect": "er_core", "dmg_type": DamageTypes.Type.ELECTRIC},

	{"id": "ss_mark", "kind": "passive_augment", "tier": "silver", "support": "sniper_support", "name": "표적 마킹", "desc": "저격 지원 명중 적에게 추가 표식 피해", "effect": "ss_mark", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_pierce", "kind": "passive_augment", "tier": "silver", "support": "sniper_support", "name": "관통 지원", "desc": "지원탄이 적을 관통해 뒤쪽도 타격", "effect": "ss_pierce", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_cool", "kind": "passive_augment", "tier": "silver", "support": "sniper_support", "name": "예광 조준", "desc": "발사 전에 조준 광선으로 표적 주변 적을 1초간 50% 둔화", "effect": "ss_trace", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_volley", "kind": "passive_augment", "tier": "gold", "support": "sniper_support", "mutex": "ss_gold", "name": "지원 연사", "desc": "저격 지원이 2연발", "effect": "ss_double", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_exec", "kind": "passive_augment", "tier": "gold", "support": "sniper_support", "mutex": "ss_gold", "name": "처형 조준", "desc": "체력 낮은 적에게 추가 피해", "effect": "ss_execute", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_focus", "kind": "passive_augment", "tier": "gold", "support": "sniper_support", "mutex": "ss_gold", "name": "약점 조준", "desc": "체력이 낮은 적부터 저격한다", "effect": "ss_focus", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_rail", "kind": "passive_augment", "tier": "prism", "support": "sniper_support", "mutex": "ss_prism", "name": "레일 지원", "desc": "레이저 궤적과 함께 고위력 일격", "effect": "ss_rail", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_horizon", "kind": "passive_augment", "tier": "prism", "support": "sniper_support", "mutex": "ss_prism", "name": "지평선 사격", "desc": "먼 적부터 저격. 약점 조준과 함께 쓰면 거리와 남은 체력을 함께 고려", "effect": "ss_far", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_ghost", "kind": "passive_augment", "tier": "prism", "support": "sniper_support", "mutex": "ss_prism", "name": "유령 탄도", "desc": "같은 자리에 잔상 저격이 한 번 더 떨어진다", "effect": "ss_ghost", "dmg_type": DamageTypes.Type.PIERCE},

	{"id": "at_twin", "kind": "passive_augment", "tier": "silver", "support": "auto_turret", "name": "이중 총열", "desc": "다른 적에게 75% 추가 사격. 적이 하나면 같은 적에게 30% 추가 사격", "effect": "turret_twin", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_scan", "kind": "passive_augment", "tier": "silver", "support": "auto_turret", "name": "광역 스캔", "desc": "포탑이 가장 먼 적도 우선 견제", "effect": "turret_far", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_cool", "kind": "passive_augment", "tier": "silver", "support": "auto_turret", "name": "제압 사격", "desc": "사격에 맞은 적을 잠시 둔화시킨다", "effect": "turret_suppress", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_gatling", "kind": "passive_augment", "tier": "gold", "support": "auto_turret", "mutex": "at_gold", "name": "개틀링", "desc": "포탑 연사가 폭주한다", "effect": "turret_gatling", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_shred", "kind": "passive_augment", "tier": "gold", "support": "auto_turret", "mutex": "at_gold", "name": "장갑 파쇄", "desc": "명중 지점에 35% 피해를 주는 소형 폭발", "effect": "turret_shred", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_heavy", "kind": "passive_augment", "tier": "gold", "support": "auto_turret", "mutex": "at_gold", "name": "철갑탄", "desc": "네 발마다 작은 폭발탄을 쏜다", "effect": "turret_slug", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_bastion", "kind": "passive_augment", "tier": "prism", "support": "auto_turret", "mutex": "at_prism", "name": "요새 포탑", "desc": "포탑 수명 +25%, 화력 +15%", "effect": "turret_bastion", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_battery", "kind": "passive_augment", "tier": "prism", "support": "auto_turret", "mutex": "at_prism", "name": "연계 포대", "desc": "사격이 근처 다른 적에게 스파크로 튄다", "effect": "turret_link", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_siege", "kind": "passive_augment", "tier": "prism", "support": "auto_turret", "mutex": "at_prism", "name": "공성 포탑", "desc": "6발마다 표적 위로 광역 포탄 낙하", "effect": "turret_siege", "dmg_type": DamageTypes.Type.EXPLOSION},

	{"id": "ol_split", "kind": "passive_augment", "tier": "silver", "support": "orbit_laser", "name": "분광 빔", "desc": "궤도 레이저가 갈라져 추가 타격", "effect": "orbit_split", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_linger", "kind": "passive_augment", "tier": "silver", "support": "orbit_laser", "name": "잔광", "desc": "빔 경로에 짧은 잔열 피해", "effect": "orbit_linger", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_cool", "kind": "passive_augment", "tier": "silver", "support": "orbit_laser", "name": "역궤도", "desc": "반대 방향으로도 짧은 빔이 나간다", "effect": "orbit_back", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_sweep", "kind": "passive_augment", "tier": "gold", "support": "orbit_laser", "mutex": "ol_gold", "name": "소탕 스윕", "desc": "빔이 호를 그리며 쓸어버린다", "effect": "orbit_sweep", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_lance", "kind": "passive_augment", "tier": "gold", "support": "orbit_laser", "mutex": "ol_gold", "name": "궤도 랜스", "desc": "빔 길이 3칸 증가, 직격 피해 +20%", "effect": "orbit_lance", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_burn", "kind": "passive_augment", "tier": "gold", "support": "orbit_laser", "mutex": "ol_gold", "name": "작열 궤도", "desc": "빔 경로를 따라 불길이 차례로 폭발", "effect": "orbit_burn", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ol_sun", "kind": "passive_augment", "tier": "prism", "support": "orbit_laser", "mutex": "ol_prism", "name": "태양창", "desc": "빔 경로에 연쇄 화염 폭발을 일으키고 끝에서 폭발", "effect": "orbit_sun", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_halo", "kind": "passive_augment", "tier": "prism", "support": "orbit_laser", "mutex": "ol_prism", "name": "헤일로", "desc": "발사 지점과 전방에서 수직으로 두 줄의 빔이 갈라진다", "effect": "orbit_halo", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_pulse", "kind": "passive_augment", "tier": "prism", "support": "orbit_laser", "mutex": "ol_prism", "name": "펄스 궤도", "desc": "빔을 따라 충격파가 퍼지고 끝에서 한 번 더 폭발", "effect": "orbit_pulse", "dmg_type": DamageTypes.Type.PIERCE},

	{"id": "cd_twin", "kind": "passive_augment", "tier": "silver", "support": "combat_drone", "name": "이중 사격", "desc": "드론이 두 번째 적에게도 사격", "effect": "drone_twin", "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_zap", "kind": "passive_augment", "tier": "silver", "support": "combat_drone", "name": "전격 탄두", "desc": "명중 시 전격 스플래시", "effect": "drone_zap", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "cd_cool", "kind": "passive_augment", "tier": "silver", "support": "combat_drone", "name": "표식 사격", "desc": "3발마다 표적에 섬광이 내려꽂혀 주변에 130% 피해", "effect": "drone_mark", "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_missile", "kind": "passive_augment", "tier": "gold", "support": "combat_drone", "mutex": "cd_gold", "name": "마이크로 미사일", "desc": "4발마다 표적에 소형 미사일을 발사해 150% 광역 피해", "effect": "drone_missile", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "cd_guard", "kind": "passive_augment", "tier": "gold", "support": "combat_drone", "mutex": "cd_gold", "name": "호위 드론", "desc": "드론이 더 가까이 돌며 연사", "effect": "drone_guard", "bonus_cd": 0.2, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_amp", "kind": "passive_augment", "tier": "gold", "support": "combat_drone", "mutex": "cd_gold", "name": "관통 드론", "desc": "뒤쪽 적을 관통한 탄환이 한 번 더 폭발", "effect": "drone_pierce", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "cd_overclock", "kind": "passive_augment", "tier": "prism", "support": "combat_drone", "mutex": "cd_prism", "name": "오버클럭", "desc": "드론 사격이 폭주하며 궤적 이펙트 강화", "effect": "drone_overclock", "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_swarm", "kind": "passive_augment", "tier": "prism", "support": "combat_drone", "mutex": "cd_prism", "name": "잔향 사격", "desc": "같은 적을 추가로 쏘고 근처 적에게도 잔상이 튄다", "effect": "drone_echo", "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_raider", "kind": "passive_augment", "tier": "prism", "support": "combat_drone", "mutex": "cd_prism", "name": "강하 습격", "desc": "5발마다 강하 폭격으로 200% 광역 피해", "effect": "drone_dive", "dmg_type": DamageTypes.Type.EXPLOSION},

	{"id": "tc_fork", "kind": "passive_augment", "tier": "silver", "support": "tesla_coil", "name": "분기 전격", "desc": "테슬라가 두 번째 적에게 갈라진다", "effect": "tesla_fork", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_linger", "kind": "passive_augment", "tier": "silver", "support": "tesla_coil", "name": "잔류 전장", "desc": "방전 위치에 짧은 전격 장판", "effect": "tesla_field", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_cool", "kind": "passive_augment", "tier": "silver", "support": "tesla_coil", "name": "감전 둔화", "desc": "방전에 맞은 적을 잠시 둔화시킨다", "effect": "tesla_slow", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_storm", "kind": "passive_augment", "tier": "gold", "support": "tesla_coil", "mutex": "tc_gold", "name": "뇌우 펄스", "desc": "코일이 더 자주 방전하고 주변으로 번개를 뿌린다", "effect": "tesla_storm", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_over", "kind": "passive_augment", "tier": "gold", "support": "tesla_coil", "mutex": "tc_gold", "name": "섬광 과전압", "desc": "방전마다 하얀 섬광이 터지며 적을 둔화시킨다", "effect": "tesla_flash", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_pull", "kind": "passive_augment", "tier": "gold", "support": "tesla_coil", "mutex": "tc_gold", "name": "인력 코일", "desc": "코일이 주변 적을 중심으로 끌어당긴다", "effect": "tesla_pull", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_god", "kind": "passive_augment", "tier": "prism", "support": "tesla_coil", "mutex": "tc_prism", "name": "뇌신 회로", "desc": "코일에서 초대형 전격이 퍼진다", "effect": "tesla_god", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_arc", "kind": "passive_augment", "tier": "prism", "support": "tesla_coil", "mutex": "tc_prism", "name": "이중 아크", "desc": "코일 옆에 작은 방전이 하나 더 생긴다", "effect": "tesla_twin", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_reactor", "kind": "passive_augment", "tier": "prism", "support": "tesla_coil", "mutex": "tc_prism", "name": "반응로", "desc": "방전마다 수명 +0.4초 (최대 4초)", "effect": "tesla_feed", "dmg_type": DamageTypes.Type.ELECTRIC},

	{"id": "es_chain", "kind": "passive_augment", "tier": "silver", "support": "emp_shockwave", "name": "연쇄 EMP", "desc": "EMP가 근처 적에게 한 번 더 튀김", "effect": "emp_chain", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_stun", "kind": "passive_augment", "tier": "silver", "support": "emp_shockwave", "name": "마비 파동", "desc": "EMP 적중 적에게 강한 넉백", "effect": "emp_stun", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_cool", "kind": "passive_augment", "tier": "silver", "support": "emp_shockwave", "name": "속박 파동", "desc": "파동에 맞은 적을 잠시 둔화시킨다", "effect": "emp_bind", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_after", "kind": "passive_augment", "tier": "gold", "support": "emp_shockwave", "mutex": "es_gold", "name": "잔류 방전", "desc": "EMP 후 짧은 2차 파동", "effect": "emp_after", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_nova", "kind": "passive_augment", "tier": "gold", "support": "emp_shockwave", "mutex": "es_gold", "name": "EMP 노바", "desc": "EMP 반경 +35%. 잠시 후 더 넓은 2차 파동", "effect": "emp_nova", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_amp", "kind": "passive_augment", "tier": "gold", "support": "emp_shockwave", "mutex": "es_gold", "name": "과부하 전이", "desc": "전이가 한 대상 더 이어진다", "effect": "emp_amp", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_blackout", "kind": "passive_augment", "tier": "prism", "support": "emp_shockwave", "mutex": "es_prism", "name": "블랙아웃", "desc": "EMP 반경 +35%. EMP 노바와 함께 쓰면 총 +70%", "effect": "emp_blackout", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_pulse", "kind": "passive_augment", "tier": "prism", "support": "emp_shockwave", "mutex": "es_prism", "name": "이중 파동", "desc": "잠시 뒤 작은 파동이 한 번 더 인다", "effect": "emp_pulse", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_core", "kind": "passive_augment", "tier": "prism", "support": "emp_shockwave", "mutex": "es_prism", "name": "코어 붕괴", "desc": "체력이 낮은 적에게 파동이 한 번 더 박힌다", "effect": "emp_core", "dmg_type": DamageTypes.Type.ELECTRIC},

	{"id": "ms_airburst", "kind": "passive_augment", "tier": "silver", "support": "mortar_support", "name": "공중폭발", "desc": "탄착 전 공중에서 한 번 더 터진다", "effect": "mortar_air", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_salvo", "kind": "passive_augment", "tier": "silver", "support": "mortar_support", "name": "확산 포격", "desc": "더 넓은 원으로 포탄을 2발 더 발사", "effect": "mortar_salvo", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_cool", "kind": "passive_augment", "tier": "silver", "support": "mortar_support", "name": "연막 포탄", "desc": "탄착지가 적을 잠시 둔화시킨다", "effect": "mortar_smoke", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_quake", "kind": "passive_augment", "tier": "gold", "support": "mortar_support", "mutex": "ms_gold", "name": "지진 탄착", "desc": "탄착 시 넓은 충격파", "effect": "mortar_quake", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_cluster", "kind": "passive_augment", "tier": "gold", "support": "mortar_support", "mutex": "ms_gold", "name": "집속 포탄", "desc": "탄착 후 소형 자탄 폭발", "effect": "mortar_cluster", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_heavy", "kind": "passive_augment", "tier": "gold", "support": "mortar_support", "mutex": "ms_gold", "name": "철갑 포탄", "desc": "탄착이 적을 강하게 밀어낸다", "effect": "mortar_heavy", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_siege", "kind": "passive_augment", "tier": "prism", "support": "mortar_support", "mutex": "ms_prism", "name": "공성 포격", "desc": "포탄 반경 +25%, 피해 +15%", "effect": "mortar_siege", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_barrage", "kind": "passive_augment", "tier": "prism", "support": "mortar_support", "mutex": "ms_prism", "name": "연장 포격", "desc": "외곽 포격 후 가까운 적을 향해 2발 추가 포격", "effect": "mortar_line", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_apex", "kind": "passive_augment", "tier": "prism", "support": "mortar_support", "mutex": "ms_prism", "name": "정점 포탄", "desc": "가장 가까운 적 위로 정밀 포탄 1발 추가", "effect": "mortar_apex", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 관통 권총 ==========
	{"id": "pp_ricochet", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "name": "도비탄", "desc": "명중 시 다른 적으로 튕김 (피해 감소)", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_precise_load", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "name": "정밀장전", "desc": "장전 후 첫 공격 치명타", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_focus_fire", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "name": "집중 사격", "desc": "동일 적 연속 명중 시 피해 증가", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_tactical_reload", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "name": "전술 재장전", "desc": "구르기 쿨 감소, 구르기 시 장전", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_dual", "kind": "augment", "tier": "gold", "weapon": "pierce_pistol", "mutex": "gold_form", "name": "쌍권총", "desc": "명중 지점에 35% 추가 폭발. 작열 탄환과 별도로 발동", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_magnum", "kind": "augment", "tier": "gold", "weapon": "pierce_pistol", "mutex": "gold_form", "name": "대구경탄환 권총", "desc": "장탄 -6, 한 발 피해 대폭 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_revolver", "kind": "augment", "tier": "gold", "weapon": "pierce_pistol", "mutex": "gold_form", "name": "속사 리볼버", "desc": "탄창 빌 때까지 연사, 공격속도 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_golden", "kind": "augment", "tier": "gold", "weapon": "pierce_pistol", "mutex": "gold_form", "name": "황금총", "desc": "집은 적을 사거리 없이 끝까지 추적", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_dodge_shot", "kind": "augment", "tier": "prism", "weapon": "pierce_pistol", "name": "회피 사격", "desc": "구르기 시 전방 사격", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_style", "kind": "augment", "tier": "prism", "weapon": "pierce_pistol", "name": "본질보다는 스타일", "desc": "구르기 후 다음 공격 확정 치명타", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_last_round", "kind": "augment", "tier": "prism", "weapon": "pierce_pistol", "name": "비장의 한발", "desc": "마지막 탄이 치명타 폭발", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_incendiary", "kind": "augment", "tier": "prism", "weapon": "pierce_pistol", "name": "작열 탄환", "desc": "명중 지점 주변에 35% 화염 피해", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 샷건 ==========
	{"id": "sg_explosive", "kind": "augment", "tier": "silver", "weapon": "shotgun", "name": "폭발 산탄", "desc": "명중 시 소폭발", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_auto_reload", "kind": "augment", "tier": "silver", "weapon": "shotgun", "name": "습관성 장전", "desc": "미공격 중 자동 장전", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_frag", "kind": "augment", "tier": "silver", "weapon": "shotgun", "name": "파편탄", "desc": "피격 적에게 취약 표식", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_heavy", "kind": "augment", "tier": "silver", "weapon": "shotgun", "name": "중탄두", "desc": "탄 크기/피해 상승, 탄수/속도 감소", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_double", "kind": "augment", "tier": "gold", "weapon": "shotgun", "mutex": "gold_form", "name": "더블배럴", "desc": "탄창 2발, 좁게 모인 산탄 2개를 각각 3.6배 피해로 발사", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_slug", "kind": "augment", "tier": "gold", "weapon": "shotgun", "mutex": "gold_form", "name": "슬러그 샷건", "desc": "단일 관통탄, 피해 3배, 사거리 +35%", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_auto", "kind": "augment", "tier": "gold", "weapon": "shotgun", "mutex": "gold_form", "name": "자동 샷건", "desc": "연사 + 장탄 +10", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_riot", "kind": "augment", "tier": "gold", "weapon": "shotgun", "mutex": "gold_form", "name": "진압용 샷건", "desc": "산탄 +4, 확산 증가, 피해 +5%, 근접 직격 피해 추가 +25%, 사거리 -30%", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_recoil", "kind": "augment", "tier": "prism", "weapon": "shotgun", "name": "과도한 반동", "desc": "피해 대폭 상승, 발사 시 뒤로 밀림", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_split", "kind": "augment", "tier": "prism", "weapon": "shotgun", "name": "분리탄", "desc": "명중 시 2개로 갈라짐", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_dragon", "kind": "augment", "tier": "prism", "weapon": "shotgun", "name": "소이탄 샷건", "desc": "마지막 탄이 강력한 화염탄", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "sg_lifesteal", "kind": "augment", "tier": "prism", "weapon": "shotgun", "name": "피의 갈증", "desc": "입힌 피해의 1% 회복", "dmg_type": DamageTypes.Type.PIERCE},

	# ========== 자동화기 ==========
	{"id": "ar_roulette", "kind": "augment", "tier": "silver", "weapon": "assault_rifle", "name": "러시안 룰렛", "desc": "장전마다 탄창 수 무작위", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_light", "kind": "augment", "tier": "silver", "weapon": "assault_rifle", "name": "경량화", "desc": "잔탄이 적을수록 이동속도 증가", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_opening", "kind": "augment", "tier": "silver", "weapon": "assault_rifle", "name": "기선제압", "desc": "꺼낸 직후 2초 공/이속 증가", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_adrenaline", "kind": "augment", "tier": "silver", "weapon": "assault_rifle", "name": "아드레날린 러쉬", "desc": "구르기 후 공/이속 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_ak", "kind": "augment", "tier": "gold", "weapon": "assault_rifle", "mutex": "gold_form", "name": "AK 모잠비크 드릴", "desc": "3점사, 동일 적 3히트 시 폭발", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_mp5", "kind": "augment", "tier": "gold", "weapon": "assault_rifle", "mutex": "gold_form", "name": "MP5 정밀 제압형", "desc": "피해 +15%. 처치당 피해 +2% (최대 50중첩), 빗나가면 초기화", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_p90", "kind": "augment", "tier": "gold", "weapon": "assault_rifle", "mutex": "gold_form", "name": "P90 과열탄창", "desc": "연사 지속 시 과열, 최대시 화상", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_mac10", "kind": "augment", "tier": "gold", "weapon": "assault_rifle", "mutex": "gold_form", "name": "MAC10 납탄 분무기", "desc": "연사 강화, 재장전 시간 -15%, 구르기 시 재장전", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_lucky7", "kind": "augment", "tier": "prism", "weapon": "assault_rifle", "name": "럭키7", "desc": "7번째 탄창마다 공격력 7배 탄", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_bullettime", "kind": "augment", "tier": "prism", "weapon": "assault_rifle", "name": "불릿타임", "desc": "구르기 시 확률로 적 정지 + 무탄 치명타", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_momentum", "kind": "augment", "tier": "prism", "weapon": "assault_rifle", "name": "폭주 기관차", "desc": "이동 지속 시 관성 스택(공/장전)", "dmg_type": DamageTypes.Type.PIERCE},

	# ========== 화염방사기 ==========
	{"id": "ft_vacuum", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "name": "진공 흡기노즐", "desc": "화염에 적을 끌어당김", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_blast", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "name": "압축공기분사", "desc": "화염에 적 넉백", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_reserve", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "name": "전술연료탱크", "desc": "미사용 시 연료 서서히 충전", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_efficient", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "name": "고효율 분사노즐", "desc": "35% 확률로 연료를 쓰지 않는다. 슈퍼차저에도 적용", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_jet", "kind": "augment", "tier": "gold", "weapon": "flamethrower", "mutex": "gold_form", "name": "과압 사출", "desc": "좁고 긴 화염줄기, 피해 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_heart", "kind": "augment", "tier": "gold", "weapon": "flamethrower", "mutex": "gold_form", "name": "지옥의 심장", "desc": "발밑 원형 화염 추가", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_super", "kind": "augment", "tier": "gold", "weapon": "flamethrower", "mutex": "gold_form", "name": "슈퍼차저", "desc": "연료 2 소모, 피해 +70%", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_chain", "kind": "augment", "tier": "gold", "weapon": "flamethrower", "mutex": "gold_form", "name": "연쇄 연소", "desc": "화염 처치 시 폭발", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_melt", "kind": "augment", "tier": "prism", "weapon": "flamethrower", "name": "고열 용해 장치", "desc": "연속 피격 적 피해 대폭 증가", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_protocol", "kind": "augment", "tier": "prism", "weapon": "flamethrower", "name": "멸화 프로토콜", "desc": "장착 8초 후 피해 2배", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_overload", "kind": "augment", "tier": "prism", "weapon": "flamethrower", "name": "임계 과부화", "desc": "연료 소진 시 대폭발", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_armageddon", "kind": "augment", "tier": "prism", "weapon": "flamethrower", "name": "아마겟돈", "desc": "화염 범위에 불장판 생성", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 레이저 소총(taser) ==========
	{"id": "lz_cool", "kind": "augment", "tier": "silver", "weapon": "taser", "name": "급속냉각 파츠", "desc": "충전 시간 -30%. 리피터는 3발마다 충전탄", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_gravity", "kind": "augment", "tier": "silver", "weapon": "taser", "name": "중력 광선", "desc": "충전 공격 시 적을 사선으로 끌기", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_mark", "kind": "augment", "tier": "silver", "weapon": "taser", "name": "공명 표식", "desc": "재명중 시 전격 폭발. 한 발에 적마다 한 번씩 피해", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_homing", "kind": "augment", "tier": "silver", "weapon": "taser", "name": "유도 분사", "desc": "공격 시 유도 레이저 추가", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_repeater", "kind": "augment", "tier": "gold", "weapon": "taser", "mutex": "gold_form", "name": "레이저 리피터", "desc": "즉시 연사, 4발마다 충전탄. 급속냉각 파츠나 섬광 장착 시 3발마다 발동", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_focus", "kind": "augment", "tier": "gold", "weapon": "taser", "mutex": "gold_form", "name": "집광 렌즈", "desc": "빔 폭 감소, 피해 증가", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_high", "kind": "augment", "tier": "gold", "weapon": "taser", "mutex": "gold_form", "name": "고출력 레이저", "desc": "충전 증가, 충전 피해 대폭 상승", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_push", "kind": "augment", "tier": "gold", "weapon": "taser", "mutex": "gold_form", "name": "반발 레이저", "desc": "충전 공격이 적을 강하게 밀어냄", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_afterimage", "kind": "augment", "tier": "prism", "weapon": "taser", "name": "이온 잔류", "desc": "발사 경로에 잔상 추가 피해", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_plasma", "kind": "augment", "tier": "prism", "weapon": "taser", "name": "플라즈마 폭발", "desc": "충전 공격 끝에서 대폭발", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_trail", "kind": "augment", "tier": "prism", "weapon": "taser", "name": "작열 궤적", "desc": "충전 레이저 경로에 장판", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_split", "kind": "augment", "tier": "prism", "weapon": "taser", "name": "분광 렌즈", "desc": "명중 시 주변에 35% 피해의 레이저. 한 발에 적마다 한 번씩 피해", "dmg_type": DamageTypes.Type.ELECTRIC},

	# ========== 유탄발사기 ==========
	{"id": "gl_impact", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "name": "충격 신관", "desc": "즉시 폭발, 투사체 속도 대폭 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_delay", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "name": "지연 신관", "desc": "커서 지점에 늦게 착탄하고 피해가 오른다", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_belt", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "name": "예비 탄띠", "desc": "자동 탄약 충전", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_fast", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "name": "고속급탄 시스템", "desc": "발사/재장전 속도 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_napalm", "kind": "augment", "tier": "gold", "weapon": "grenade_launcher", "mutex": "gold_form", "name": "네이팜 유탄", "desc": "폭발 범위에 화염 지속 피해", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_gravity", "kind": "augment", "tier": "gold", "weapon": "grenade_launcher", "mutex": "gold_form", "name": "중력장 유탄", "desc": "폭발 전 적을 중심으로 끌기", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_thermobaric", "kind": "augment", "tier": "gold", "weapon": "grenade_launcher", "mutex": "gold_form", "name": "열압력 유탄", "desc": "폭발 넉백 강화, 피해 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_cluster_small", "kind": "augment", "tier": "gold", "weapon": "grenade_launcher", "mutex": "gold_form", "name": "고밀도 소형탄", "desc": "장탄 +20, 폭발범위 축소", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_ap", "kind": "augment", "tier": "prism", "weapon": "grenade_launcher", "name": "철갑 직사탄", "desc": "직선 즉시폭발, 범위 감소, 피해 증가", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_spread", "kind": "augment", "tier": "prism", "weapon": "grenade_launcher", "name": "확산 집속탄", "desc": "발사 시 추가 자탄", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_barrage", "kind": "augment", "tier": "prism", "weapon": "grenade_launcher", "name": "융단 폭격 프로토콜", "desc": "탄약 소진까지 무차별 연사", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_chain", "kind": "augment", "tier": "prism", "weapon": "grenade_launcher", "name": "연쇄 기폭", "desc": "유탄으로 적을 처치하면 그 자리에서 80% 피해로 한 번 더 폭발", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 저격총 (임의) ==========
	{"id": "sn_steady", "kind": "augment", "tier": "silver", "weapon": "sniper", "name": "안정 개머리판", "desc": "충전 시간 감소", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_spotter", "kind": "augment", "tier": "silver", "weapon": "sniper", "name": "스팟터", "desc": "조준 중 가까운 적 표식/감속", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_ap", "kind": "augment", "tier": "silver", "weapon": "sniper", "name": "철갑탄", "desc": "관통 +2", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_quick", "kind": "augment", "tier": "silver", "weapon": "sniper", "name": "신속 볼트", "desc": "재장전 속도 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_antimater", "kind": "augment", "tier": "gold", "weapon": "sniper", "mutex": "gold_form", "name": "대물 저격", "desc": "단발 피해가 크게 오르고, 조준과 장전이 조금 길어진다", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_semi", "kind": "augment", "tier": "gold", "weapon": "sniper", "mutex": "gold_form", "name": "반자동 저격", "desc": "장탄 4, 조준이 짧다", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_rail", "kind": "augment", "tier": "gold", "weapon": "sniper", "mutex": "gold_form", "name": "레일 저격", "desc": "피해가 오르고, 명중 궤도의 적을 같이 벤다", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_ghost", "kind": "augment", "tier": "gold", "weapon": "sniper", "mutex": "gold_form", "name": "유령탄", "desc": "약한 적을 강하게 추적하고, 명중 후 잔상이 한 번 더 때린다", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_execute", "kind": "augment", "tier": "prism", "weapon": "sniper", "name": "처형 조준", "desc": "체력 40% 이하 적에게 피해 4배", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_shockwave", "kind": "augment", "tier": "prism", "weapon": "sniper", "name": "충격파 탄두", "desc": "명중할 때마다 주변에 40% 피해를 주는 충격파", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_overwatch", "kind": "augment", "tier": "prism", "weapon": "sniper", "name": "오버워치", "desc": "장전 중이거나 사격을 멈추면 자동 저격", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_pierce_all", "kind": "augment", "tier": "prism", "weapon": "sniper", "name": "관통 궤도", "desc": "관통 무한. 멀수록 피해 증가, 가까울수록 치명타율 증가", "dmg_type": DamageTypes.Type.PIERCE},

	# ========== 기관총 (임의) ==========
	{"id": "mg_belt", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "name": "연장 탄띠", "desc": "장탄 +20", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_cool", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "name": "냉각 재킷", "desc": "재장전 속도 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_brace", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "name": "견착 자세", "desc": "정지 시 명중/피해 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_tracer", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "name": "예광탄", "desc": "연속 명중 시 치명타 확률 증가", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_gatling", "kind": "augment", "tier": "gold", "weapon": "machine_gun", "mutex": "gold_form", "name": "개틀링 전환", "desc": "연사 가속, 이동속도 감소", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_suppress", "kind": "augment", "tier": "gold", "weapon": "machine_gun", "mutex": "gold_form", "name": "제압 사격", "desc": "피격 적 감속", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_ap", "kind": "augment", "tier": "gold", "weapon": "machine_gun", "mutex": "gold_form", "name": "철갑 기관총", "desc": "관통 +2, 연사 소폭 감소", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_incendiary", "kind": "augment", "tier": "gold", "weapon": "machine_gun", "mutex": "gold_form", "name": "소이 기관총", "desc": "명중 시 화상 도트", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "mg_storm", "kind": "augment", "tier": "prism", "weapon": "machine_gun", "name": "탄막 폭풍", "desc": "주 탄환 양옆으로 각각 35% 피해의 탄환을 추가 발사", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_overheat", "kind": "augment", "tier": "prism", "weapon": "machine_gun", "name": "과열 방출", "desc": "12발마다 전방에 450% 화염 피해. 마지막 탄은 대신 사방에 900% 폭발 피해", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "mg_anchor", "kind": "augment", "tier": "prism", "weapon": "machine_gun", "name": "고정포대", "desc": "구르기 후 3초간 연사 속도 +65%, 이동 속도 +25%", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_lead", "kind": "augment", "tier": "prism", "weapon": "machine_gun", "name": "납비 세례", "desc": "처치 시 탄약 +3", "dmg_type": DamageTypes.Type.PIERCE},

	# ========== EMP발사기 (임의) ==========
	{"id": "em_fast", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "name": "고속 커패시터", "desc": "발사속도 상승", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_wide", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "name": "광역 코일", "desc": "폭발 범위 증가", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_stun", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "name": "마비 펄스", "desc": "폭발 범위 내 적을 0.7초 경직. 블랙아웃과 함께 쓰면 1.85초", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_cell", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "name": "여분 전지", "desc": "장탄 +3", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_chain", "kind": "augment", "tier": "gold", "weapon": "emp_launcher", "mutex": "gold_form", "name": "연쇄 EMP", "desc": "폭발이 근처 적으로 한번 더 전이", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_orb_slow", "kind": "augment", "tier": "gold", "weapon": "emp_launcher", "mutex": "gold_form", "name": "지연 구체", "desc": "첫 충돌 지점에서 0.45초 후 폭발. 피해 +35%, 반경 +45%", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_mine", "kind": "augment", "tier": "gold", "weapon": "emp_launcher", "mutex": "gold_form", "name": "EMP 지뢰", "desc": "궤도에 잔류 지뢰 생성", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_focus", "kind": "augment", "tier": "gold", "weapon": "emp_launcher", "mutex": "gold_form", "name": "집속 EMP", "desc": "범위 감소, 피해 증가", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_blackout", "kind": "augment", "tier": "prism", "weapon": "emp_launcher", "name": "블랙아웃", "desc": "폭발 반경의 135% 범위에 1.15초 경직. 마비 펄스와 함께 쓰면 1.85초", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_feedback", "kind": "augment", "tier": "prism", "weapon": "emp_launcher", "name": "피드백 루프", "desc": "처치 시 EMP 재장전 단축", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_storm", "kind": "augment", "tier": "prism", "weapon": "emp_launcher", "name": "이온 폭풍", "desc": "폭발 후 추가 전격 장판", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_overcharge", "kind": "augment", "tier": "prism", "weapon": "emp_launcher", "name": "과충전", "desc": "마지막 탄 EMP 피해 3배", "dmg_type": DamageTypes.Type.ELECTRIC},
]

const SLOT_LIMIT := 6
const PASSIVE_SLOT_LIMIT := 4
const META_SLOTS_PER_BAND := 4
const META_STAT_SLOTS := 3
const REROLL_COST := 10
const BANDS := ["silver", "gold", "prism"]


const WEAPON_STAT_IDS := ["stat_damage", "stat_aspeed", "stat_ammo", "stat_reload", "stat_range", "stat_crit_dmg"]
const SUPPORT_STAT_KEYS := ["dmg", "cd", "area"]
# 발동에 필요한 공격 횟수만 강화로 줄이고 최소 간격은 유지한다.
const SHOT_INTERVAL_SUPPORTS := ["explosive_rounds", "emp_shockwave"]
const SHOT_MIN_SECONDS := {"explosive_rounds": 0.65, "emp_shockwave": 0.60}
# 상시 따라다니는 장비. 설치 쿨이 없어서 쿨타임 능력치를 새로 주지 않는다.
const NO_COOLDOWN_SUPPORTS := ["combat_drone"]


const BLESSINGS := {
	"sun_flare": {"name":"태양의 불꽃", "desc":"모든 주무기 피해 +12%", "icon":"stat_damage"},
	"sun_quick": {"name":"바람의 문장", "desc":"이동 속도 +8%", "icon":"stat_aspeed"},
	"sun_heart": {"name":"황금 심장", "desc":"최대 체력 +15, 체력 15 회복", "icon":"heal_pack"},
	"sun_reload": {"name":"모래시계", "desc":"재장전 시간 10% 단축", "icon":"stat_reload"},
	"sun_scope": {"name":"새벽의 눈", "desc":"주무기 사거리와 범위 +12%", "icon":"stat_range"},
}


static var _choice_by_id := {}


static func get_by_id(id: String) -> Dictionary:
	if BLESSINGS.has(id):
		var d: Dictionary = BLESSINGS[id].duplicate()
		d.merge({"id":id, "kind":"blessing","tier":"prism","dmg_type":DamageTypes.Type.NONE})
		return d
	if id == "heal_pack":
		return {
			"id": "heal_pack",
			"kind": "heal",
			"tier": "basic",
			"name": "체력 회복",
			"desc": "최대 체력의 30%를 즉시 회복합니다",
			"dmg_type": DamageTypes.Type.NONE,
		}
	if id.begins_with("weapon:"):
		var wid := id.substr(7)
		var w: Dictionary = WeaponCatalog.get_by_id(wid)
		if w.is_empty():
			return {}
		return {
			"id": id,
			"kind": "weapon",
			"tier": "weapon",
			"name": str(w.get("name", wid)),
			"desc": str(w.get("note", "")),
			"dmg_type": int(w.get("dmg_type", DamageTypes.Type.NONE)),
			"weapon_id": wid,
		}
	if id.begins_with("wstat:"):
		# wstat:<weapon_id>:<stat_id>
		var wparts := id.split(":")
		if wparts.size() >= 3:
			var wid := str(wparts[1])
			var sid := str(wparts[2])
			var base := get_by_id(sid)
			if base.is_empty():
				return {}
			var wname := str(WeaponCatalog.get_by_id(wid).get("name", wid))
			var out := base.duplicate()
			out["id"] = id
			out["kind"] = "stat"
			out["stat_id"] = sid
			out["weapon_target"] = wid
			out["name"] = "%s - %s" % [wname, str(base.get("name", sid))]
			out["desc"] = "%s 전용: %s" % [wname, str(base.get("desc", ""))]
			return out
	if id.begins_with("pstat:"):
		var parts := id.split(":")
		if parts.size() >= 3:
			var sid := str(parts[1])
			var key := str(parts[2])
			var sdef := get_by_id(sid)
			var sname := str(sdef.get("name", sid))
			var key_name := "피해"
			var key_desc := "피해 증가"
			match key:
				"cd":
					if support_uses_shot_interval(sid):
						key_name = "발동 간격"
						key_desc = "최소 %.2f초 간격. 1발 미만 단축분은 피해로 전환" % SHOT_MIN_SECONDS[sid]
					elif not support_has_cooldown(sid):
						key_name = "연사"
						key_desc = "사격 간격 감소"
					else:
						key_name = "쿨타임"
						key_desc = "쿨다운 감소"
				"area":
					key_name = "범위"
					key_desc = "범위 증가"
				_:
					key_name = "피해"
					key_desc = "피해 증가"
			return {
				"id": id,
				"kind": "pstat",
				"tier": "basic",
				"support": sid,
				"stat_key": key,
				"name": "%s %s" % [sname, key_name],
				"desc": "%s %s" % [sname, key_desc],
				"dmg_type": int(sdef.get("dmg_type", DamageTypes.Type.NONE)),
			}
	if _choice_by_id.is_empty():
		for c in CHOICES:
			_choice_by_id[c.id] = c
	if _choice_by_id.has(id):
		return _choice_by_id[id]
	# 구 PassiveCatalog 호환
	for p in PassiveCatalog.PASSIVES:
		if str(p["id"]) == id:
			return {
				"id": id,
				"kind": "support",
				"tier": "support",
				"name": str(p["name"]),
				"desc": str(p["desc"]),
				"dmg_type": int(p["dmg_type"]),
			}
	return {}


static func weapon_stat_pool(weapon_id: String) -> Array[String]:
	var out: Array[String] = []
	for sid in WEAPON_STAT_IDS:
		# 저격은 장탄 고정(반자동 제외)이라 ammo만 제외. 연사력은 충전/조준 속도에 반영.
		if weapon_id == "sniper" and sid == "stat_ammo":
			continue
		out.append(sid)
	return out


## 관통 궤도. x=피해 배율, y=추가 치명타 확률.
## 80 이하 근접은 치명타, 480 이상 원거리는 피해. 사이는 선형.
static func sniper_pierce_curve(dist: float) -> Vector2:
	var t := clampf((dist - 80.0) / 400.0, 0.0, 1.0)
	return Vector2(lerpf(1.0, 1.85, t), lerpf(0.45, 0.0, t))


static func support_uses_shot_interval(support_id: String) -> bool:
	return support_id in SHOT_INTERVAL_SUPPORTS


static func support_has_cooldown(support_id: String) -> bool:
	return not (support_id in NO_COOLDOWN_SUPPORTS)


## locked에 이미 들어 있는 쿨 키는 다음 밴드 잠금이 깨지지 않게 유지한다.
static func support_stat_keys(support_id: String, locked: Array = []) -> Array[String]:
	var out: Array[String] = []
	for key in SUPPORT_STAT_KEYS:
		if key == "cd" and not support_has_cooldown(support_id) and not locked.has(key):
			continue
		out.append(key)
	return out


## 발수형 지원의 cd 보너스. 실버 1픽 = 1발.
static func shot_interval_cut(cd_bonus: float) -> int:
	var step := stat_bonus_pct("silver")
	if step <= 0.0:
		return 0
	return maxi(0, int(floor(cd_bonus / step + 0.001)))


static func pstat_id(support_id: String, key: String) -> String:
	return "pstat:%s:%s" % [support_id, key]


static func wstat_id(weapon_id: String, stat_id: String) -> String:
	return "wstat:%s:%s" % [weapon_id, stat_id]


static func band_fills(completed: int, trait_taken: bool, stat_count: int) -> Array[int]:
	var out: Array[int] = [0, 0, 0]
	for i in range(BANDS.size()):
		if i < completed:
			out[i] = META_SLOTS_PER_BAND
		elif i == completed:
			out[i] = (1 if trait_taken else 0) + clampi(stat_count, 0, META_STAT_SLOTS)
		else:
			out[i] = 0
	return out


static func display_color(def: Dictionary) -> Color:
	var tier := str(def.get("tier", ""))
	match tier:
		"silver":
			return Color(0.78, 0.82, 0.9)
		"gold":
			return Color(1.0, 0.84, 0.28)
		"prism":
			return Color(0.55, 0.75, 1.0)
		"weapon":
			return DamageTypes.TYPE_COLORS.get(int(def.get("dmg_type", 0)), Color.WHITE)
		"support":
			return DamageTypes.TYPE_COLORS.get(int(def.get("dmg_type", 0)), Color.WHITE)
		_:
			return Color(0.9, 0.9, 0.95)


static var _icon_tex_cache: Dictionary = {}


static func _weapon_portrait(wid: String) -> String:
	if wid == "":
		return ""
	var held := "res://assets/icons/held/%s.png" % wid
	if ResourceLoader.exists(held):
		return held
	var png := "res://assets/icons/%s.png" % wid
	if ResourceLoader.exists(png):
		return png
	var svg := "res://assets/icons/%s.svg" % wid
	if ResourceLoader.exists(svg):
		return svg
	return ""


static func _card_weapon_id(id: String) -> String:
	if id.begins_with("weapon:"):
		return id.substr(7)
	if id.begins_with("wstat:"):
		var wparts := id.split(":")
		if wparts.size() >= 2:
			return str(wparts[1])
		return ""
	var def := get_by_id(id)
	var kind := str(def.get("kind", ""))
	if kind == "augment" or kind == "weapon":
		return str(def.get("weapon", def.get("weapon_id", "")))
	if kind == "stat":
		return str(def.get("weapon_target", ""))
	return ""


static func icon_path(id: String) -> String:
	if BLESSINGS.has(id):
		return icon_path(BLESSINGS[id].icon)
	var portrait := _weapon_portrait(_card_weapon_id(id))
	if portrait != "":
		return portrait
	if id == "heal_pack":
		var heal_png := "res://assets/icons/augments/sg_lifesteal.png"
		if ResourceLoader.exists(heal_png):
			return heal_png
	var wid := ""
	if id.begins_with("weapon:"):
		wid = id.substr(7)
	if wid != "":
		var held := "res://assets/icons/held/%s.png" % wid
		if ResourceLoader.exists(held):
			return held
		var png := "res://assets/icons/%s.png" % wid
		if ResourceLoader.exists(png):
			return png
		var svg := "res://assets/icons/%s.svg" % wid
		if ResourceLoader.exists(svg):
			return svg
		return ""
	if id.begins_with("wstat:"):
		var wparts := id.split(":")
		if wparts.size() >= 3:
			return icon_path(str(wparts[2]))
	if id.begins_with("pstat:"):
		var parts := id.split(":")
		if parts.size() >= 3:
			var sid := str(parts[1])
			var key := str(parts[2])
			# 장비 실이미지 우선, 없으면 능력치 심볼
			var support_png := "res://assets/icons/augments/%s.png" % sid
			if ResourceLoader.exists(support_png):
				return support_png
			var look := "stat_damage"
			match key:
				"cd":
					look = "stat_aspeed"
				"area":
					look = "stat_range"
				_:
					look = "stat_damage"
			var remapped := "res://assets/icons/augments/%s.png" % look
			if ResourceLoader.exists(remapped):
				return remapped
	# id 전용 아이콘 우선 (특성끼리 안 겹치게)
	var exact := "res://assets/icons/augments/%s.png" % id
	if ResourceLoader.exists(exact):
		return exact
	# 지원 특성/능력치는 부모 장비 아이콘으로 폴백 (도형 베이크 대신)
	var def := get_by_id(id)
	var sid2 := str(def.get("support", ""))
	if sid2 != "":
		var parent_png := "res://assets/icons/augments/%s.png" % sid2
		if ResourceLoader.exists(parent_png):
			return parent_png
		var parent_held := "res://assets/icons/%s.png" % sid2
		if ResourceLoader.exists(parent_held):
			return parent_held
	# 무기/공용 능력치
	if str(def.get("kind", "")) == "stat":
		var stat_png := "res://assets/icons/augments/%s.png" % id
		if ResourceLoader.exists(stat_png):
			return stat_png
	return ""


## 파일 없으면 id별 유니크 도트풍 텍스처 생성.
static func icon_texture(id: String) -> Texture2D:
	if _icon_tex_cache.has(id):
		return _icon_tex_cache[id]
	var path := icon_path(id)
	if path != "" and ResourceLoader.exists(path):
		var loaded: Texture2D = load(path)
		_icon_tex_cache[id] = loaded
		return loaded
	var baked := _bake_unique_icon(id)
	_icon_tex_cache[id] = baked
	return baked


static func _bake_unique_icon(id: String) -> Texture2D:
	var def := get_by_id(id)
	var dtype := int(def.get("dmg_type", DamageTypes.Type.NONE))
	var kind := str(def.get("kind", ""))
	var h: int = abs(id.hash())
	var base: Color = DamageTypes.TYPE_COLORS.get(dtype, Color(0.75, 0.7, 0.68))
	var hue_shift := float(h % 48) / 180.0
	var accent := Color.from_hsv(fmod(base.h + hue_shift, 1.0), clampf(base.s, 0.35, 0.85), clampf(base.v, 0.55, 0.95))
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Shape only on transparent canvas (no baked square frame).
	var shape := h % 4
	var cx := 32
	var cy := 32
	var r := 16 + (h % 5)
	for y in range(8, 56):
		for x in range(8, 56):
			var dx := x - cx
			var dy := y - cy
			var hit := false
			match shape:
				0: # diamond
					hit = absi(dx) + absi(dy) <= r
				1: # circle-ish
					hit = dx * dx + dy * dy <= r * r
				2: # cross
					hit = absi(dx) <= r / 3 or absi(dy) <= r / 3
				_: # chevron
					hit = absi(dx) + dy <= r and dy > -r / 2
			if not hit:
				continue
			var speck := ((x * 17 + y * 31 + h) % 7) == 0
			img.set_pixel(x, y, accent.lightened(0.25) if speck else accent)
	# kind stripe
	var stripe_y := 52 if kind.ends_with("augment") or kind == "augment" else 10
	for x in range(10, 54):
		img.set_pixel(x, stripe_y, Color(1, 1, 1, 0.55) if kind in ["stat", "pstat"] else accent.lightened(0.4))
	var tex := ImageTexture.create_from_image(img)
	return tex


## 밴드 이름만 (실버/골드/프리즘). "메타"는 특성1 슬롯 전용.
static func band_short(band: String) -> String:
	match band:
		"gold":
			return "골드"
		"prism":
			return "프리즘"
		"silver":
			return "실버"
		_:
			return "일반"


static func tier_label(tier: String) -> String:
	match tier:
		"weapon":
			return "무기 선택"
		"basic":
			return "능력치"
		"support":
			return "지원 장비"
		"silver", "gold", "prism":
			return band_short(tier)
		_:
			return "특성"


## 퍼센트 보정만 있는 지원 특성은 메타가 아니라 능력치로 취급.
static func is_percent_passive(def: Dictionary) -> bool:
	if str(def.get("kind", "")) != "passive_augment":
		return false
	var has_bonus := def.has("bonus_dmg") or def.has("bonus_cd") or def.has("bonus_area")
	if not has_bonus:
		return false
	# 특수 플래그가 있으면 진짜 메타 특성
	for k in ["effect", "proc", "spawn", "awaken", "unique", "special"]:
		if def.has(k):
			return false
	return true


## kind별 슬롯 라벨. 메타 = 고유 특성. 퍼센트-only 지원 특성은 능력치.
## support_name: passive_augment / pstat 일 때 장비 표시명.
static func slot_label(kind: String, band: String = "silver", support_name: String = "", def: Dictionary = {}) -> String:
	match kind:
		"augment":
			return "무기 메타"
		"passive_augment":
			if is_percent_passive(def if not def.is_empty() else {"kind": kind}):
				if support_name != "":
					return "%s 능력치" % support_name
				return "지원 능력치"
			if support_name != "":
				return "%s 메타" % support_name
			return "지원 메타"
		"stat":
			return "무기 능력치"
		"pstat":
			if support_name != "":
				return "%s 능력치" % support_name
			return "지원 능력치"
		"support":
			return "지원 메타"
		"weapon":
			return "무기 메타"
		"heal":
			return "회복"
		_:
			return tier_label(band)


static func band_label(band: String) -> String:
	return band_short(band)


static func band_star_color(band: String) -> Color:
	match band:
		"gold":
			return Color(1.0, 0.82, 0.35)
		"prism":
			return Color(0.85, 0.75, 1.0)
		_:
			return Color(0.78, 0.82, 0.9)


## 현재 진행 밴드. filled_in_band = 특성1+능력치n (0~4).
static func meta_band(completed_bands: int) -> String:
	var idx := clampi(completed_bands, 0, BANDS.size() - 1)
	return str(BANDS[idx])


## 오퍼 카드용 별 개수 (다음으로 채울 칸 = filled+1, 1~4).
static func band_star_count(filled_in_band: int) -> int:
	return clampi(filled_in_band + 1, 1, META_SLOTS_PER_BAND)


static func stat_bonus_pct(band: String) -> float:
	match band:
		"gold":
			return 0.10
		"prism":
			return 0.15
		_:
			return 0.05


# 고유 효과에 더해 선택한 장비에만 누적되는 피해 보너스.
const TRAIT_DAMAGE := {"silver": 0.10, "gold": 0.20, "prism": 0.35}


static func trait_damage(tier: String) -> float:
	return TRAIT_DAMAGE.get(tier, 0.0)


static func rank_cap(id: String) -> int:
	var def := get_by_id(id)
	if def.is_empty():
		return 1
	# 특성/능력치/지원 원샷
	return 1


static func is_slot_choice(id: String) -> bool:
	var def := get_by_id(id)
	if def.is_empty():
		return false
	var kind := str(def.get("kind", ""))
	if kind == "stat" or kind == "pstat" or kind == "heal" or kind == "weapon":
		return false
	return kind in ["support", "augment", "passive_augment"]


static func _owned_mutex_groups(owned: Dictionary, weapon_id: String) -> Dictionary:
	var groups: Dictionary = {}
	for id in owned.keys():
		var def := get_by_id(str(id))
		if weapon_id != "" and str(def.get("weapon", "")) != weapon_id:
			continue
		var g := str(def.get("mutex", ""))
		if g != "":
			groups[g] = true
	return groups


## 무기+티어당 신규 증강은 1개만.
static func _has_tier_pick(weapon_id: String, tier: String, owned: Dictionary) -> bool:
	for id in owned.keys():
		var def := get_by_id(str(id))
		if str(def.get("kind", "")) != "augment":
			continue
		if str(def.get("weapon", "")) != weapon_id:
			continue
		if str(def.get("tier", "")) != tier:
			continue
		return true
	return false


## 원샷: 미보유 신규만. 티어당 1종 / gold_form 상호배타.
static func _filter_augments(weapon_id: String, tier: String, owned: Dictionary, completed: Array = []) -> Array[String]:
	var mutexes := _owned_mutex_groups(owned, weapon_id)
	if _has_tier_pick(weapon_id, tier, owned):
		return []
	var fresh: Array[String] = []
	for c in CHOICES:
		if c.has("unlock") and c.unlock not in completed:
			continue
		if str(c.get("kind", "")) != "augment":
			continue
		if str(c.get("weapon", "")) != weapon_id:
			continue
		if str(c.get("tier", "")) != tier:
			continue
		var id := str(c["id"])
		if owned.has(id):
			continue
		var g := str(c.get("mutex", ""))
		if g != "" and mutexes.has(g):
			continue
		fresh.append(id)
	fresh.shuffle()
	return fresh


static func _has_support_tier_pick(support_id: String, tier: String, owned_traits: Dictionary) -> bool:
	for id in owned_traits.keys():
		var def := get_by_id(str(id))
		if str(def.get("kind", "")) != "passive_augment":
			continue
		if str(def.get("support", "")) != support_id:
			continue
		if str(def.get("tier", "")) != tier:
			continue
		return true
	return false


## 단일 지원의 현재 밴드 메타 후보.
static func _filter_passive_augments_for(support_id: String, tier: String, owned_traits: Dictionary) -> Array[String]:
	if _has_support_tier_pick(support_id, tier, owned_traits):
		return []
	var mutexes: Dictionary = {}
	for oid in owned_traits.keys():
		var odef := get_by_id(str(oid))
		if str(odef.get("support", "")) != support_id:
			continue
		var og := str(odef.get("mutex", ""))
		if og != "":
			mutexes[og] = true
	var fresh: Array[String] = []
	for c in CHOICES:
		if str(c.get("kind", "")) != "passive_augment":
			continue
		if str(c.get("support", "")) != support_id:
			continue
		if str(c.get("tier", "")) != tier:
			continue
		# 메타 슬롯은 고유 effect 특성만
		if str(c.get("effect", "")) == "":
			continue
		var id := str(c["id"])
		if owned_traits.has(id):
			continue
		var g := str(c.get("mutex", ""))
		if g != "" and mutexes.has(g):
			continue
		fresh.append(id)
	fresh.shuffle()
	return fresh


static func heal_choice_id() -> String:
	return "heal_pack"


## 박격포 칸 채움 1(획득) = 3발, 12(프리즘 완료) = 8발. 그 사이는 3,4,5,6,7,8.
static func mortar_shell_count(filled: int) -> int:
	var steps := mini(5, maxi(0, filled - 1) * 5 / 11)
	return 3 + steps


## ctx: weapon_picked, weapons_picked_count, owned_weapon_ids,
##      weapon_id, band, trait_taken, band_stat_ids, augments,
##      passives, passive_augments, passive_meta (support -> {completed,trait_taken,stat_picks}),
##      passive_slot_full
static func roll_mixed_offer(ctx: Dictionary, count: int = 3) -> Array[String]:
	var weapons_picked_count := int(ctx.get("weapons_picked_count", 0))
	if weapons_picked_count <= 0 and not bool(ctx.get("weapon_picked", false)):
		weapons_picked_count = 0
	elif weapons_picked_count <= 0 and bool(ctx.get("weapon_picked", false)):
		weapons_picked_count = 1
	var weapon_id := str(ctx.get("weapon_id", ""))
	var band := str(ctx.get("band", "silver"))
	var trait_taken := bool(ctx.get("trait_taken", false))
	var band_stat_ids: Array = ctx.get("band_stat_ids", [])
	var owned_augments: Dictionary = ctx.get("augments", {})
	var owned_passives: Dictionary = ctx.get("passives", {})
	var owned_passive_augs: Dictionary = ctx.get("passive_augments", {})
	var passive_meta: Dictionary = ctx.get("passive_meta", {})
	var passive_slot_full := bool(ctx.get("passive_slot_full", false))
	var owned_weapon_ids: Array = ctx.get("owned_weapon_ids", [])

	# 미보유 무기 획득: weapon: 카드가 아니라 무기별 실버 메타 중 랜덤 1장.
	# 그 카드를 고르면 무기 장착 + 실버 메타가 동시에 적용된다.
	if weapons_picked_count <= 0:
		var wout: Array[String] = _silver_acquire_weapon_cards([], ctx.get("locked_weapons", []), ctx.get("completed", []))
		var clipped: Array[String] = []
		for id in wout:
			if clipped.size() >= count:
				break
			clipped.append(id)
		return clipped

	var guaranteed: Array[String] = []
	var fillers: Array[String] = []

	# --- 두 번째 무기 슬롯: 미보유 무기의 실버 메타 1장씩 ---
	if weapons_picked_count < 2:
		var seconds: Array[String] = _silver_acquire_weapon_cards(owned_weapon_ids, ctx.get("locked_weapons", []), ctx.get("completed", []))
		if not seconds.is_empty():
			guaranteed.append(str(seconds[0]))
			for i in range(1, seconds.size()):
				fillers.append(str(seconds[i]))

	# --- 무기 트랙: 장착 중인 무기마다 비어 있는 메타 특성을 넣는다. 활성 무기만 보면 다른 슬롯 특성이 안 나온다. ---
	var weapon_tracks: Array = ctx.get("weapon_tracks", [])
	if not weapon_tracks.is_empty():
		for tr_meta_v in weapon_tracks:
			var tr_meta: Dictionary = tr_meta_v
			var mwid := str(tr_meta.get("id", ""))
			if mwid == "" or mwid == "pistol":
				continue
			if bool(tr_meta.get("trait_taken", false)):
				continue
			var mband := str(tr_meta.get("band", "silver"))
			var mowned: Dictionary = tr_meta.get("augments", {})
			var wmetas := _filter_augments(mwid, mband, mowned, ctx.get("completed", []))
			if wmetas.is_empty():
				continue
			guaranteed.append(str(wmetas[0]))
			for i in range(1, wmetas.size()):
				fillers.append(str(wmetas[i]))
	elif weapon_id != "" and weapon_id != "pistol" and not trait_taken:
		var wmetas_fallback := _filter_augments(weapon_id, band, owned_augments, ctx.get("completed", []))
		if not wmetas_fallback.is_empty():
			guaranteed.append(str(wmetas_fallback[0]))
			for i in range(1, wmetas_fallback.size()):
				fillers.append(str(wmetas_fallback[i]))
	var stat_pool: Array[String] = []
	if not weapon_tracks.is_empty():
		for tr_v in weapon_tracks:
			var tr: Dictionary = tr_v
			var twid := str(tr.get("id", ""))
			if twid == "" or twid == "pistol":
				continue
			if not bool(tr.get("trait_taken", false)):
				continue
			var tids: Array = tr.get("band_stat_ids", [])
			if tids.size() >= META_STAT_SLOTS:
				continue
			var locked_w: Array = tr.get("locked_stat_ids", [])
			# 같은 밴드 안 능력치 중복 허용. 승급 후에는 locked 트랙만.
			for sid2 in weapon_stat_pool(twid):
				if locked_w.size() > 0 and not locked_w.has(sid2):
					continue
				stat_pool.append(wstat_id(twid, sid2))
	elif weapon_id != "" and weapon_id != "pistol" and trait_taken and band_stat_ids.size() < META_STAT_SLOTS:
		for sid3 in weapon_stat_pool(weapon_id):
			stat_pool.append(wstat_id(weapon_id, sid3))
	stat_pool.shuffle()
	for sid4 in stat_pool:
		fillers.append(sid4)

	# --- 패시브 장비별 트랙 ---
	var support_ids: Array = owned_passives.keys()
	support_ids.shuffle()
	for sid_v in support_ids:
		var sid := str(sid_v)
		var st: Dictionary = passive_meta.get(sid, {})
		var completed := int(st.get("completed", 0))
		if completed >= BANDS.size():
			continue
		var sband := meta_band(completed)
		var s_trait := bool(st.get("trait_taken", false))
		var s_stats: Array = st.get("stat_picks", [])
		var s_locked: Array = st.get("locked_stats", [])
		if not s_trait:
			var smetas := _filter_passive_augments_for(sid, sband, owned_passive_augs)
			if smetas.is_empty():
				continue
			# 메타 필요 트랙은 guaranteed에 1장 우선
			guaranteed.append(str(smetas[0]))
			for i in range(1, smetas.size()):
				fillers.append(str(smetas[i]))
		elif s_stats.size() < META_STAT_SLOTS:
			# 같은 밴드 안 능력치 중복 허용. 승급 후에는 locked 트랙만.
			for key in support_stat_keys(sid, s_locked):
				if s_locked.size() > 0 and not s_locked.has(key):
					continue
				fillers.append(pstat_id(sid, key))

	# 신규 지원: bare support 대신 지원별 실버 메타 중 랜덤 1장.
	if not passive_slot_full:
		var acquire_supports: Array[String] = _silver_acquire_support_cards(owned_passives, owned_passive_augs)
		for sid_card in acquire_supports:
			fillers.append(sid_card)

	guaranteed.shuffle()
	fillers.shuffle()
	var out: Array[String] = []
	for id in guaranteed:
		if out.size() >= count:
			break
		if out.has(id):
			continue
		out.append(id)
	for id in fillers:
		if out.size() >= count:
			break
		if out.has(id):
			continue
		out.append(id)
	return out


## 보물: 지금 집을 수 있는 메타가 있으면 그것만, 없으면 능력치.
static func roll_chest_offer(ctx: Dictionary, count: int = 3) -> Array[String]:
	var pool: Array[String] = chest_meta_pool(ctx)
	if pool.is_empty():
		pool = chest_stat_pool(ctx)
	pool.shuffle()
	var out: Array[String] = []
	for id in pool:
		if out.size() >= count:
			break
		if out.has(id):
			continue
		out.append(id)
	return out


static func chest_meta_pool(ctx: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var weapons_picked_count := int(ctx.get("weapons_picked_count", 0))
	var owned_weapon_ids: Array = ctx.get("owned_weapon_ids", [])
	var owned_passives: Dictionary = ctx.get("passives", {})
	var owned_passive_augs: Dictionary = ctx.get("passive_augments", {})
	var passive_meta: Dictionary = ctx.get("passive_meta", {})
	var passive_slot_full := bool(ctx.get("passive_slot_full", false))
	var weapon_tracks: Array = ctx.get("weapon_tracks", [])
	if weapons_picked_count < 2:
		for id in _silver_acquire_weapon_cards(owned_weapon_ids, ctx.get("locked_weapons", []), ctx.get("completed", [])):
			out.append(str(id))
	for tr_v in weapon_tracks:
		var tr: Dictionary = tr_v
		if bool(tr.get("trait_taken", false)):
			continue
		var mwid := str(tr.get("id", ""))
		if mwid == "" or mwid == "pistol":
			continue
		var mband := str(tr.get("band", "silver"))
		var mowned: Dictionary = tr.get("augments", {})
		for id2 in _filter_augments(mwid, mband, mowned, ctx.get("completed", [])):
			out.append(str(id2))
	for sid_v in owned_passives.keys():
		var sid := str(sid_v)
		var st: Dictionary = passive_meta.get(sid, {})
		var completed := int(st.get("completed", 0))
		if completed >= BANDS.size():
			continue
		if bool(st.get("trait_taken", false)):
			continue
		var sband := meta_band(completed)
		for id3 in _filter_passive_augments_for(sid, sband, owned_passive_augs):
			out.append(str(id3))
	if not passive_slot_full:
		for id4 in _silver_acquire_support_cards(owned_passives, owned_passive_augs):
			out.append(str(id4))
	return out


static func chest_stat_pool(ctx: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var weapon_tracks: Array = ctx.get("weapon_tracks", [])
	var owned_passives: Dictionary = ctx.get("passives", {})
	var passive_meta: Dictionary = ctx.get("passive_meta", {})
	for tr_v in weapon_tracks:
		var tr: Dictionary = tr_v
		var twid := str(tr.get("id", ""))
		if twid == "" or twid == "pistol":
			continue
		if not bool(tr.get("trait_taken", false)):
			continue
		var tids: Array = tr.get("band_stat_ids", [])
		if tids.size() >= META_STAT_SLOTS:
			continue
		var locked_w: Array = tr.get("locked_stat_ids", [])
		for sid2 in weapon_stat_pool(twid):
			if locked_w.size() > 0 and not locked_w.has(sid2):
				continue
			out.append(wstat_id(twid, sid2))
	for sid_v in owned_passives.keys():
		var sid := str(sid_v)
		var st: Dictionary = passive_meta.get(sid, {})
		var completed := int(st.get("completed", 0))
		if completed >= BANDS.size():
			continue
		if not bool(st.get("trait_taken", false)):
			continue
		var s_stats: Array = st.get("stat_picks", [])
		if s_stats.size() >= META_STAT_SLOTS:
			continue
		var s_locked: Array = st.get("locked_stats", [])
		for key in support_stat_keys(sid, s_locked):
			if s_locked.size() > 0 and not s_locked.has(key):
				continue
			out.append(pstat_id(sid, key))
	return out


## 미보유 무기마다 실버 메타 후보 중 1장을 뽑아 획득 카드로 쓴다.
static func _silver_acquire_weapon_cards(owned_weapon_ids: Array, locked: Array = [], completed: Array = []) -> Array[String]:
	var out: Array[String] = []
	for wid in WeaponCatalog.pickable_ids():
		if wid in locked:
			continue
		var already := false
		for owned in owned_weapon_ids:
			if str(owned) == wid:
				already = true
				break
		if already:
			continue
		var metas := _filter_augments(wid, "silver", {}, completed)
		if metas.is_empty():
			continue
		out.append(str(metas[0]))
	out.shuffle()
	return out


## 미보유 지원마다 실버 메타 후보 중 1장을 뽑아 획득 카드로 쓴다.
static func _silver_acquire_support_cards(owned_passives: Dictionary, owned_traits: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for c in CHOICES:
		if str(c.get("kind", "")) != "support":
			continue
		var sid := str(c["id"])
		if owned_passives.has(sid):
			continue
		var metas := _filter_passive_augments_for(sid, "silver", owned_traits)
		if metas.is_empty():
			continue
		out.append(str(metas[0]))
	out.shuffle()
	return out


static func roll_basic_and_support(owned_passives: Dictionary, owned_stats: Dictionary, count: int = 3) -> Array[String]:
	# 폴백용. 스탯은 원샷이라 미보유만, 지원은 랭크 여유분.
	var fresh: Array[String] = []
	var owned_ids: Array[String] = []
	for c in CHOICES:
		var kind := str(c.get("kind", ""))
		if kind != "stat" and kind != "support":
			continue
		var id := str(c["id"])
		if kind == "stat":
			# 전역 원샷이 아니라 밴드별이므로 여기선 미보유 우선
			if owned_stats.has(id):
				owned_ids.append(id)
			else:
				fresh.append(id)
			continue
		var max_rank := int(c.get("max_rank", 5))
		if owned_passives.has(id):
			if int(owned_passives[id]) >= max_rank:
				continue
			owned_ids.append(id)
		else:
			fresh.append(id)
	fresh.shuffle()
	owned_ids.shuffle()
	var out: Array[String] = []
	for id in fresh:
		if out.size() >= count:
			break
		out.append(id)
	for id in owned_ids:
		if out.size() >= count:
			break
		if not out.has(id):
			out.append(id)
	return out
