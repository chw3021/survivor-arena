# 무기 / 지원 메타 진행 흐름 (전수)

소스: `scripts/augment_catalog.gd`, `weapon_catalog.gd`, `passive_catalog.gd`

미리보기 이미지: [weapons](meta-progress-flow-weapons.png) / [supports](meta-progress-flow-supports.png) / [all](meta-progress-flow.png)

## 공통 규칙

| 구분 | 규칙 |
|------|------|
| 밴드 | 실버 -> 골드 -> 프리즘 |
| 밴드 구성 | 메타특성 1 + 능력치 3 = 젬 4 |
| 실버 메타 | 무기/지원 **장착 1회 = 실버 메타 젬 자동** (기본 형태). 카탈로그 silver 특성은 런타임 미롤 |
| 골드/프리즘 메타 | 레벨업 카드에서 해당 티어 메타 1택 |
| 능력치 중복 | 같은 밴드 안 동일 능력치 재선택 불가 |
| 티어 승급 후 | 실버에서 고른 능력치 3종만 계속 상승 |
| 능력치 % | 실버 +4% / 골드 +8% / 프리즘 +12% - 동일 키 합산 |
| 무기 골드 메타 | `mutex: gold_form` 무기당 1개 |
| 지원 메타 | 지원별 `*_gold` / `*_prism` mutex |
| 제외 | 낡은 권총(pistol), 각성 `aw_*` |

> 무기와 지원 모두 동일: 첫 장착이 실버 메타 슬롯을 채운다. 그 다음 레벨업부터 능력치 3칸, 이후 골드/프리즘 메타.

## 능력치 풀

### 무기

| id | 이름 | 비고 |
|----|------|------|
| `stat_damage` | 데미지 |  |
| `stat_aspeed` | 공격속도 | 저격총 제외 |
| `stat_ammo` | 장탄수 | 저격총 제외 |
| `stat_reload` | 장전속도 |  |
| `stat_range` | 사거리/범위 |  |
| `stat_crit_dmg` | 치명타 데미지 |  |

### 지원 - 모든 지원 동일

| key | 이름 |
|-----|------|
| `dmg` | 피해 |
| `cd` | 쿨타임 |
| `area` | 범위 |

## 무기별 흐름

### 관통 권총 (`pierce_pistol`)

