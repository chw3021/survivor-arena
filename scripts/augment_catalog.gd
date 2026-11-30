class_name AugmentCatalog
extends Object

## 인게임 선택지 카탈로그.
## kind: weapon | stat | pstat | support | augment | passive_augment
## tier: weapon | basic | support | silver | gold | prism
## 무기메타/패시브메타: 밴드당 특성1 + 능력치3. 지원은 슬롯 장비(획득 시점 밴드 배율).

const CHOICES := [
	# --- 무기 스탯 ---
	{"id": "stat_damage", "kind": "stat", "tier": "basic", "name": "데미지 상승", "desc": "무기 피해 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_aspeed", "kind": "stat", "tier": "basic", "name": "공격속도 상승", "desc": "공격속도 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_ammo", "kind": "stat", "tier": "basic", "name": "장탄수 증가", "desc": "탄창 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_reload", "kind": "stat", "tier": "basic", "name": "장전속도 상승", "desc": "재장전 시간 감소", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_range", "kind": "stat", "tier": "basic", "name": "사거리/범위 증가", "desc": "사거리와 범위 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "stat_crit_dmg", "kind": "stat", "tier": "basic", "name": "치명타 데미지 증가", "desc": "치명타 피해 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},

	# --- 패시브 능력치는 런타임 id: pstat:{support}:{dmg|cd|area} (장비별, 중복 가능) ---

	# --- 공통 지원 (슬롯 최대 4). 메타 특성은 support 필드 참조 ---
	{"id": "bomb_support", "kind": "support", "tier": "support", "name": "폭격 지원", "desc": "시선 지점 지연 폭격", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "auto_mine", "kind": "support", "tier": "support", "name": "자동 지뢰", "desc": "발밑 자동 지뢰", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "explosive_rounds", "kind": "support", "tier": "support", "name": "폭발탄약 보급", "desc": "N회 공격마다 폭발탄", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "sniper_support", "kind": "support", "tier": "support", "name": "저격 지원", "desc": "랜덤 적 지연 레이저", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "auto_turret", "kind": "support", "tier": "support", "name": "자동포탑", "desc": "주변 포탑 자동공격", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "orbit_laser", "kind": "support", "tier": "support", "name": "궤도 레이저", "desc": "하늘에서 직선 레이저", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "combat_drone", "kind": "support", "tier": "support", "name": "전투드론", "desc": "따라다니며 자동공격", "dmg_type": DamageTypes.Type.NONE},
	{"id": "tesla_coil", "kind": "support", "tier": "support", "name": "테슬라코일", "desc": "주변 주기 전격", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "emp_shockwave", "kind": "support", "tier": "support", "name": "EMP충격파", "desc": "N회 공격마다 EMP", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "mortar_support", "kind": "support", "tier": "support", "name": "박격포 지원", "desc": "원거리 낙하 박격포 탄착", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 자동 지뢰 메타 ==========
	{"id": "am_dense", "kind": "passive_augment", "tier": "silver", "support": "auto_mine", "name": "고밀도 장약", "desc": "지뢰 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_quickfuse", "kind": "passive_augment", "tier": "silver", "support": "auto_mine", "name": "신속 신관", "desc": "지뢰 쿨다운 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_wide", "kind": "passive_augment", "tier": "silver", "support": "auto_mine", "name": "광역 파편", "desc": "지뢰 범위 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_trail", "kind": "passive_augment", "tier": "silver", "support": "auto_mine", "name": "매설 흔적", "desc": "지뢰 피해 +10%, 범위 +10%", "bonus_dmg": 0.1, "bonus_area": 0.1, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_cluster", "kind": "passive_augment", "tier": "gold", "support": "auto_mine", "mutex": "am_gold", "name": "집속 지뢰", "desc": "지뢰 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_chain", "kind": "passive_augment", "tier": "gold", "support": "auto_mine", "mutex": "am_gold", "name": "연쇄 지뢰", "desc": "지뢰 범위 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_rapid", "kind": "passive_augment", "tier": "gold", "support": "auto_mine", "mutex": "am_gold", "name": "속설 지뢰", "desc": "지뢰 쿨다운 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_spike", "kind": "passive_augment", "tier": "gold", "support": "auto_mine", "mutex": "am_gold", "name": "가시 지뢰", "desc": "지뢰 피해 +25%, 쿨 -10%", "bonus_dmg": 0.25, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_nuke", "kind": "passive_augment", "tier": "prism", "support": "auto_mine", "name": "소형 전술핵", "desc": "지뢰 피해 +60%", "bonus_dmg": 0.6, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_carpet", "kind": "passive_augment", "tier": "prism", "support": "auto_mine", "name": "융단 매설", "desc": "지뢰 범위 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_factory", "kind": "passive_augment", "tier": "prism", "support": "auto_mine", "name": "지뢰 공장", "desc": "지뢰 쿨다운 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "am_apocalypse", "kind": "passive_augment", "tier": "prism", "support": "auto_mine", "name": "파멸 지대", "desc": "지뢰 피해 +30%, 범위 +30%", "bonus_dmg": 0.3, "bonus_area": 0.3, "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 폭격 지원 메타 ==========
	{"id": "bs_payload", "kind": "passive_augment", "tier": "silver", "support": "bomb_support", "name": "증장 폭탄", "desc": "폭격 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_reload", "kind": "passive_augment", "tier": "silver", "support": "bomb_support", "name": "급속 재장전", "desc": "폭격 쿨다운 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_spread", "kind": "passive_augment", "tier": "silver", "support": "bomb_support", "name": "확산 탄착", "desc": "폭격 범위 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_mark", "kind": "passive_augment", "tier": "silver", "support": "bomb_support", "name": "표적 지시", "desc": "폭격 피해 +10%, 쿨 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_heavy", "kind": "passive_augment", "tier": "gold", "support": "bomb_support", "mutex": "bs_gold", "name": "중폭격", "desc": "폭격 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_barrage", "kind": "passive_augment", "tier": "gold", "support": "bomb_support", "mutex": "bs_gold", "name": "연속 폭격", "desc": "폭격 쿨다운 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_napalm", "kind": "passive_augment", "tier": "gold", "support": "bomb_support", "mutex": "bs_gold", "name": "네이팜 폭격", "desc": "폭격 범위 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_precision", "kind": "passive_augment", "tier": "gold", "support": "bomb_support", "mutex": "bs_gold", "name": "정밀 폭격", "desc": "폭격 피해 +25%, 범위 +10%", "bonus_dmg": 0.25, "bonus_area": 0.1, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_saturation", "kind": "passive_augment", "tier": "prism", "support": "bomb_support", "name": "포화 폭격", "desc": "폭격 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_storm", "kind": "passive_augment", "tier": "prism", "support": "bomb_support", "name": "폭풍 투하", "desc": "폭격 쿨다운 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_crater", "kind": "passive_augment", "tier": "prism", "support": "bomb_support", "name": "거대 크레이터", "desc": "폭격 범위 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "bs_doomsday", "kind": "passive_augment", "tier": "prism", "support": "bomb_support", "name": "종말 투하", "desc": "폭격 피해 +30%, 범위 +25%", "bonus_dmg": 0.3, "bonus_area": 0.25, "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 폭발탄약 메타 ==========
	{"id": "er_pack", "kind": "passive_augment", "tier": "silver", "support": "explosive_rounds", "name": "여분 폭약", "desc": "폭발탄 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_cycle", "kind": "passive_augment", "tier": "silver", "support": "explosive_rounds", "name": "빠른 장전주기", "desc": "폭발탄 주기 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_blast", "kind": "passive_augment", "tier": "silver", "support": "explosive_rounds", "name": "확장 폭압", "desc": "폭발탄 범위 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_primer", "kind": "passive_augment", "tier": "silver", "support": "explosive_rounds", "name": "안정 뇌관", "desc": "폭발탄 피해 +10%, 주기 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_he", "kind": "passive_augment", "tier": "gold", "support": "explosive_rounds", "mutex": "er_gold", "name": "고폭 탄두", "desc": "폭발탄 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_burst", "kind": "passive_augment", "tier": "gold", "support": "explosive_rounds", "mutex": "er_gold", "name": "연발 폭약", "desc": "폭발탄 주기 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_shock", "kind": "passive_augment", "tier": "gold", "support": "explosive_rounds", "mutex": "er_gold", "name": "충격 폭약", "desc": "폭발탄 범위 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_hybrid", "kind": "passive_augment", "tier": "gold", "support": "explosive_rounds", "mutex": "er_gold", "name": "복합 폭약", "desc": "폭발탄 피해 +20%, 범위 +20%", "bonus_dmg": 0.2, "bonus_area": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_devastator", "kind": "passive_augment", "tier": "prism", "support": "explosive_rounds", "name": "파괴자 탄두", "desc": "폭발탄 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_machine", "kind": "passive_augment", "tier": "prism", "support": "explosive_rounds", "name": "폭약 기관", "desc": "폭발탄 주기 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_wave", "kind": "passive_augment", "tier": "prism", "support": "explosive_rounds", "name": "폭압파", "desc": "폭발탄 범위 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "er_cataclysm", "kind": "passive_augment", "tier": "prism", "support": "explosive_rounds", "name": "대격변 탄", "desc": "폭발탄 피해 +30%, 범위 +30%", "bonus_dmg": 0.3, "bonus_area": 0.3, "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 저격 지원 메타 ==========
	{"id": "ss_pierce", "kind": "passive_augment", "tier": "silver", "support": "sniper_support", "name": "관통 지원탄", "desc": "저격 지원 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_spot", "kind": "passive_augment", "tier": "silver", "support": "sniper_support", "name": "조준 보조", "desc": "저격 지원 쿨 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_scope", "kind": "passive_augment", "tier": "silver", "support": "sniper_support", "name": "광역 조준", "desc": "저격 지원 표적 판정 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_steady", "kind": "passive_augment", "tier": "silver", "support": "sniper_support", "name": "안정 사격", "desc": "저격 지원 피해 +10%, 쿨 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_antimater", "kind": "passive_augment", "tier": "gold", "support": "sniper_support", "mutex": "ss_gold", "name": "대물 지원", "desc": "저격 지원 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_volley", "kind": "passive_augment", "tier": "gold", "support": "sniper_support", "mutex": "ss_gold", "name": "연발 지원", "desc": "저격 지원 쿨 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_laser", "kind": "passive_augment", "tier": "gold", "support": "sniper_support", "mutex": "ss_gold", "name": "지시 레이저", "desc": "저격 지원 범위 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_hunter", "kind": "passive_augment", "tier": "gold", "support": "sniper_support", "mutex": "ss_gold", "name": "사냥꾼", "desc": "저격 지원 피해 +25%, 쿨 -10%", "bonus_dmg": 0.25, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_execute", "kind": "passive_augment", "tier": "prism", "support": "sniper_support", "name": "처형 지원", "desc": "저격 지원 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_overwatch", "kind": "passive_augment", "tier": "prism", "support": "sniper_support", "name": "상시 감시", "desc": "저격 지원 쿨 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_rail", "kind": "passive_augment", "tier": "prism", "support": "sniper_support", "name": "레일 지원", "desc": "저격 지원 범위 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ss_ghost", "kind": "passive_augment", "tier": "prism", "support": "sniper_support", "name": "유령 저격", "desc": "저격 지원 피해 +30%, 범위 +20%", "bonus_dmg": 0.3, "bonus_area": 0.2, "dmg_type": DamageTypes.Type.PIERCE},

	# ========== 자동포탑 메타 ==========
	{"id": "at_barrel", "kind": "passive_augment", "tier": "silver", "support": "auto_turret", "name": "강화 총열", "desc": "포탑 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_servo", "kind": "passive_augment", "tier": "silver", "support": "auto_turret", "name": "고속 서보", "desc": "포탑 쿨 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_sensor", "kind": "passive_augment", "tier": "silver", "support": "auto_turret", "name": "광역 센서", "desc": "포탑 사거리 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_belt", "kind": "passive_augment", "tier": "silver", "support": "auto_turret", "name": "연장 탄띠", "desc": "포탑 피해 +10%, 쿨 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_gatling", "kind": "passive_augment", "tier": "gold", "support": "auto_turret", "mutex": "at_gold", "name": "개틀링 포탑", "desc": "포탑 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_factory", "kind": "passive_augment", "tier": "gold", "support": "auto_turret", "mutex": "at_gold", "name": "급속 배치", "desc": "포탑 쿨 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_fort", "kind": "passive_augment", "tier": "gold", "support": "auto_turret", "mutex": "at_gold", "name": "요새 포탑", "desc": "포탑 사거리 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_smart", "kind": "passive_augment", "tier": "gold", "support": "auto_turret", "mutex": "at_gold", "name": "스마트 조준", "desc": "포탑 피해 +25%, 사거리 +10%", "bonus_dmg": 0.25, "bonus_area": 0.1, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_siege", "kind": "passive_augment", "tier": "prism", "support": "auto_turret", "name": "공성 포탑", "desc": "포탑 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_swarm", "kind": "passive_augment", "tier": "prism", "support": "auto_turret", "name": "포탑 군집", "desc": "포탑 쿨 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_citadel", "kind": "passive_augment", "tier": "prism", "support": "auto_turret", "name": "시타델", "desc": "포탑 사거리 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "at_annihilator", "kind": "passive_augment", "tier": "prism", "support": "auto_turret", "name": "섬멸 포탑", "desc": "포탑 피해 +30%, 사거리 +25%", "bonus_dmg": 0.3, "bonus_area": 0.25, "dmg_type": DamageTypes.Type.PIERCE},

	# ========== 궤도 레이저 메타 ==========
	{"id": "ol_focus", "kind": "passive_augment", "tier": "silver", "support": "orbit_laser", "name": "집속 빔", "desc": "궤도 레이저 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_cool", "kind": "passive_augment", "tier": "silver", "support": "orbit_laser", "name": "급속 냉각", "desc": "궤도 레이저 쿨 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_widen", "kind": "passive_augment", "tier": "silver", "support": "orbit_laser", "name": "광폭 빔", "desc": "궤도 레이저 폭 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_align", "kind": "passive_augment", "tier": "silver", "support": "orbit_laser", "name": "궤도 정렬", "desc": "궤도 레이저 피해 +10%, 쿨 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_lance", "kind": "passive_augment", "tier": "gold", "support": "orbit_laser", "mutex": "ol_gold", "name": "궤도 랜스", "desc": "궤도 레이저 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_rain", "kind": "passive_augment", "tier": "gold", "support": "orbit_laser", "mutex": "ol_gold", "name": "빔 세례", "desc": "궤도 레이저 쿨 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_sweep", "kind": "passive_augment", "tier": "gold", "support": "orbit_laser", "mutex": "ol_gold", "name": "소탕 빔", "desc": "궤도 레이저 폭 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_prism", "kind": "passive_augment", "tier": "gold", "support": "orbit_laser", "mutex": "ol_gold", "name": "분광 궤도", "desc": "궤도 레이저 피해 +20%, 폭 +20%", "bonus_dmg": 0.2, "bonus_area": 0.2, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_sun", "kind": "passive_augment", "tier": "prism", "support": "orbit_laser", "name": "태양창", "desc": "궤도 레이저 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_continuous", "kind": "passive_augment", "tier": "prism", "support": "orbit_laser", "name": "지속 조사", "desc": "궤도 레이저 쿨 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_curtain", "kind": "passive_augment", "tier": "prism", "support": "orbit_laser", "name": "광막", "desc": "궤도 레이저 폭 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ol_judgment", "kind": "passive_augment", "tier": "prism", "support": "orbit_laser", "name": "궤도 심판", "desc": "궤도 레이저 피해 +30%, 폭 +25%", "bonus_dmg": 0.3, "bonus_area": 0.25, "dmg_type": DamageTypes.Type.PIERCE},

	# ========== 전투드론 메타 ==========
	{"id": "cd_ammo", "kind": "passive_augment", "tier": "silver", "support": "combat_drone", "name": "드론 탄약", "desc": "드론 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_thruster", "kind": "passive_augment", "tier": "silver", "support": "combat_drone", "name": "추력기", "desc": "드론 사격 주기 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_radar", "kind": "passive_augment", "tier": "silver", "support": "combat_drone", "name": "탐지 레이더", "desc": "드론 사거리 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_link", "kind": "passive_augment", "tier": "silver", "support": "combat_drone", "name": "원격 링크", "desc": "드론 피해 +10%, 주기 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_assault", "kind": "passive_augment", "tier": "gold", "support": "combat_drone", "mutex": "cd_gold", "name": "돌격 드론", "desc": "드론 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_swarm", "kind": "passive_augment", "tier": "gold", "support": "combat_drone", "mutex": "cd_gold", "name": "군집 드론", "desc": "드론 사격 주기 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_hunter", "kind": "passive_augment", "tier": "gold", "support": "combat_drone", "mutex": "cd_gold", "name": "추적 드론", "desc": "드론 사거리 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_gunship", "kind": "passive_augment", "tier": "gold", "support": "combat_drone", "mutex": "cd_gold", "name": "건십 드론", "desc": "드론 피해 +25%, 사거리 +10%", "bonus_dmg": 0.25, "bonus_area": 0.1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_war", "kind": "passive_augment", "tier": "prism", "support": "combat_drone", "name": "전쟁드론", "desc": "드론 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_blitz", "kind": "passive_augment", "tier": "prism", "support": "combat_drone", "name": "전격 드론", "desc": "드론 사격 주기 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_overwatch", "kind": "passive_augment", "tier": "prism", "support": "combat_drone", "name": "상공 감시", "desc": "드론 사거리 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.NONE},
	{"id": "cd_apex", "kind": "passive_augment", "tier": "prism", "support": "combat_drone", "name": "정점 드론", "desc": "드론 피해 +30%, 사거리 +25%", "bonus_dmg": 0.3, "bonus_area": 0.25, "dmg_type": DamageTypes.Type.NONE},

	# ========== 테슬라코일 메타 ==========
	{"id": "tc_coil", "kind": "passive_augment", "tier": "silver", "support": "tesla_coil", "name": "강화 코일", "desc": "테슬라 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_cycle", "kind": "passive_augment", "tier": "silver", "support": "tesla_coil", "name": "빠른 방전", "desc": "테슬라 쿨 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_field", "kind": "passive_augment", "tier": "silver", "support": "tesla_coil", "name": "확장 전장", "desc": "테슬라 범위 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_ground", "kind": "passive_augment", "tier": "silver", "support": "tesla_coil", "name": "접지 안정", "desc": "테슬라 피해 +10%, 쿨 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_arc", "kind": "passive_augment", "tier": "gold", "support": "tesla_coil", "mutex": "tc_gold", "name": "고압 아크", "desc": "테슬라 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_pulse", "kind": "passive_augment", "tier": "gold", "support": "tesla_coil", "mutex": "tc_gold", "name": "펄스 연사", "desc": "테슬라 쿨 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_dome", "kind": "passive_augment", "tier": "gold", "support": "tesla_coil", "mutex": "tc_gold", "name": "전격 돔", "desc": "테슬라 범위 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_stormlet", "kind": "passive_augment", "tier": "gold", "support": "tesla_coil", "mutex": "tc_gold", "name": "소형 뇌우", "desc": "테슬라 피해 +20%, 범위 +20%", "bonus_dmg": 0.2, "bonus_area": 0.2, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_thunder", "kind": "passive_augment", "tier": "prism", "support": "tesla_coil", "name": "뇌신", "desc": "테슬라 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_machinegun", "kind": "passive_augment", "tier": "prism", "support": "tesla_coil", "name": "전격 기관", "desc": "테슬라 쿨 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_tempest", "kind": "passive_augment", "tier": "prism", "support": "tesla_coil", "name": "템페스트", "desc": "테슬라 범위 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "tc_godwire", "kind": "passive_augment", "tier": "prism", "support": "tesla_coil", "name": "신성 전선", "desc": "테슬라 피해 +30%, 범위 +25%", "bonus_dmg": 0.3, "bonus_area": 0.25, "dmg_type": DamageTypes.Type.ELECTRIC},

	# ========== EMP충격파 메타 ==========
	{"id": "es_cell", "kind": "passive_augment", "tier": "silver", "support": "emp_shockwave", "name": "여분 전지", "desc": "EMP 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_cap", "kind": "passive_augment", "tier": "silver", "support": "emp_shockwave", "name": "고속 커패시터", "desc": "EMP 주기 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_wave", "kind": "passive_augment", "tier": "silver", "support": "emp_shockwave", "name": "광역 파동", "desc": "EMP 범위 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_tune", "kind": "passive_augment", "tier": "silver", "support": "emp_shockwave", "name": "주파수 조율", "desc": "EMP 피해 +10%, 주기 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_over", "kind": "passive_augment", "tier": "gold", "support": "emp_shockwave", "mutex": "es_gold", "name": "과충전 EMP", "desc": "EMP 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_burst", "kind": "passive_augment", "tier": "gold", "support": "emp_shockwave", "mutex": "es_gold", "name": "연발 EMP", "desc": "EMP 주기 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_nova", "kind": "passive_augment", "tier": "gold", "support": "emp_shockwave", "mutex": "es_gold", "name": "EMP 노바", "desc": "EMP 범위 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_chain", "kind": "passive_augment", "tier": "gold", "support": "emp_shockwave", "mutex": "es_gold", "name": "연쇄 EMP", "desc": "EMP 피해 +20%, 범위 +20%", "bonus_dmg": 0.2, "bonus_area": 0.2, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_blackout", "kind": "passive_augment", "tier": "prism", "support": "emp_shockwave", "name": "블랙아웃", "desc": "EMP 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_loop", "kind": "passive_augment", "tier": "prism", "support": "emp_shockwave", "name": "피드백 루프", "desc": "EMP 주기 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_storm", "kind": "passive_augment", "tier": "prism", "support": "emp_shockwave", "name": "이온 폭풍", "desc": "EMP 범위 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "es_collapse", "kind": "passive_augment", "tier": "prism", "support": "emp_shockwave", "name": "계통 붕괴", "desc": "EMP 피해 +30%, 범위 +25%", "bonus_dmg": 0.3, "bonus_area": 0.25, "dmg_type": DamageTypes.Type.ELECTRIC},

	# ========== 박격포 메타 ==========
	{"id": "ms_shell", "kind": "passive_augment", "tier": "silver", "support": "mortar_support", "name": "증장 포탄", "desc": "박격포 피해 +20%", "bonus_dmg": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_crew", "kind": "passive_augment", "tier": "silver", "support": "mortar_support", "name": "숙련 포반", "desc": "박격포 쿨 -15%", "bonus_cd": 0.15, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_splash", "kind": "passive_augment", "tier": "silver", "support": "mortar_support", "name": "광역 탄착", "desc": "박격포 범위 +20%", "bonus_area": 0.2, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_spotter", "kind": "passive_augment", "tier": "silver", "support": "mortar_support", "name": "관측수", "desc": "박격포 피해 +10%, 쿨 -10%", "bonus_dmg": 0.1, "bonus_cd": 0.1, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_he", "kind": "passive_augment", "tier": "gold", "support": "mortar_support", "mutex": "ms_gold", "name": "고폭 포탄", "desc": "박격포 피해 +40%", "bonus_dmg": 0.4, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_rapid", "kind": "passive_augment", "tier": "gold", "support": "mortar_support", "mutex": "ms_gold", "name": "속사 박격포", "desc": "박격포 쿨 -30%", "bonus_cd": 0.3, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_carpet", "kind": "passive_augment", "tier": "gold", "support": "mortar_support", "mutex": "ms_gold", "name": "융단 탄착", "desc": "박격포 범위 +35%", "bonus_area": 0.35, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_guided", "kind": "passive_augment", "tier": "gold", "support": "mortar_support", "mutex": "ms_gold", "name": "유도 포탄", "desc": "박격포 피해 +25%, 범위 +10%", "bonus_dmg": 0.25, "bonus_area": 0.1, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_siege", "kind": "passive_augment", "tier": "prism", "support": "mortar_support", "name": "공성 박격포", "desc": "박격포 피해 +55%", "bonus_dmg": 0.55, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_battery", "kind": "passive_augment", "tier": "prism", "support": "mortar_support", "name": "포대 집중", "desc": "박격포 쿨 -40%", "bonus_cd": 0.4, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_quake", "kind": "passive_augment", "tier": "prism", "support": "mortar_support", "name": "지진 탄착", "desc": "박격포 범위 +50%", "bonus_area": 0.5, "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ms_obliterate", "kind": "passive_augment", "tier": "prism", "support": "mortar_support", "name": "말살 포격", "desc": "박격포 피해 +30%, 범위 +25%", "bonus_dmg": 0.3, "bonus_area": 0.25, "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 관통 권총 ==========
	{"id": "pp_ricochet", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "name": "도비탄", "desc": "명중 시 다른 적으로 튕김 (피해 감소)", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_precise_load", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "name": "정밀장전", "desc": "장전 후 첫 공격 치명타", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_focus_fire", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "name": "집중 사격", "desc": "동일 적 연속 명중 시 피해 증가", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_tactical_reload", "kind": "augment", "tier": "silver", "weapon": "pierce_pistol", "name": "전술 재장전", "desc": "구르기 쿨 감소, 구르기 시 장전", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_dual", "kind": "augment", "tier": "gold", "weapon": "pierce_pistol", "mutex": "gold_form", "name": "쌍권총", "desc": "탄환이 소범위 폭발로 변경", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_magnum", "kind": "augment", "tier": "gold", "weapon": "pierce_pistol", "mutex": "gold_form", "name": "대구경탄환 권총", "desc": "장탄 -6, 한 발 피해 대폭 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_revolver", "kind": "augment", "tier": "gold", "weapon": "pierce_pistol", "mutex": "gold_form", "name": "속사 리볼버", "desc": "탄창 빌 때까지 연사, 공격속도 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_golden", "kind": "augment", "tier": "gold", "weapon": "pierce_pistol", "mutex": "gold_form", "name": "황금총", "desc": "약한 적/보스를 추적하는 마법탄", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_dodge_shot", "kind": "augment", "tier": "prism", "weapon": "pierce_pistol", "name": "회피 사격", "desc": "구르기 시 전방 사격", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_style", "kind": "augment", "tier": "prism", "weapon": "pierce_pistol", "name": "본질보다는 스타일", "desc": "구르기 후 다음 공격 확정 치명타", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_last_round", "kind": "augment", "tier": "prism", "weapon": "pierce_pistol", "name": "비장의 한발", "desc": "마지막 탄이 치명타 폭발", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "pp_incendiary", "kind": "augment", "tier": "prism", "weapon": "pierce_pistol", "name": "작열 탄환", "desc": "명중 시 주변 화염 피해", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 샷건 ==========
	{"id": "sg_explosive", "kind": "augment", "tier": "silver", "weapon": "shotgun", "name": "폭발 산탄", "desc": "명중 시 소폭발", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_auto_reload", "kind": "augment", "tier": "silver", "weapon": "shotgun", "name": "습관성 장전", "desc": "미공격 중 자동 장전", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_frag", "kind": "augment", "tier": "silver", "weapon": "shotgun", "name": "파편탄", "desc": "피격 적에게 취약 표식", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_heavy", "kind": "augment", "tier": "silver", "weapon": "shotgun", "name": "중탄두", "desc": "탄 크기/피해 상승, 탄수/속도 감소", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_double", "kind": "augment", "tier": "gold", "weapon": "shotgun", "mutex": "gold_form", "name": "더블배럴", "desc": "2발 고정, 피해 대폭 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_slug", "kind": "augment", "tier": "gold", "weapon": "shotgun", "mutex": "gold_form", "name": "슬러그 샷건", "desc": "단발 고화력, 사거리 증가", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_auto", "kind": "augment", "tier": "gold", "weapon": "shotgun", "mutex": "gold_form", "name": "자동 샷건", "desc": "연사 + 장탄 +10", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sg_riot", "kind": "augment", "tier": "gold", "weapon": "shotgun", "mutex": "gold_form", "name": "진압용 샷건", "desc": "확산 극대, 근거리 피해 증가, 사거리 감소", "dmg_type": DamageTypes.Type.PIERCE},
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
	{"id": "ar_mp5", "kind": "augment", "tier": "gold", "weapon": "assault_rifle", "mutex": "gold_form", "name": "MP5 정밀 제압형", "desc": "처치 시 정밀 스택(빗나가면 초기화)", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_p90", "kind": "augment", "tier": "gold", "weapon": "assault_rifle", "mutex": "gold_form", "name": "P90 과열탄창", "desc": "연사 지속 시 과열, 최대시 화상", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_mac10", "kind": "augment", "tier": "gold", "weapon": "assault_rifle", "mutex": "gold_form", "name": "MAC10 납탄 분무기", "desc": "초고속 연사, 구르기 시 재장전", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_lucky7", "kind": "augment", "tier": "prism", "weapon": "assault_rifle", "name": "럭키7", "desc": "7번째 탄창마다 공격력 7배 탄", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_bullettime", "kind": "augment", "tier": "prism", "weapon": "assault_rifle", "name": "불릿타임", "desc": "구르기 시 확률로 적 정지 + 무탄 치명타", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "ar_momentum", "kind": "augment", "tier": "prism", "weapon": "assault_rifle", "name": "폭주 기관차", "desc": "이동 지속 시 관성 스택(공/장전)", "dmg_type": DamageTypes.Type.PIERCE},

	# ========== 화염방사기 ==========
	{"id": "ft_vacuum", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "name": "진공 흡기노즐", "desc": "화염에 적을 끌어당김", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_blast", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "name": "압축공기분사", "desc": "화염에 적 넉백", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_reserve", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "name": "전술연료탱크", "desc": "미사용 시 연료 서서히 충전", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_efficient", "kind": "augment", "tier": "silver", "weapon": "flamethrower", "name": "고효율 분사노즐", "desc": "연료 소모 감소(확률 무료)", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_jet", "kind": "augment", "tier": "gold", "weapon": "flamethrower", "mutex": "gold_form", "name": "과압 사출", "desc": "좁고 긴 화염줄기, 피해 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_heart", "kind": "augment", "tier": "gold", "weapon": "flamethrower", "mutex": "gold_form", "name": "지옥의 심장", "desc": "발밑 원형 화염 추가", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_super", "kind": "augment", "tier": "gold", "weapon": "flamethrower", "mutex": "gold_form", "name": "슈퍼차저", "desc": "연료 소모 증가, 피해 대폭 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_chain", "kind": "augment", "tier": "gold", "weapon": "flamethrower", "mutex": "gold_form", "name": "연쇄 연소", "desc": "화염 처치 시 폭발", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_melt", "kind": "augment", "tier": "prism", "weapon": "flamethrower", "name": "고열 용해 장치", "desc": "연속 피격 적 피해 대폭 증가", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_protocol", "kind": "augment", "tier": "prism", "weapon": "flamethrower", "name": "멸화 프로토콜", "desc": "장착 8초 후 피해 2배", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_overload", "kind": "augment", "tier": "prism", "weapon": "flamethrower", "name": "임계 과부화", "desc": "연료 소진 시 대폭발", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "ft_armageddon", "kind": "augment", "tier": "prism", "weapon": "flamethrower", "name": "아마겟돈", "desc": "화염 범위에 불장판 생성", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 레이저 소총(taser) ==========
	{"id": "lz_cool", "kind": "augment", "tier": "silver", "weapon": "taser", "name": "급속냉각 파츠", "desc": "충전 시간 감소", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_gravity", "kind": "augment", "tier": "silver", "weapon": "taser", "name": "중력 광선", "desc": "충전 공격 시 적을 사선으로 끌기", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_mark", "kind": "augment", "tier": "silver", "weapon": "taser", "name": "공명 표식", "desc": "재명중 시 입힌 피해만큼 전격 폭발", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_homing", "kind": "augment", "tier": "silver", "weapon": "taser", "name": "유도 분사", "desc": "공격 시 유도 레이저 추가", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_repeater", "kind": "augment", "tier": "gold", "weapon": "taser", "mutex": "gold_form", "name": "레이저 리피터", "desc": "충전 없이 연사, 충전시간 대폭 감소", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_focus", "kind": "augment", "tier": "gold", "weapon": "taser", "mutex": "gold_form", "name": "집광 렌즈", "desc": "빔 폭 감소, 피해 증가", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_high", "kind": "augment", "tier": "gold", "weapon": "taser", "mutex": "gold_form", "name": "고출력 레이저", "desc": "충전 증가, 충전 피해 대폭 상승", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_push", "kind": "augment", "tier": "gold", "weapon": "taser", "mutex": "gold_form", "name": "반발 레이저", "desc": "충전 공격이 적을 강하게 밀어냄", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_afterimage", "kind": "augment", "tier": "prism", "weapon": "taser", "name": "이온 잔류", "desc": "발사 경로에 잔상 추가 피해", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_plasma", "kind": "augment", "tier": "prism", "weapon": "taser", "name": "플라즈마 폭발", "desc": "충전 공격 끝에서 대폭발", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_trail", "kind": "augment", "tier": "prism", "weapon": "taser", "name": "작열 궤적", "desc": "충전 레이저 경로에 장판", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "lz_split", "kind": "augment", "tier": "prism", "weapon": "taser", "name": "분광 렌즈", "desc": "명중 시 주변으로 작은 레이저", "dmg_type": DamageTypes.Type.ELECTRIC},

	# ========== 유탄발사기 ==========
	{"id": "gl_impact", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "name": "충격 신관", "desc": "즉시 폭발, 투사체 속도 대폭 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_delay", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "name": "지연 신관", "desc": "늦게 터지는 대신 피해 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_belt", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "name": "예비 탄띠", "desc": "자동 탄약 충전", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_fast", "kind": "augment", "tier": "silver", "weapon": "grenade_launcher", "name": "고속급탄 시스템", "desc": "발사/재장전 속도 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_napalm", "kind": "augment", "tier": "gold", "weapon": "grenade_launcher", "mutex": "gold_form", "name": "네이팜 유탄", "desc": "폭발 범위에 화염 지속 피해", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_gravity", "kind": "augment", "tier": "gold", "weapon": "grenade_launcher", "mutex": "gold_form", "name": "중력장 유탄", "desc": "폭발 전 적을 중심으로 끌기", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_thermobaric", "kind": "augment", "tier": "gold", "weapon": "grenade_launcher", "mutex": "gold_form", "name": "열압력 유탄", "desc": "폭발 넉백 강화, 피해 상승", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_cluster_small", "kind": "augment", "tier": "gold", "weapon": "grenade_launcher", "mutex": "gold_form", "name": "고밀도 소형탄", "desc": "장탄 +20, 폭발범위 축소", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_ap", "kind": "augment", "tier": "prism", "weapon": "grenade_launcher", "name": "철갑 직사탄", "desc": "직선 즉시폭발, 범위↓ 피해↑", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_spread", "kind": "augment", "tier": "prism", "weapon": "grenade_launcher", "name": "확산 집속탄", "desc": "발사 시 추가 자탄", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_barrage", "kind": "augment", "tier": "prism", "weapon": "grenade_launcher", "name": "융단 폭격 프로토콜", "desc": "탄약 소진까지 무차별 연사", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "gl_chain", "kind": "augment", "tier": "prism", "weapon": "grenade_launcher", "name": "연쇄 기폭", "desc": "유탄 처치 시 추가 폭발", "dmg_type": DamageTypes.Type.EXPLOSION},

	# ========== 저격총 (임의) ==========
	{"id": "sn_steady", "kind": "augment", "tier": "silver", "weapon": "sniper", "name": "안정 개머리판", "desc": "충전 시간 감소", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_spotter", "kind": "augment", "tier": "silver", "weapon": "sniper", "name": "스팟터", "desc": "조준 중 가까운 적 표식/감속", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_ap", "kind": "augment", "tier": "silver", "weapon": "sniper", "name": "철갑탄", "desc": "관통 +2", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_quick", "kind": "augment", "tier": "silver", "weapon": "sniper", "name": "신속 볼트", "desc": "재장전 속도 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_antimater", "kind": "augment", "tier": "gold", "weapon": "sniper", "mutex": "gold_form", "name": "대물 저격", "desc": "단발 피해 대폭, 장전 더 김", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_semi", "kind": "augment", "tier": "gold", "weapon": "sniper", "mutex": "gold_form", "name": "반자동 저격", "desc": "장탄 3, 충전 짧음, 피해 소폭↓", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_rail", "kind": "augment", "tier": "gold", "weapon": "sniper", "mutex": "gold_form", "name": "레일 저격", "desc": "명중 경로에 잔류 레이저", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_ghost", "kind": "augment", "tier": "gold", "weapon": "sniper", "mutex": "gold_form", "name": "유령탄", "desc": "탄이 약적을 추적", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_execute", "kind": "augment", "tier": "prism", "weapon": "sniper", "name": "처형 조준", "desc": "체력 25% 이하 적 즉사급 피해", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_shockwave", "kind": "augment", "tier": "prism", "weapon": "sniper", "name": "충격파 탄두", "desc": "명중 시 주변 폭발", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_overwatch", "kind": "augment", "tier": "prism", "weapon": "sniper", "name": "오버워치", "desc": "미공격 시 자동 저격 지원", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "sn_pierce_all", "kind": "augment", "tier": "prism", "weapon": "sniper", "name": "관통 궤도", "desc": "관통 무한, 거리당 피해↑", "dmg_type": DamageTypes.Type.PIERCE},

	# ========== 기관총 (임의) ==========
	{"id": "mg_belt", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "name": "연장 탄띠", "desc": "장탄 +20", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_cool", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "name": "냉각 재킷", "desc": "재장전 속도 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_brace", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "name": "견착 자세", "desc": "정지 시 명중/피해 상승", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_tracer", "kind": "augment", "tier": "silver", "weapon": "machine_gun", "name": "예광탄", "desc": "연속 명중 시 치명타 확률↑", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_gatling", "kind": "augment", "tier": "gold", "weapon": "machine_gun", "mutex": "gold_form", "name": "개틀링 전환", "desc": "연사 가속, 이동속도↓", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_suppress", "kind": "augment", "tier": "gold", "weapon": "machine_gun", "mutex": "gold_form", "name": "제압 사격", "desc": "피격 적 감속", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_ap", "kind": "augment", "tier": "gold", "weapon": "machine_gun", "mutex": "gold_form", "name": "철갑 기관총", "desc": "관통 +2, 연사 소폭↓", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_incendiary", "kind": "augment", "tier": "gold", "weapon": "machine_gun", "mutex": "gold_form", "name": "소이 기관총", "desc": "명중 시 화상 도트", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "mg_storm", "kind": "augment", "tier": "prism", "weapon": "machine_gun", "name": "탄막 폭풍", "desc": "탄이 2갈래로 추가 발사", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_overheat", "kind": "augment", "tier": "prism", "weapon": "machine_gun", "name": "과열 방출", "desc": "탄창 소진 시 전방 화염 폭발", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "mg_anchor", "kind": "augment", "tier": "prism", "weapon": "machine_gun", "name": "고정포대", "desc": "구르기 후 3초 무적급 연사 버프", "dmg_type": DamageTypes.Type.PIERCE},
	{"id": "mg_lead", "kind": "augment", "tier": "prism", "weapon": "machine_gun", "name": "납비 세례", "desc": "처치 시 탄약 +3", "dmg_type": DamageTypes.Type.PIERCE},

	# ========== EMP발사기 (임의) ==========
	{"id": "em_fast", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "name": "고속 커패시터", "desc": "발사속도 상승", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_wide", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "name": "광역 코일", "desc": "폭발 범위 증가", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_stun", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "name": "마비 펄스", "desc": "명중 적 경직 강화", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_cell", "kind": "augment", "tier": "silver", "weapon": "emp_launcher", "name": "여분 전지", "desc": "장탄 +3", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_chain", "kind": "augment", "tier": "gold", "weapon": "emp_launcher", "mutex": "gold_form", "name": "연쇄 EMP", "desc": "폭발이 근처 적으로 한번 더 전이", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_orb_slow", "kind": "augment", "tier": "gold", "weapon": "emp_launcher", "mutex": "gold_form", "name": "지연 구체", "desc": "늦게 터지며 피해/범위↑", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_mine", "kind": "augment", "tier": "gold", "weapon": "emp_launcher", "mutex": "gold_form", "name": "EMP 지뢰", "desc": "궤도에 잔류 지뢰 생성", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_focus", "kind": "augment", "tier": "gold", "weapon": "emp_launcher", "mutex": "gold_form", "name": "집속 EMP", "desc": "범위↓ 피해↑", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "em_blackout", "kind": "augment", "tier": "prism", "weapon": "emp_launcher", "name": "블랙아웃", "desc": "폭발 시 광역 경직", "dmg_type": DamageTypes.Type.ELECTRIC},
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


static func get_by_id(id: String) -> Dictionary:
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
	for c in CHOICES:
		if str(c["id"]) == id:
			return c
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
		if weapon_id == "sniper" and (sid == "stat_aspeed" or sid == "stat_ammo"):
			continue
		out.append(sid)
	return out


static func pstat_id(support_id: String, key: String) -> String:
	return "pstat:%s:%s" % [support_id, key]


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


static func icon_path(id: String) -> String:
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
	if id.begins_with("pstat:"):
		var parts := id.split(":")
		if parts.size() >= 3:
			var key := str(parts[2])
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
	var bg := Color(0.12 + float(h % 20) / 120.0, 0.09, 0.1, 1.0)
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(64):
		for x in range(64):
			var px := x
			var py := y
			var in_frame := px >= 4 and px < 60 and py >= 4 and py < 60
			if not in_frame:
				continue
			var edge := px == 4 or px == 59 or py == 4 or py == 59
			if edge:
				img.set_pixel(px, py, accent.darkened(0.25))
				continue
			img.set_pixel(px, py, bg)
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


## kind별 슬롯 라벨. 메타 = 특성1 (augment / passive_augment) 만.
## support_name: passive_augment / pstat 일 때 장비 표시명.
static func slot_label(kind: String, band: String = "silver", support_name: String = "") -> String:
	match kind:
		"augment":
			return "무기 메타"
		"passive_augment":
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
			return "지원 장비"
		"weapon":
			return "무기"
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
			return 0.08
		"prism":
			return 0.12
		_:
			return 0.04


static func support_tier_mul(band: String) -> float:
	match band:
		"gold":
			return 1.35
		"prism":
			return 1.7
		_:
			return 1.0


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
static func _filter_augments(weapon_id: String, tier: String, owned: Dictionary) -> Array[String]:
	var mutexes := _owned_mutex_groups(owned, weapon_id)
	if _has_tier_pick(weapon_id, tier, owned):
		return []
	var fresh: Array[String] = []
	for c in CHOICES:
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


## ctx: weapon_picked, weapon_id, band, trait_taken, band_stat_ids, augments,
##      passives, passive_augments, passive_meta (support -> {completed,trait_taken,stat_picks}),
##      passive_slot_full
static func roll_mixed_offer(ctx: Dictionary, count: int = 3) -> Array[String]:
	var weapon_picked := bool(ctx.get("weapon_picked", false))
	var weapon_id := str(ctx.get("weapon_id", ""))
	var band := str(ctx.get("band", "silver"))
	var trait_taken := bool(ctx.get("trait_taken", false))
	var band_stat_ids: Array = ctx.get("band_stat_ids", [])
	var owned_augments: Dictionary = ctx.get("augments", {})
	var owned_passives: Dictionary = ctx.get("passives", {})
	var owned_passive_augs: Dictionary = ctx.get("passive_augments", {})
	var passive_meta: Dictionary = ctx.get("passive_meta", {})
	var passive_slot_full := bool(ctx.get("passive_slot_full", false))

	if not weapon_picked:
		var weapons: Array[String] = []
		for wid in WeaponCatalog.pickable_ids():
			weapons.append("weapon:%s" % wid)
		weapons.shuffle()
		var wout: Array[String] = []
		for id in weapons:
			if wout.size() >= count:
				break
			wout.append(id)
		return wout

	var guaranteed: Array[String] = []
	var fillers: Array[String] = []

	# --- 무기 트랙: 메타 미선택이면 메타만, 선택 후면 능력치만 ---
	if weapon_id != "" and weapon_id != "pistol":
		if not trait_taken:
			var wmetas := _filter_augments(weapon_id, band, owned_augments)
			if not wmetas.is_empty():
				guaranteed.append(str(wmetas[0]))
				for i in range(1, wmetas.size()):
					fillers.append(str(wmetas[i]))
		elif band_stat_ids.size() < META_STAT_SLOTS:
			for sid in weapon_stat_pool(weapon_id):
				if band_stat_ids.has(sid):
					continue
				fillers.append(sid)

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
		if not s_trait:
			var smetas := _filter_passive_augments_for(sid, sband, owned_passive_augs)
			if smetas.is_empty():
				continue
			# 메타 필요 트랙은 guaranteed에 1장 우선
			guaranteed.append(str(smetas[0]))
			for i in range(1, smetas.size()):
				fillers.append(str(smetas[i]))
		elif s_stats.size() < META_STAT_SLOTS:
			for key in SUPPORT_STAT_KEYS:
				fillers.append(pstat_id(sid, key))

	# 신규 지원 장비
	if not passive_slot_full:
		for c in CHOICES:
			if str(c.get("kind", "")) != "support":
				continue
			var id := str(c["id"])
			if owned_passives.has(id):
				continue
			fillers.append(id)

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
