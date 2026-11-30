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

	# --- 패시브 스탯 (밴드당 최대 3) ---
	{"id": "pstat_support_dmg", "kind": "pstat", "tier": "basic", "name": "지원 화력", "desc": "지원 장비 피해 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "pstat_support_rate", "kind": "pstat", "tier": "basic", "name": "지원 가속", "desc": "지원 장비 쿨다운 감소", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},
	{"id": "pstat_support_area", "kind": "pstat", "tier": "basic", "name": "지원 확장", "desc": "지원 장비 범위 증가", "max_rank": 1, "dmg_type": DamageTypes.Type.NONE},

	# --- 공통 지원 (슬롯 최대 4, 획득 시점 밴드 배율) ---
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

	# ========== 패시브 메타 특성 ==========
	{"id": "pa_overclock", "kind": "passive_augment", "tier": "silver", "name": "과부하 회로", "desc": "지원 피해 +25%", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_coolant", "kind": "passive_augment", "tier": "silver", "name": "냉각 루프", "desc": "지원 쿨다운 -20%", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_wide_net", "kind": "passive_augment", "tier": "silver", "name": "광역 전개", "desc": "지원 범위 +25%", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_logistics", "kind": "passive_augment", "tier": "silver", "name": "보급 네트워크", "desc": "지원 피해 +10%, 쿨다운 -10%", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_twin_link", "kind": "passive_augment", "tier": "gold", "mutex": "pa_gold", "name": "이중 링크", "desc": "지원 피해 +40%, 쿨다운 +10%", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_swarm_mind", "kind": "passive_augment", "tier": "gold", "mutex": "pa_gold", "name": "군집 사고", "desc": "지원 장비 등급 +1 취급", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_heavy_ordnance", "kind": "passive_augment", "tier": "gold", "mutex": "pa_gold", "name": "중포 교범", "desc": "폭발 지원 피해 +50%", "dmg_type": DamageTypes.Type.EXPLOSION},
	{"id": "pa_ion_mesh", "kind": "passive_augment", "tier": "gold", "mutex": "pa_gold", "name": "이온 그물", "desc": "전격 지원 피해 +50%", "dmg_type": DamageTypes.Type.ELECTRIC},
	{"id": "pa_saturation", "kind": "passive_augment", "tier": "prism", "name": "포화 전개", "desc": "지원 피해 +55%", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_cascade", "kind": "passive_augment", "tier": "prism", "name": "연쇄 가속", "desc": "지원 쿨다운 -30%", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_omega_link", "kind": "passive_augment", "tier": "prism", "name": "오메가 링크", "desc": "지원 티어를 한 단계 상향 취급", "dmg_type": DamageTypes.Type.NONE},
	{"id": "pa_war_conductor", "kind": "passive_augment", "tier": "prism", "name": "전쟁 지휘", "desc": "지원 피해 +25%, 쿨다운 -20%", "dmg_type": DamageTypes.Type.NONE},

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


static func icon_path(id: String) -> String:
	if id == "heal_pack":
		var heal_png := "res://assets/icons/augments/sg_lifesteal.png"
		if ResourceLoader.exists(heal_png):
			return heal_png
	var fallback := {
		"pstat_support_dmg": "stat_damage",
		"pstat_support_rate": "stat_aspeed",
		"pstat_support_area": "stat_range",
		"pa_overclock": "auto_turret",
		"pa_coolant": "orbit_laser",
		"pa_wide_net": "emp_shockwave",
		"pa_logistics": "mortar_support",
		"pa_twin_link": "combat_drone",
		"pa_swarm_mind": "auto_mine",
		"pa_heavy_ordnance": "bomb_support",
		"pa_ion_mesh": "tesla_coil",
		"pa_saturation": "explosive_rounds",
		"pa_cascade": "sniper_support",
		"pa_omega_link": "orbit_laser",
		"pa_war_conductor": "auto_turret",
	}
	var look := str(fallback.get(id, id))
	var wid := ""
	if id.begins_with("weapon:"):
		wid = id.substr(7)
	if wid != "":
		var png := "res://assets/icons/%s.png" % wid
		if ResourceLoader.exists(png):
			return png
		var svg := "res://assets/icons/%s.svg" % wid
		if ResourceLoader.exists(svg):
			return svg
		return ""
	var aug := "res://assets/icons/augments/%s.png" % look
	if ResourceLoader.exists(aug):
		return aug
	var aug2 := "res://assets/icons/augments/%s.png" % id
	if ResourceLoader.exists(aug2):
		return aug2
	return ""


static func tier_label(tier: String) -> String:
	match tier:
		"weapon":
			return "무기 선택"
		"basic", "support":
			return "능력치 / 지원"
		"silver":
			return "실버 메타"
		"gold":
			return "골드 메타"
		"prism":
			return "프리즘 메타"
		_:
			return "특성"


static func band_label(band: String) -> String:
	return tier_label(band)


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


static func _has_passive_tier_pick(tier: String, owned: Dictionary) -> bool:
	for id in owned.keys():
		var def := get_by_id(str(id))
		if str(def.get("kind", "")) != "passive_augment":
			continue
		if str(def.get("tier", "")) != tier:
			continue
		return true
	return false


static func _filter_passive_augments(tier: String, owned: Dictionary) -> Array[String]:
	var mutexes: Dictionary = {}
	for oid in owned.keys():
		var odef := get_by_id(str(oid))
		if str(odef.get("kind", "")) != "passive_augment":
			continue
		var og := str(odef.get("mutex", ""))
		if og != "":
			mutexes[og] = true
	if _has_passive_tier_pick(tier, owned):
		return []
	var fresh: Array[String] = []
	for c in CHOICES:
		if str(c.get("kind", "")) != "passive_augment":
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


static func heal_choice_id() -> String:
	return "heal_pack"


## ctx: weapon_picked, weapon_id, band, trait_taken, band_stat_ids, augments,
##      passives, passive_augments, passive_band, passive_trait_taken,
##      passive_band_stat_ids, passive_slot_full
static func roll_mixed_offer(ctx: Dictionary, count: int = 3) -> Array[String]:
	var pool: Array[String] = []
	var weapon_picked := bool(ctx.get("weapon_picked", false))
	var weapon_id := str(ctx.get("weapon_id", ""))
	var band := str(ctx.get("band", "silver"))
	var trait_taken := bool(ctx.get("trait_taken", false))
	var band_stat_ids: Array = ctx.get("band_stat_ids", [])
	var owned_augments: Dictionary = ctx.get("augments", {})
	var owned_passives: Dictionary = ctx.get("passives", {})
	var owned_passive_augs: Dictionary = ctx.get("passive_augments", {})
	var passive_band := str(ctx.get("passive_band", "silver"))
	var passive_trait_taken := bool(ctx.get("passive_trait_taken", false))
	var passive_band_stat_ids: Array = ctx.get("passive_band_stat_ids", [])
	var passive_slot_full := bool(ctx.get("passive_slot_full", false))

	if not weapon_picked:
		for wid in WeaponCatalog.pickable_ids():
			pool.append("weapon:%s" % wid)

	if weapon_picked and weapon_id != "" and weapon_id != "pistol" and not trait_taken:
		for id in _filter_augments(weapon_id, band, owned_augments):
			pool.append(id)

	if band_stat_ids.size() < META_STAT_SLOTS:
		for c in CHOICES:
			if str(c.get("kind", "")) != "stat":
				continue
			var sid := str(c["id"])
			if band_stat_ids.has(sid):
				continue
			pool.append(sid)

	if not passive_trait_taken:
		for id in _filter_passive_augments(passive_band, owned_passive_augs):
			pool.append(id)

	if passive_band_stat_ids.size() < META_STAT_SLOTS:
		for c in CHOICES:
			if str(c.get("kind", "")) != "pstat":
				continue
			var psid := str(c["id"])
			if passive_band_stat_ids.has(psid):
				continue
			pool.append(psid)

	# 지원 장비: 슬롯 여유 시. 메타 진행과 별개, 획득 시점 밴드 배율.
	if not passive_slot_full:
		for c in CHOICES:
			if str(c.get("kind", "")) != "support":
				continue
			var id := str(c["id"])
			if owned_passives.has(id):
				continue
			pool.append(id)

	pool.shuffle()
	var out: Array[String] = []
	for id in pool:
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