```mermaid
flowchart TD
  acq_w_pierce_pistol["장착: 관통 권총"] --> silver_meta_w_pierce_pistol
  silver_meta_w_pierce_pistol["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_pierce_pistol
  silver_stats_w_pierce_pistol["실버 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_pierce_pistol
  gold_meta_w_pierce_pistol["골드 메타 1택: 쌍권총 / 대구경탄환 권총 / 속사 리볼버 / 황금총"] --> gold_stats_w_pierce_pistol
  gold_stats_w_pierce_pistol["골드 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_pierce_pistol
  prism_meta_w_pierce_pistol["프리즘 메타 1택: 회피 사격 / 본질보다는 스타일 / 비장의 한발 / 작열 탄환"] --> prism_stats_w_pierce_pistol
  prism_stats_w_pierce_pistol["프리즘 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_pierce_pistol
  done_w_pierce_pistol["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 관통 권총** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**도비탄** (`pp_ricochet`)<br/>명중 시 다른 적으로 튕김 (피해 감소)<br/><br/>**정밀장전** (`pp_precise_load`)<br/>장전 후 첫 공격 치명타<br/><br/>**집중 사격** (`pp_focus_fire`)<br/>동일 적 연속 명중 시 피해 증가<br/><br/>**전술 재장전** (`pp_tactical_reload`)<br/>구르기 쿨 감소, 구르기 시 장전 |
| 골드 | **쌍권총** (`pp_dual`) `[mutex:gold_form]`<br/>탄환이 소범위 폭발로 변경<br/><br/>**대구경탄환 권총** (`pp_magnum`) `[mutex:gold_form]`<br/>장탄 -6, 한 발 피해 대폭 상승<br/><br/>**속사 리볼버** (`pp_revolver`) `[mutex:gold_form]`<br/>탄창 빌 때까지 연사, 공격속도 상승<br/><br/>**황금총** (`pp_golden`) `[mutex:gold_form]`<br/>약한 적/보스를 추적하는 마법탄 |
| 프리즘 | **회피 사격** (`pp_dodge_shot`)<br/>구르기 시 전방 사격<br/><br/>**본질보다는 스타일** (`pp_style`)<br/>구르기 후 다음 공격 확정 치명타<br/><br/>**비장의 한발** (`pp_last_round`)<br/>마지막 탄이 치명타 폭발<br/><br/>**작열 탄환** (`pp_incendiary`)<br/>명중 시 주변 화염 피해 |

### 화염방사기 (`flamethrower`)

```mermaid
flowchart TD
  acq_w_flamethrower["장착: 화염방사기"] --> silver_meta_w_flamethrower
  silver_meta_w_flamethrower["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_flamethrower
  silver_stats_w_flamethrower["실버 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_flamethrower
  gold_meta_w_flamethrower["골드 메타 1택: 과압 사출 / 지옥의 심장 / 슈퍼차저 / 연쇄 연소"] --> gold_stats_w_flamethrower
  gold_stats_w_flamethrower["골드 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_flamethrower
  prism_meta_w_flamethrower["프리즘 메타 1택: 고열 용해 장치 / 멸화 프로토콜 / 임계 과부화 / 아마겟돈"] --> prism_stats_w_flamethrower
  prism_stats_w_flamethrower["프리즘 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_flamethrower
  done_w_flamethrower["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 화염방사기** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**진공 흡기노즐** (`ft_vacuum`)<br/>화염에 적을 끌어당김<br/><br/>**압축공기분사** (`ft_blast`)<br/>화염에 적 넉백<br/><br/>**전술연료탱크** (`ft_reserve`)<br/>미사용 시 연료 서서히 충전<br/><br/>**고효율 분사노즐** (`ft_efficient`)<br/>연료 소모 감소(확률 무료) |
| 골드 | **과압 사출** (`ft_jet`) `[mutex:gold_form]`<br/>좁고 긴 화염줄기, 피해 상승<br/><br/>**지옥의 심장** (`ft_heart`) `[mutex:gold_form]`<br/>발밑 원형 화염 추가<br/><br/>**슈퍼차저** (`ft_super`) `[mutex:gold_form]`<br/>연료 소모 증가, 피해 대폭 상승<br/><br/>**연쇄 연소** (`ft_chain`) `[mutex:gold_form]`<br/>화염 처치 시 폭발 |
| 프리즘 | **고열 용해 장치** (`ft_melt`)<br/>연속 피격 적 피해 대폭 증가<br/><br/>**멸화 프로토콜** (`ft_protocol`)<br/>장착 8초 후 피해 2배<br/><br/>**임계 과부화** (`ft_overload`)<br/>연료 소진 시 대폭발<br/><br/>**아마겟돈** (`ft_armageddon`)<br/>화염 범위에 불장판 생성 |

### 샷건 (`shotgun`)

```mermaid
flowchart TD
  acq_w_shotgun["장착: 샷건"] --> silver_meta_w_shotgun
  silver_meta_w_shotgun["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_shotgun
  silver_stats_w_shotgun["실버 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_shotgun
  gold_meta_w_shotgun["골드 메타 1택: 더블배럴 / 슬러그 샷건 / 자동 샷건 / 진압용 샷건"] --> gold_stats_w_shotgun
  gold_stats_w_shotgun["골드 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_shotgun
  prism_meta_w_shotgun["프리즘 메타 1택: 과도한 반동 / 분리탄 / 소이탄 샷건 / 피의 갈증"] --> prism_stats_w_shotgun
  prism_stats_w_shotgun["프리즘 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_shotgun
  done_w_shotgun["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 샷건** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**폭발 산탄** (`sg_explosive`)<br/>명중 시 소폭발<br/><br/>**습관성 장전** (`sg_auto_reload`)<br/>미공격 중 자동 장전<br/><br/>**파편탄** (`sg_frag`)<br/>피격 적에게 취약 표식<br/><br/>**중탄두** (`sg_heavy`)<br/>탄 크기/피해 상승, 탄수/속도 감소 |
| 골드 | **더블배럴** (`sg_double`) `[mutex:gold_form]`<br/>2발 고정, 피해 대폭 상승<br/><br/>**슬러그 샷건** (`sg_slug`) `[mutex:gold_form]`<br/>단발 고화력, 사거리 증가<br/><br/>**자동 샷건** (`sg_auto`) `[mutex:gold_form]`<br/>연사 + 장탄 +10<br/><br/>**진압용 샷건** (`sg_riot`) `[mutex:gold_form]`<br/>확산 극대, 근거리 피해 증가, 사거리 감소 |
| 프리즘 | **과도한 반동** (`sg_recoil`)<br/>피해 대폭 상승, 발사 시 뒤로 밀림<br/><br/>**분리탄** (`sg_split`)<br/>명중 시 2개로 갈라짐<br/><br/>**소이탄 샷건** (`sg_dragon`)<br/>마지막 탄이 강력한 화염탄<br/><br/>**피의 갈증** (`sg_lifesteal`)<br/>입힌 피해의 1% 회복 |

### 자동화기 (`assault_rifle`)

```mermaid
flowchart TD
  acq_w_assault_rifle["장착: 자동화기"] --> silver_meta_w_assault_rifle
  silver_meta_w_assault_rifle["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_assault_rifle
  silver_stats_w_assault_rifle["실버 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_assault_rifle
  gold_meta_w_assault_rifle["골드 메타 1택: AK 모잠비크 드릴 / MP5 정밀 제압형 / P90 과열탄창 / MAC10 납탄 분무기"] --> gold_stats_w_assault_rifle
  gold_stats_w_assault_rifle["골드 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_assault_rifle
  prism_meta_w_assault_rifle["프리즘 메타 1택: 럭키7 / 불릿타임 / 폭주 기관차"] --> prism_stats_w_assault_rifle
  prism_stats_w_assault_rifle["프리즘 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_assault_rifle
  done_w_assault_rifle["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 자동화기** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**러시안 룰렛** (`ar_roulette`)<br/>장전마다 탄창 수 무작위<br/><br/>**경량화** (`ar_light`)<br/>잔탄이 적을수록 이동속도 증가<br/><br/>**기선제압** (`ar_opening`)<br/>꺼낸 직후 2초 공/이속 증가<br/><br/>**아드레날린 러쉬** (`ar_adrenaline`)<br/>구르기 후 공/이속 상승 |
| 골드 | **AK 모잠비크 드릴** (`ar_ak`) `[mutex:gold_form]`<br/>3점사, 동일 적 3히트 시 폭발<br/><br/>**MP5 정밀 제압형** (`ar_mp5`) `[mutex:gold_form]`<br/>처치 시 정밀 스택(빗나가면 초기화)<br/><br/>**P90 과열탄창** (`ar_p90`) `[mutex:gold_form]`<br/>연사 지속 시 과열, 최대시 화상<br/><br/>**MAC10 납탄 분무기** (`ar_mac10`) `[mutex:gold_form]`<br/>초고속 연사, 구르기 시 재장전 |
| 프리즘 | **럭키7** (`ar_lucky7`)<br/>7번째 탄창마다 공격력 7배 탄<br/><br/>**불릿타임** (`ar_bullettime`)<br/>구르기 시 확률로 적 정지 + 무탄 치명타<br/><br/>**폭주 기관차** (`ar_momentum`)<br/>이동 지속 시 관성 스택(공/장전) |

### 저격총 (`sniper`)

```mermaid
flowchart TD
  acq_w_sniper["장착: 저격총"] --> silver_meta_w_sniper
  silver_meta_w_sniper["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_sniper
  silver_stats_w_sniper["실버 능력치 3칸 / 데미지/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_sniper
  gold_meta_w_sniper["골드 메타 1택: 대물 저격 / 반자동 저격 / 레일 저격 / 유령탄"] --> gold_stats_w_sniper
  gold_stats_w_sniper["골드 능력치 3칸 / 데미지/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_sniper
  prism_meta_w_sniper["프리즘 메타 1택: 처형 조준 / 충격파 탄두 / 오버워치 / 관통 궤도"] --> prism_stats_w_sniper
  prism_stats_w_sniper["프리즘 능력치 3칸 / 데미지/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_sniper
  done_w_sniper["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 저격총** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**안정 개머리판** (`sn_steady`)<br/>충전 시간 감소<br/><br/>**스팟터** (`sn_spotter`)<br/>조준 중 가까운 적 표식/감속<br/><br/>**철갑탄** (`sn_ap`)<br/>관통 +2<br/><br/>**신속 볼트** (`sn_quick`)<br/>재장전 속도 상승 |
| 골드 | **대물 저격** (`sn_antimater`) `[mutex:gold_form]`<br/>단발 피해 대폭, 장전 더 김<br/><br/>**반자동 저격** (`sn_semi`) `[mutex:gold_form]`<br/>장탄 3, 충전 짧음, 피해 소폭↓<br/><br/>**레일 저격** (`sn_rail`) `[mutex:gold_form]`<br/>명중 경로에 잔류 레이저<br/><br/>**유령탄** (`sn_ghost`) `[mutex:gold_form]`<br/>탄이 약적을 추적 |
| 프리즘 | **처형 조준** (`sn_execute`)<br/>체력 25% 이하 적 즉사급 피해<br/><br/>**충격파 탄두** (`sn_shockwave`)<br/>명중 시 주변 폭발<br/><br/>**오버워치** (`sn_overwatch`)<br/>미공격 시 자동 저격 지원<br/><br/>**관통 궤도** (`sn_pierce_all`)<br/>관통 무한, 거리당 피해↑ |

### 기관총 (`machine_gun`)

```mermaid
flowchart TD
  acq_w_machine_gun["장착: 기관총"] --> silver_meta_w_machine_gun
  silver_meta_w_machine_gun["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_machine_gun
  silver_stats_w_machine_gun["실버 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_machine_gun
  gold_meta_w_machine_gun["골드 메타 1택: 개틀링 전환 / 제압 사격 / 철갑 기관총 / 소이 기관총"] --> gold_stats_w_machine_gun
  gold_stats_w_machine_gun["골드 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_machine_gun
  prism_meta_w_machine_gun["프리즘 메타 1택: 탄막 폭풍 / 과열 방출 / 고정포대 / 납비 세례"] --> prism_stats_w_machine_gun
  prism_stats_w_machine_gun["프리즘 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_machine_gun
  done_w_machine_gun["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 기관총** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**연장 탄띠** (`mg_belt`)<br/>장탄 +20<br/><br/>**냉각 재킷** (`mg_cool`)<br/>재장전 속도 상승<br/><br/>**견착 자세** (`mg_brace`)<br/>정지 시 명중/피해 상승<br/><br/>**예광탄** (`mg_tracer`)<br/>연속 명중 시 치명타 확률↑ |
| 골드 | **개틀링 전환** (`mg_gatling`) `[mutex:gold_form]`<br/>연사 가속, 이동속도↓<br/><br/>**제압 사격** (`mg_suppress`) `[mutex:gold_form]`<br/>피격 적 감속<br/><br/>**철갑 기관총** (`mg_ap`) `[mutex:gold_form]`<br/>관통 +2, 연사 소폭↓<br/><br/>**소이 기관총** (`mg_incendiary`) `[mutex:gold_form]`<br/>명중 시 화상 도트 |
| 프리즘 | **탄막 폭풍** (`mg_storm`)<br/>탄이 2갈래로 추가 발사<br/><br/>**과열 방출** (`mg_overheat`)<br/>탄창 소진 시 전방 화염 폭발<br/><br/>**고정포대** (`mg_anchor`)<br/>구르기 후 3초 무적급 연사 버프<br/><br/>**납비 세례** (`mg_lead`)<br/>처치 시 탄약 +3 |

### 레이저 소총 (`taser`)

```mermaid
flowchart TD
  acq_w_taser["장착: 레이저 소총"] --> silver_meta_w_taser
  silver_meta_w_taser["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_taser
  silver_stats_w_taser["실버 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_taser
  gold_meta_w_taser["골드 메타 1택: 레이저 리피터 / 집광 렌즈 / 고출력 레이저 / 반발 레이저"] --> gold_stats_w_taser
  gold_stats_w_taser["골드 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_taser
  prism_meta_w_taser["프리즘 메타 1택: 이온 잔류 / 플라즈마 폭발 / 작열 궤적 / 분광 렌즈"] --> prism_stats_w_taser
  prism_stats_w_taser["프리즘 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_taser
  done_w_taser["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 레이저 소총** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**급속냉각 파츠** (`lz_cool`)<br/>충전 시간 감소<br/><br/>**중력 광선** (`lz_gravity`)<br/>충전 공격 시 적을 사선으로 끌기<br/><br/>**공명 표식** (`lz_mark`)<br/>재명중 시 입힌 피해만큼 전격 폭발<br/><br/>**유도 분사** (`lz_homing`)<br/>공격 시 유도 레이저 추가 |
| 골드 | **레이저 리피터** (`lz_repeater`) `[mutex:gold_form]`<br/>충전 없이 연사, 충전시간 대폭 감소<br/><br/>**집광 렌즈** (`lz_focus`) `[mutex:gold_form]`<br/>빔 폭 감소, 피해 증가<br/><br/>**고출력 레이저** (`lz_high`) `[mutex:gold_form]`<br/>충전 증가, 충전 피해 대폭 상승<br/><br/>**반발 레이저** (`lz_push`) `[mutex:gold_form]`<br/>충전 공격이 적을 강하게 밀어냄 |
| 프리즘 | **이온 잔류** (`lz_afterimage`)<br/>발사 경로에 잔상 추가 피해<br/><br/>**플라즈마 폭발** (`lz_plasma`)<br/>충전 공격 끝에서 대폭발<br/><br/>**작열 궤적** (`lz_trail`)<br/>충전 레이저 경로에 장판<br/><br/>**분광 렌즈** (`lz_split`)<br/>명중 시 주변으로 작은 레이저 |

### EMP발사기 (`emp_launcher`)

```mermaid
flowchart TD
  acq_w_emp_launcher["장착: EMP발사기"] --> silver_meta_w_emp_launcher
  silver_meta_w_emp_launcher["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_emp_launcher
  silver_stats_w_emp_launcher["실버 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_emp_launcher
  gold_meta_w_emp_launcher["골드 메타 1택: 연쇄 EMP / 지연 구체 / EMP 지뢰 / 집속 EMP"] --> gold_stats_w_emp_launcher
  gold_stats_w_emp_launcher["골드 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_emp_launcher
  prism_meta_w_emp_launcher["프리즘 메타 1택: 블랙아웃 / 피드백 루프 / 이온 폭풍 / 과충전"] --> prism_stats_w_emp_launcher
  prism_stats_w_emp_launcher["프리즘 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_emp_launcher
  done_w_emp_launcher["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: EMP발사기** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**고속 커패시터** (`em_fast`)<br/>발사속도 상승<br/><br/>**광역 코일** (`em_wide`)<br/>폭발 범위 증가<br/><br/>**마비 펄스** (`em_stun`)<br/>명중 적 경직 강화<br/><br/>**여분 전지** (`em_cell`)<br/>장탄 +3 |
| 골드 | **연쇄 EMP** (`em_chain`) `[mutex:gold_form]`<br/>폭발이 근처 적으로 한번 더 전이<br/><br/>**지연 구체** (`em_orb_slow`) `[mutex:gold_form]`<br/>늦게 터지며 피해/범위↑<br/><br/>**EMP 지뢰** (`em_mine`) `[mutex:gold_form]`<br/>궤도에 잔류 지뢰 생성<br/><br/>**집속 EMP** (`em_focus`) `[mutex:gold_form]`<br/>범위↓ 피해↑ |
| 프리즘 | **블랙아웃** (`em_blackout`)<br/>폭발 시 광역 경직<br/><br/>**피드백 루프** (`em_feedback`)<br/>처치 시 EMP 재장전 단축<br/><br/>**이온 폭풍** (`em_storm`)<br/>폭발 후 추가 전격 장판<br/><br/>**과충전** (`em_overcharge`)<br/>마지막 탄 EMP 피해 3배 |

### 유탄발사기 (`grenade_launcher`)

```mermaid
flowchart TD
  acq_w_grenade_launcher["장착: 유탄발사기"] --> silver_meta_w_grenade_launcher
  silver_meta_w_grenade_launcher["실버 메타: 기본 형태 자동 채움"] --> silver_stats_w_grenade_launcher
  silver_stats_w_grenade_launcher["실버 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +4% / 서로 다른 3종 고정"] --> gold_meta_w_grenade_launcher
  gold_meta_w_grenade_launcher["골드 메타 1택: 네이팜 유탄 / 중력장 유탄 / 열압력 유탄 / 고밀도 소형탄"] --> gold_stats_w_grenade_launcher
  gold_stats_w_grenade_launcher["골드 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +8% / 실버 3종만 상승"] --> prism_meta_w_grenade_launcher
  prism_meta_w_grenade_launcher["프리즘 메타 1택: 철갑 직사탄 / 확산 집속탄 / 융단 폭격 프로토콜 / 연쇄 기폭"] --> prism_stats_w_grenade_launcher
  prism_stats_w_grenade_launcher["프리즘 능력치 3칸 / 데미지/공속/장탄/장전/사거리/치명 중 3 / +12% / 실버 3종만 상승"] --> done_w_grenade_launcher
  done_w_grenade_launcher["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 유탄발사기** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**충격 신관** (`gl_impact`)<br/>즉시 폭발, 투사체 속도 대폭 상승<br/><br/>**지연 신관** (`gl_delay`)<br/>늦게 터지는 대신 피해 상승<br/><br/>**예비 탄띠** (`gl_belt`)<br/>자동 탄약 충전<br/><br/>**고속급탄 시스템** (`gl_fast`)<br/>발사/재장전 속도 상승 |
| 골드 | **네이팜 유탄** (`gl_napalm`) `[mutex:gold_form]`<br/>폭발 범위에 화염 지속 피해<br/><br/>**중력장 유탄** (`gl_gravity`) `[mutex:gold_form]`<br/>폭발 전 적을 중심으로 끌기<br/><br/>**열압력 유탄** (`gl_thermobaric`) `[mutex:gold_form]`<br/>폭발 넉백 강화, 피해 상승<br/><br/>**고밀도 소형탄** (`gl_cluster_small`) `[mutex:gold_form]`<br/>장탄 +20, 폭발범위 축소 |
| 프리즘 | **철갑 직사탄** (`gl_ap`)<br/>직선 즉시폭발, 범위↓ 피해↑<br/><br/>**확산 집속탄** (`gl_spread`)<br/>발사 시 추가 자탄<br/><br/>**융단 폭격 프로토콜** (`gl_barrage`)<br/>탄약 소진까지 무차별 연사<br/><br/>**연쇄 기폭** (`gl_chain`)<br/>유탄 처치 시 추가 폭발 |

## 지원별 흐름

### 폭격 지원 (`bomb_support`)

```mermaid
flowchart TD
  acq_s_bomb_support["장착: 폭격 지원"] --> silver_meta_s_bomb_support
  silver_meta_s_bomb_support["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_bomb_support
  silver_stats_s_bomb_support["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_bomb_support
  gold_meta_s_bomb_support["골드 메타 1택: 네이팜 / 융단 투하 / 충격 폭격"] --> gold_stats_s_bomb_support
  gold_stats_s_bomb_support["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_bomb_support
  prism_meta_s_bomb_support["프리즘 메타 1택: 종말 투하 / 궤도 폭격 / 정밀 유도"] --> prism_stats_s_bomb_support
  prism_stats_s_bomb_support["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_bomb_support
  done_s_bomb_support["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 폭격 지원** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**쌍투하** (`bs_dual`)<br/>폭격을 한 번 더 떨어뜨린다<br/><br/>**표적 레이저** (`bs_mark`)<br/>탄착 전 십자선이 더 선명하고 피해 보너스<br/><br/>**긴급 폭격** (`bs_fast`)<br/>폭격 쿨이 짧아진다 |
| 골드 | **네이팜** (`bs_napalm`) `[mutex:bs_gold]`<br/>탄착 후 잔화 폭발이 한 번 더<br/><br/>**융단 투하** (`bs_carpet`) `[mutex:bs_gold]`<br/>탄착점 주변에 소형 폭격 3발<br/><br/>**충격 폭격** (`bs_shock`) `[mutex:bs_gold]`<br/>탄착 반경과 넉백 강화 |
| 프리즘 | **종말 투하** (`bs_doomsday`) `[mutex:bs_prism]`<br/>초대형 폭심과 충격파<br/><br/>**궤도 폭격** (`bs_orbit`) `[mutex:bs_prism]`<br/>폭격 피해가 대폭 상승<br/><br/>**정밀 유도** (`bs_precision`) `[mutex:bs_prism]`<br/>쿨 감소와 피해 보너스 |

### 자동 지뢰 (`auto_mine`)

```mermaid
flowchart TD
  acq_s_auto_mine["장착: 자동 지뢰"] --> silver_meta_s_auto_mine
  silver_meta_s_auto_mine["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_auto_mine
  silver_stats_s_auto_mine["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_auto_mine
  gold_meta_s_auto_mine["골드 메타 1택: 집속 지뢰 / 추적 지뢰 / 광역 지뢰"] --> gold_stats_s_auto_mine
  gold_stats_s_auto_mine["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_auto_mine
  prism_meta_s_auto_mine["프리즘 메타 1택: 전술핵 지뢰 / 지뢰 포화 / 함정망"] --> prism_stats_s_auto_mine
  prism_stats_s_auto_mine["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_auto_mine
  done_s_auto_mine["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 자동 지뢰** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**연쇄 기폭** (`am_chain`)<br/>지뢰 폭발 시 주변에 2차 파편 폭발<br/><br/>**미끼 매설** (`am_decoy`)<br/>지뢰를 하나 더 심는다<br/><br/>**급속 매설** (`am_quick`)<br/>지뢰 재사용 대기 감소 |
| 골드 | **집속 지뢰** (`am_cluster`) `[mutex:am_gold]`<br/>폭발이 짧게 3연타로 갈라진다<br/><br/>**추적 지뢰** (`am_seek`) `[mutex:am_gold]`<br/>매설 후 가까운 적 쪽으로 끌어당긴다<br/><br/>**광역 지뢰** (`am_wide`) `[mutex:am_gold]`<br/>폭발 반경이 커진다 |
| 프리즘 | **전술핵 지뢰** (`am_nuke`) `[mutex:am_prism]`<br/>폭발 반경이 크게 커지고 화염 잔광<br/><br/>**지뢰 포화** (`am_barrage`) `[mutex:am_prism]`<br/>폭발 피해가 크게 증가<br/><br/>**함정망** (`am_trapnet`) `[mutex:am_prism]`<br/>매설 개수와 재사용이 강화 |

### 폭발탄약 보급 (`explosive_rounds`)

```mermaid
flowchart TD
  acq_s_explosive_rounds["장착: 폭발탄약 보급"] --> silver_meta_s_explosive_rounds
  silver_meta_s_explosive_rounds["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_explosive_rounds
  silver_stats_s_explosive_rounds["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_explosive_rounds
  gold_meta_s_explosive_rounds["골드 메타 1택: 연발 뇌관 / 충격 폭약 / 고열 탄두"] --> gold_stats_s_explosive_rounds
  gold_stats_s_explosive_rounds["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_explosive_rounds
  prism_meta_s_explosive_rounds["프리즘 메타 1택: 대격변 탄 / 폭염 폭풍 / 고폭 코어"] --> prism_stats_s_explosive_rounds
  prism_stats_s_explosive_rounds["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_explosive_rounds
  done_s_explosive_rounds["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 폭발탄약 보급** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**도비 폭약** (`er_ricochet`)<br/>폭발탄이 근처 적에게 한 번 더 튀김<br/><br/>**작열 궤적** (`er_trail`)<br/>폭발 위치에 잔화 장판<br/><br/>**폭약 보급** (`er_pack`)<br/>폭발탄 발동 주기 단축 |
| 골드 | **연발 뇌관** (`er_burst`) `[mutex:er_gold]`<br/>폭발탄이 짧은 2연폭<br/><br/>**충격 폭약** (`er_shock`) `[mutex:er_gold]`<br/>폭발 시 강한 넉백<br/><br/>**고열 탄두** (`er_heat`) `[mutex:er_gold]`<br/>폭발 피해 증가 |
| 프리즘 | **대격변 탄** (`er_cataclysm`) `[mutex:er_prism]`<br/>폭발 반경과 화염이 대폭 강화<br/><br/>**폭염 폭풍** (`er_storm`) `[mutex:er_prism]`<br/>폭발 범위가 크게 넓어진다<br/><br/>**고폭 코어** (`er_core`) `[mutex:er_prism]`<br/>피해와 쿨 모두 강화 |

### 저격 지원 (`sniper_support`)

```mermaid
flowchart TD
  acq_s_sniper_support["장착: 저격 지원"] --> silver_meta_s_sniper_support
  silver_meta_s_sniper_support["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_sniper_support
  silver_stats_s_sniper_support["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_sniper_support
  gold_meta_s_sniper_support["골드 메타 1택: 지원 연사 / 처형 조준 / 집중 조준"] --> gold_stats_s_sniper_support
  gold_stats_s_sniper_support["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_sniper_support
  prism_meta_s_sniper_support["프리즘 메타 1택: 레일 지원 / 지평선 사격 / 유령 탄도"] --> prism_stats_s_sniper_support
  prism_stats_s_sniper_support["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_sniper_support
  done_s_sniper_support["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 저격 지원** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**표적 마킹** (`ss_mark`)<br/>저격 지원 명중 적에게 추가 표식 피해<br/><br/>**관통 지원** (`ss_pierce`)<br/>지원탄이 적을 관통해 뒤쪽도 타격<br/><br/>**속사 조준** (`ss_cool`)<br/>저격 지원 쿨 감소 |
| 골드 | **지원 연사** (`ss_volley`) `[mutex:ss_gold]`<br/>저격 지원이 2연발<br/><br/>**처형 조준** (`ss_exec`) `[mutex:ss_gold]`<br/>체력 낮은 적에게 추가 피해<br/><br/>**집중 조준** (`ss_focus`) `[mutex:ss_gold]`<br/>지원 피해 증가 |
| 프리즘 | **레일 지원** (`ss_rail`) `[mutex:ss_prism]`<br/>레이저 궤적과 함께 고위력 일격<br/><br/>**지평선 사격** (`ss_horizon`) `[mutex:ss_prism]`<br/>사거리/범위 대폭 증가<br/><br/>**유령 탄도** (`ss_ghost`) `[mutex:ss_prism]`<br/>쿨 감소와 피해 보너스 |

### 자동포탑 (`auto_turret`)

```mermaid
flowchart TD
  acq_s_auto_turret["장착: 자동포탑"] --> silver_meta_s_auto_turret
  silver_meta_s_auto_turret["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_auto_turret
  silver_stats_s_auto_turret["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_auto_turret
  gold_meta_s_auto_turret["골드 메타 1택: 개틀링 / 장갑 파쇄 / 중포탑"] --> gold_stats_s_auto_turret
  gold_stats_s_auto_turret["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_auto_turret
  prism_meta_s_auto_turret["프리즘 메타 1택: 요새 포탑 / 포대 증설 / 공성 포탑"] --> prism_stats_s_auto_turret
  prism_stats_s_auto_turret["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_auto_turret
  done_s_auto_turret["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 자동포탑** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**이중 총열** (`at_twin`)<br/>포탑이 한 번에 두 발을 쏜다<br/><br/>**광역 스캔** (`at_scan`)<br/>포탑이 가장 먼 적도 우선 견제<br/><br/>**급속 배치** (`at_cool`)<br/>포탑 재배치 쿨 감소 |
| 골드 | **개틀링** (`at_gatling`) `[mutex:at_gold]`<br/>포탑 연사가 폭주한다<br/><br/>**장갑 파쇄** (`at_shred`) `[mutex:at_gold]`<br/>명중 시 짧은 약화 폭발을 남긴다<br/><br/>**중포탑** (`at_heavy`) `[mutex:at_gold]`<br/>포탑 피해 증가 |
| 프리즘 | **요새 포탑** (`at_bastion`) `[mutex:at_prism]`<br/>포탑 수명과 화력이 크게 증가<br/><br/>**포대 증설** (`at_battery`) `[mutex:at_prism]`<br/>배치 쿨과 범위 강화<br/><br/>**공성 포탑** (`at_siege`) `[mutex:at_prism]`<br/>포탑 피해 대폭 상승 |

### 궤도 레이저 (`orbit_laser`)

```mermaid
flowchart TD
  acq_s_orbit_laser["장착: 궤도 레이저"] --> silver_meta_s_orbit_laser
  silver_meta_s_orbit_laser["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_orbit_laser
  silver_stats_s_orbit_laser["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_orbit_laser
  gold_meta_s_orbit_laser["골드 메타 1택: 소탕 스윕 / 궤도 랜스 / 작열 궤도"] --> gold_stats_s_orbit_laser
  gold_stats_s_orbit_laser["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_orbit_laser
  prism_meta_s_orbit_laser["프리즘 메타 1택: 태양창 / 헤일로 / 펄스 궤도"] --> prism_stats_s_orbit_laser
  prism_stats_s_orbit_laser["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_orbit_laser
  done_s_orbit_laser["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 궤도 레이저** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**분광 빔** (`ol_split`)<br/>궤도 레이저가 갈라져 추가 타격<br/><br/>**잔광** (`ol_linger`)<br/>빔 경로에 짧은 잔열 피해<br/><br/>**궤도 가속** (`ol_cool`)<br/>궤도 레이저 쿨 감소 |
| 골드 | **소탕 스윕** (`ol_sweep`) `[mutex:ol_gold]`<br/>빔이 호를 그리며 쓸어버린다<br/><br/>**궤도 랜스** (`ol_lance`) `[mutex:ol_gold]`<br/>빔이 더 길고 날카로워진다<br/><br/>**작열 궤도** (`ol_burn`) `[mutex:ol_gold]`<br/>궤도 피해 증가 |
| 프리즘 | **태양창** (`ol_sun`) `[mutex:ol_prism]`<br/>거대한 섬광과 함께 궤도를 불태운다<br/><br/>**헤일로** (`ol_halo`) `[mutex:ol_prism]`<br/>궤도 범위 대폭 증가<br/><br/>**펄스 궤도** (`ol_pulse`) `[mutex:ol_prism]`<br/>쿨과 피해 동시 강화 |

### 전투드론 (`combat_drone`)

```mermaid
flowchart TD
  acq_s_combat_drone["장착: 전투드론"] --> silver_meta_s_combat_drone
  silver_meta_s_combat_drone["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_combat_drone
  silver_stats_s_combat_drone["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_combat_drone
  gold_meta_s_combat_drone["골드 메타 1택: 마이크로 미사일 / 호위 드론 / 증폭 드론"] --> gold_stats_s_combat_drone
  gold_stats_s_combat_drone["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_combat_drone
  prism_meta_s_combat_drone["프리즘 메타 1택: 오버클럭 / 드론 군집 / 습격 드론"] --> prism_stats_s_combat_drone
  prism_stats_s_combat_drone["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_combat_drone
  done_s_combat_drone["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 전투드론** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**이중 사격** (`cd_twin`)<br/>드론이 두 번째 적에게도 사격<br/><br/>**전격 탄두** (`cd_zap`)<br/>명중 시 전격 스플래시<br/><br/>**드론 가속** (`cd_cool`)<br/>드론 사격 주기 단축 |
| 골드 | **마이크로 미사일** (`cd_missile`) `[mutex:cd_gold]`<br/>주기적으로 소형 미사일 폭격<br/><br/>**호위 드론** (`cd_guard`) `[mutex:cd_gold]`<br/>드론이 더 가까이 돌며 연사<br/><br/>**증폭 드론** (`cd_amp`) `[mutex:cd_gold]`<br/>드론 피해 증가 |
| 프리즘 | **오버클럭** (`cd_overclock`) `[mutex:cd_prism]`<br/>드론 사격이 폭주하며 궤적 이펙트 강화<br/><br/>**드론 군집** (`cd_swarm`) `[mutex:cd_prism]`<br/>범위와 연사 강화<br/><br/>**습격 드론** (`cd_raider`) `[mutex:cd_prism]`<br/>드론 피해 대폭 상승 |

### 테슬라코일 (`tesla_coil`)

```mermaid
flowchart TD
  acq_s_tesla_coil["장착: 테슬라코일"] --> silver_meta_s_tesla_coil
  silver_meta_s_tesla_coil["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_tesla_coil
  silver_stats_s_tesla_coil["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_tesla_coil
  gold_meta_s_tesla_coil["골드 메타 1택: 뇌우 펄스 / 과전압 / 광역 코일"] --> gold_stats_s_tesla_coil
  gold_stats_s_tesla_coil["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_tesla_coil
  prism_meta_s_tesla_coil["프리즘 메타 1택: 뇌신 회로 / 초월 아크 / 반응로"] --> prism_stats_s_tesla_coil
  prism_stats_s_tesla_coil["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_tesla_coil
  done_s_tesla_coil["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 테슬라코일** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**분기 전격** (`tc_fork`)<br/>테슬라가 두 번째 적에게 갈라진다<br/><br/>**잔류 전장** (`tc_linger`)<br/>방전 위치에 짧은 전격 장판<br/><br/>**급속 충전** (`tc_cool`)<br/>테슬라 쿨 감소 |
| 골드 | **뇌우 펄스** (`tc_storm`) `[mutex:tc_gold]`<br/>방전마다 주변 번개 난사<br/><br/>**과전압** (`tc_over`) `[mutex:tc_gold]`<br/>방전 피해가 크게 뛰고 섬광<br/><br/>**광역 코일** (`tc_wide`) `[mutex:tc_gold]`<br/>방전 반경 증가 |
| 프리즘 | **뇌신 회로** (`tc_god`) `[mutex:tc_prism]`<br/>초대형 전격 기둥<br/><br/>**초월 아크** (`tc_arc`) `[mutex:tc_prism]`<br/>피해와 범위 동시 강화<br/><br/>**반응로** (`tc_reactor`) `[mutex:tc_prism]`<br/>쿨 감소와 피해 보너스 |

### EMP충격파 (`emp_shockwave`)

```mermaid
flowchart TD
  acq_s_emp_shockwave["장착: EMP충격파"] --> silver_meta_s_emp_shockwave
  silver_meta_s_emp_shockwave["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_emp_shockwave
  silver_stats_s_emp_shockwave["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_emp_shockwave
  gold_meta_s_emp_shockwave["골드 메타 1택: 잔류 방전 / EMP 노바 / 고출력 EMP"] --> gold_stats_s_emp_shockwave
  gold_stats_s_emp_shockwave["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_emp_shockwave
  prism_meta_s_emp_shockwave["프리즘 메타 1택: 블랙아웃 / 펄스 폭풍 / EMP 코어"] --> prism_stats_s_emp_shockwave
  prism_stats_s_emp_shockwave["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_emp_shockwave
  done_s_emp_shockwave["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: EMP충격파** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**연쇄 EMP** (`es_chain`)<br/>EMP가 근처 적에게 한 번 더 튀김<br/><br/>**마비 파동** (`es_stun`)<br/>EMP 적중 적에게 강한 넉백<br/><br/>**급속 EMP** (`es_cool`)<br/>EMP 발동 주기 단축 |
| 골드 | **잔류 방전** (`es_after`) `[mutex:es_gold]`<br/>EMP 후 짧은 2차 파동<br/><br/>**EMP 노바** (`es_nova`) `[mutex:es_gold]`<br/>파동 반경과 이펙트 강화<br/><br/>**고출력 EMP** (`es_amp`) `[mutex:es_gold]`<br/>EMP 피해 증가 |
| 프리즘 | **블랙아웃** (`es_blackout`) `[mutex:es_prism]`<br/>전장을 덮는 초대형 EMP<br/><br/>**펄스 폭풍** (`es_pulse`) `[mutex:es_prism]`<br/>범위와 쿨 강화<br/><br/>**EMP 코어** (`es_core`) `[mutex:es_prism]`<br/>피해 대폭 상승 |

### 박격포 지원 (`mortar_support`)

```mermaid
flowchart TD
  acq_s_mortar_support["장착: 박격포 지원"] --> silver_meta_s_mortar_support
  silver_meta_s_mortar_support["실버 메타: 기본 형태 자동 채움"] --> silver_stats_s_mortar_support
  silver_stats_s_mortar_support["실버 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +4% / 서로 다른 3종 고정"] --> gold_meta_s_mortar_support
  gold_meta_s_mortar_support["골드 메타 1택: 지진 탄착 / 집속 포탄 / 중포탄"] --> gold_stats_s_mortar_support
  gold_stats_s_mortar_support["골드 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +8% / 실버 3종만 상승"] --> prism_meta_s_mortar_support
  prism_meta_s_mortar_support["프리즘 메타 1택: 공성 포격 / 포격 포화 / 정점 포탄"] --> prism_stats_s_mortar_support
  prism_stats_s_mortar_support["프리즘 능력치 3칸 / 피해/쿨타임/범위 3종 - 실버에서 고정 / +12% / 실버 3종만 상승"] --> done_s_mortar_support
  done_s_mortar_support["프리즘 밴드 완료"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기본 형태: 박격포 지원** - 장착 1회로 실버 메타 젬 자동 채움<br/><br/>카탈로그 silver 행은 데이터만 있고 런타임 미제공:<br/><br/>**공중폭발** (`ms_airburst`)<br/>탄착 전 공중에서 한 번 더 터진다<br/><br/>**3연장 포격** (`ms_salvo`)<br/>박격포가 3발로 갈라진다<br/><br/>**속사 포격** (`ms_cool`)<br/>박격포 쿨 감소 |
| 골드 | **지진 탄착** (`ms_quake`) `[mutex:ms_gold]`<br/>탄착 시 넓은 충격파<br/><br/>**집속 포탄** (`ms_cluster`) `[mutex:ms_gold]`<br/>탄착 후 소형 자탄 폭발<br/><br/>**중포탄** (`ms_heavy`) `[mutex:ms_gold]`<br/>박격포 피해 증가 |
| 프리즘 | **공성 포격** (`ms_siege`) `[mutex:ms_prism]`<br/>초대형 낙하와 화염 폭풍<br/><br/>**포격 포화** (`ms_barrage`) `[mutex:ms_prism]`<br/>범위와 쿨 강화<br/><br/>**정점 포탄** (`ms_apex`) `[mutex:ms_prism]`<br/>피해 대폭 상승 |
