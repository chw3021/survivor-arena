# 무기와 지원 장비의 증강 트리

카탈로그 · `scripts/augment_catalog.gd`, `data/weapons.json`, `scripts/passive_catalog.gd`

미리보기 · [주무기](meta-progress-flow-weapons.png) / [지원 장비](meta-progress-flow-supports.png) / [전체](meta-progress-flow.png)

## 공통 규칙

| 구분 | 규칙 |
|------|------|
| 장비 획득 | 장비 카드는 장비만 지급 · 이후 실버 특성을 따로 선택하면 첫 젬이 채워짐 |
| 등급 진행 | 실버 → 골드 → 프리즘 · 등급마다 특성 1개와 능력치 3개로 젬 4칸 완성 |
| 능력치 후보 | 등급마다 장비별 전체 후보에서 다시 추첨 · 같은 능력치도 여러 번 선택 가능 |
| 누적 효과 | 승급 후에도 기존 특성과 능력치 유지 · 같은 능력치의 보너스는 합산 |
| 젬 툴팁 | 같은 장비의 젬 4칸 모두에서 지금까지 얻은 특성 전체와 능력치 합계를 확인 |
| 능력치 단위 | 장탄수는 등급별로 5·10·15발 증가 · 치명 피해는 기본 배율 1.75에 0.25·0.50·0.75를 더해 계산 |
| 특성 피해 | 실버 +10% / 골드 +20% / 프리즘 +35% · 해당 장비에만 합산 |
| 기본 강화량 | 실버 +5% / 골드 +10% / 프리즘 +15% |
| 제외 | 낡은 권총(`pistol`), 각성 `aw_*` |

> 실버에서 공격속도만 세 번 골라도 골드에서 피해량이나 장전속도를 고를 수 있어. 실버에서 얻은 공격속도 보너스는 그대로 남아.

## 주무기 능력치

| ID | 이름 | 비고 |
|----|------|------|
| `stat_damage` | 피해량 |  |
| `stat_aspeed` | 공격속도 | 저격총과 레이저 소총은 조준·충전 속도에 반영 |
| `stat_ammo` | 장탄수 | 저격총 제외 |
| `stat_reload` | 장전속도 |  |
| `stat_range` | 공격범위 |  |
| `stat_crit_dmg` | 치명 피해 |  |

## 지원 장비별 능력치

| 장비 | 후보 | 비고 |
|------|------|------|
| 폭격 지원 | 피해량 · 쿨타임 · 공격범위 |  |
| 자동 지뢰 | 피해량 · 쿨타임 · 공격범위 |  |
| 폭발탄약 보급 | 피해량 · 발동 간격 · 공격범위 | 발동에 필요한 사격 횟수가 등급별로 1·2·3발 줄어들어. 최소 0.65초 간격은 유지되고 1발 미만으로 줄어든 몫은 피해로 바뀌어. |
| 저격 지원 | 피해량 · 쿨타임 · 공격범위 |  |
| 자동포탑 | 피해량 · 쿨타임 · 공격범위 |  |
| 궤도 레이저 | 피해량 · 쿨타임 · 공격범위 |  |
| 전투드론 | 피해량 · 공격범위 | 항상 따라다니는 장비라 쿨타임 카드가 나오지 않아. |
| 테슬라코일 | 피해량 · 쿨타임 · 공격범위 |  |
| EMP충격파 | 피해량 · 발동 간격 · 공격범위 | 발동에 필요한 사격 횟수가 등급별로 1·2·3발 줄어들어. 최소 0.60초 간격은 유지되고 1발 미만으로 줄어든 몫은 피해로 바뀌어. |
| 박격포 지원 | 피해량 · 쿨타임 · 공격범위 |  |

## 주무기별 흐름

### 관통 권총 (`pierce_pistol`)

```mermaid
flowchart TD
  acq_w_pierce_pistol["관통 권총 획득"] --> silver_meta_w_pierce_pistol
  silver_meta_w_pierce_pistol["실버 · 장비 획득 후 특성 1개 선택<br/>일점 돌파 / 도비탄 / 정밀장전 / 집중 사격 / 전술 재장전"] --> silver_stats_w_pierce_pistol
  silver_stats_w_pierce_pistol["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_pierce_pistol
  gold_meta_w_pierce_pistol["골드 · 특성 1개 선택<br/>쌍권총 / 대구경탄환 권총 / 속사 리볼버 / 황금총"] --> gold_stats_w_pierce_pistol
  gold_stats_w_pierce_pistol["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_pierce_pistol
  prism_meta_w_pierce_pistol["프리즘 · 특성 1개 선택<br/>회피 사격 / 본질보다는 스타일 / 비장의 한발 / 작열 탄환"] --> prism_stats_w_pierce_pistol
  prism_stats_w_pierce_pistol["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_pierce_pistol
  done_w_pierce_pistol["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **일점 돌파** (`pp_sun`)<br/>관통 +2, 탄창 2발 감소<br/><br/>**도비탄** (`pp_ricochet`)<br/>명중 시 다른 적으로 튕김 (피해 감소)<br/><br/>**정밀장전** (`pp_precise_load`)<br/>장전 후 첫 공격 치명타<br/><br/>**집중 사격** (`pp_focus_fire`)<br/>동일 적 연속 명중 시 피해 증가<br/><br/>**전술 재장전** (`pp_tactical_reload`)<br/>구르기 쿨 감소, 구르기 시 장전 |
| 골드 | **쌍권총** (`pp_dual`) `[mutex:gold_form]`<br/>명중 지점에 35% 추가 폭발. 작열 탄환과 별도로 발동<br/><br/>**대구경탄환 권총** (`pp_magnum`) `[mutex:gold_form]`<br/>장탄 -6, 한 발 피해 대폭 상승<br/><br/>**속사 리볼버** (`pp_revolver`) `[mutex:gold_form]`<br/>탄창 빌 때까지 연사, 공격속도 상승<br/><br/>**황금총** (`pp_golden`) `[mutex:gold_form]`<br/>집은 적을 사거리 없이 끝까지 추적 |
| 프리즘 | **회피 사격** (`pp_dodge_shot`)<br/>구르기 시 전방 사격<br/><br/>**본질보다는 스타일** (`pp_style`)<br/>구르기 후 다음 공격 확정 치명타<br/><br/>**비장의 한발** (`pp_last_round`)<br/>마지막 탄이 치명타 폭발<br/><br/>**작열 탄환** (`pp_incendiary`)<br/>명중 지점 주변에 35% 화염 피해 |

### 화염방사기 (`flamethrower`)

```mermaid
flowchart TD
  acq_w_flamethrower["화염방사기 획득"] --> silver_meta_w_flamethrower
  silver_meta_w_flamethrower["실버 · 장비 획득 후 특성 1개 선택<br/>붉은 숨결 / 진공 흡기노즐 / 압축공기분사 / 전술연료탱크 / 고효율 분사노즐"] --> silver_stats_w_flamethrower
  silver_stats_w_flamethrower["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_flamethrower
  gold_meta_w_flamethrower["골드 · 특성 1개 선택<br/>과압 사출 / 지옥의 심장 / 슈퍼차저 / 연쇄 연소"] --> gold_stats_w_flamethrower
  gold_stats_w_flamethrower["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_flamethrower
  prism_meta_w_flamethrower["프리즘 · 특성 1개 선택<br/>고열 용해 장치 / 멸화 프로토콜 / 임계 과부화 / 아마겟돈"] --> prism_stats_w_flamethrower
  prism_stats_w_flamethrower["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_flamethrower
  done_w_flamethrower["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **붉은 숨결** (`ft_sun`)<br/>체력이 절반 이하면 피해 +45%<br/><br/>**진공 흡기노즐** (`ft_vacuum`)<br/>화염에 적을 끌어당김<br/><br/>**압축공기분사** (`ft_blast`)<br/>화염에 적 넉백<br/><br/>**전술연료탱크** (`ft_reserve`)<br/>미사용 시 연료 서서히 충전<br/><br/>**고효율 분사노즐** (`ft_efficient`)<br/>35% 확률로 연료를 쓰지 않는다. 슈퍼차저에도 적용 |
| 골드 | **과압 사출** (`ft_jet`) `[mutex:gold_form]`<br/>좁고 긴 화염줄기, 피해 상승<br/><br/>**지옥의 심장** (`ft_heart`) `[mutex:gold_form]`<br/>발밑 원형 화염 추가<br/><br/>**슈퍼차저** (`ft_super`) `[mutex:gold_form]`<br/>연료 2 소모, 피해 +70%<br/><br/>**연쇄 연소** (`ft_chain`) `[mutex:gold_form]`<br/>화염 처치 시 폭발 |
| 프리즘 | **고열 용해 장치** (`ft_melt`)<br/>같은 적에게 화염방사기 적중 시 피해 +8%씩, 최대 8중첩. 무기 교체 시 초기화<br/><br/>**멸화 프로토콜** (`ft_protocol`)<br/>장착 8초 후 피해 2배<br/><br/>**임계 과부화** (`ft_overload`)<br/>연료 소진 시 대폭발<br/><br/>**아마겟돈** (`ft_armageddon`)<br/>화염 범위에 불장판 생성 |

### 샷건 (`shotgun`)

```mermaid
flowchart TD
  acq_w_shotgun["샷건 획득"] --> silver_meta_w_shotgun
  silver_meta_w_shotgun["실버 · 장비 획득 후 특성 1개 선택<br/>좁은 길 / 폭발 산탄 / 습관성 장전 / 파편탄 / 중탄두"] --> silver_stats_w_shotgun
  silver_stats_w_shotgun["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_shotgun
  gold_meta_w_shotgun["골드 · 특성 1개 선택<br/>더블배럴 / 슬러그 샷건 / 자동 샷건 / 진압용 샷건"] --> gold_stats_w_shotgun
  gold_stats_w_shotgun["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_shotgun
  prism_meta_w_shotgun["프리즘 · 특성 1개 선택<br/>과도한 반동 / 분리탄 / 소이탄 샷건 / 피의 갈증"] --> prism_stats_w_shotgun
  prism_stats_w_shotgun["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_shotgun
  done_w_shotgun["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **좁은 길** (`sg_sun`)<br/>산탄 퍼짐 40% 감소, 피해 +15%<br/><br/>**폭발 산탄** (`sg_explosive`)<br/>명중 시 소폭발<br/><br/>**습관성 장전** (`sg_auto_reload`)<br/>미공격 중 자동 장전<br/><br/>**파편탄** (`sg_frag`)<br/>피격 적에게 취약 표식<br/><br/>**중탄두** (`sg_heavy`)<br/>탄 크기/피해 상승, 탄수/속도 감소 |
| 골드 | **더블배럴** (`sg_double`) `[mutex:gold_form]`<br/>탄창 2발, 좁게 모인 산탄 2개를 각각 3.6배 피해로 발사<br/><br/>**슬러그 샷건** (`sg_slug`) `[mutex:gold_form]`<br/>단일 관통탄, 피해 3배, 사거리 +35%<br/><br/>**자동 샷건** (`sg_auto`) `[mutex:gold_form]`<br/>연사 + 장탄 +10<br/><br/>**진압용 샷건** (`sg_riot`) `[mutex:gold_form]`<br/>산탄 +4, 확산 증가, 피해 +5%, 근접 직격 피해 추가 +25%, 사거리 -30% |
| 프리즘 | **과도한 반동** (`sg_recoil`)<br/>피해 대폭 상승, 발사 시 뒤로 밀림<br/><br/>**분리탄** (`sg_split`)<br/>명중 시 2개로 갈라짐<br/><br/>**소이탄 샷건** (`sg_dragon`)<br/>마지막 탄이 강력한 화염탄<br/><br/>**피의 갈증** (`sg_lifesteal`)<br/>입힌 피해의 1% 회복 |

### 자동화기 (`assault_rifle`)

```mermaid
flowchart TD
  acq_w_assault_rifle["자동화기 획득"] --> silver_meta_w_assault_rifle
  silver_meta_w_assault_rifle["실버 · 장비 획득 후 특성 1개 선택<br/>기동 사격 / 러시안 룰렛 / 경량화 / 기선제압 / 아드레날린 러쉬"] --> silver_stats_w_assault_rifle
  silver_stats_w_assault_rifle["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_assault_rifle
  gold_meta_w_assault_rifle["골드 · 특성 1개 선택<br/>AK 모잠비크 드릴 / MP5 정밀 제압형 / P90 과열탄창 / MAC10 납탄 분무기"] --> gold_stats_w_assault_rifle
  gold_stats_w_assault_rifle["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_assault_rifle
  prism_meta_w_assault_rifle["프리즘 · 특성 1개 선택<br/>럭키7 / 불릿타임 / 폭주 기관차"] --> prism_stats_w_assault_rifle
  prism_stats_w_assault_rifle["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_assault_rifle
  done_w_assault_rifle["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **기동 사격** (`ar_sun`)<br/>이동 중 연사 속도 +25%<br/><br/>**러시안 룰렛** (`ar_roulette`)<br/>장전마다 탄창 수 무작위<br/><br/>**경량화** (`ar_light`)<br/>잔탄이 적을수록 이동속도 증가<br/><br/>**기선제압** (`ar_opening`)<br/>꺼낸 직후 2초 공/이속 증가<br/><br/>**아드레날린 러쉬** (`ar_adrenaline`)<br/>구르기 후 공/이속 상승 |
| 골드 | **AK 모잠비크 드릴** (`ar_ak`) `[mutex:gold_form]`<br/>3점사, 동일 적 3히트 시 폭발<br/><br/>**MP5 정밀 제압형** (`ar_mp5`) `[mutex:gold_form]`<br/>피해 +15%. 처치당 피해 +2% (최대 50중첩), 빗나가면 초기화<br/><br/>**P90 과열탄창** (`ar_p90`) `[mutex:gold_form]`<br/>연사 지속 시 과열, 최대시 화상<br/><br/>**MAC10 납탄 분무기** (`ar_mac10`) `[mutex:gold_form]`<br/>연사 강화, 재장전 시간 -15%, 구르기 시 재장전 |
| 프리즘 | **럭키7** (`ar_lucky7`)<br/>7번째 탄창마다 공격력 7배 탄<br/><br/>**불릿타임** (`ar_bullettime`)<br/>구르기 시 확률로 적 정지 + 무탄 치명타<br/><br/>**폭주 기관차** (`ar_momentum`)<br/>이동 지속 시 관성 스택(공/장전) |

### 저격총 (`sniper`)

```mermaid
flowchart TD
  acq_w_sniper["저격총 획득"] --> silver_meta_w_sniper
  silver_meta_w_sniper["실버 · 장비 획득 후 특성 1개 선택<br/>첫 빛 / 안정 개머리판 / 스팟터 / 철갑탄 / 신속 볼트"] --> silver_stats_w_sniper
  silver_stats_w_sniper["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_sniper
  gold_meta_w_sniper["골드 · 특성 1개 선택<br/>대물 저격 / 반자동 저격 / 레일 저격 / 유령탄"] --> gold_stats_w_sniper
  gold_stats_w_sniper["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_sniper
  prism_meta_w_sniper["프리즘 · 특성 1개 선택<br/>처형 조준 / 충격파 탄두 / 오버워치 / 관통 궤도"] --> prism_stats_w_sniper
  prism_stats_w_sniper["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_sniper
  done_w_sniper["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **첫 빛** (`sn_sun`)<br/>탄창 첫 사격 피해 +35%<br/><br/>**안정 개머리판** (`sn_steady`)<br/>충전 시간 감소<br/><br/>**스팟터** (`sn_spotter`)<br/>조준 중 가까운 적 표식/감속<br/><br/>**철갑탄** (`sn_ap`)<br/>관통 +2<br/><br/>**신속 볼트** (`sn_quick`)<br/>재장전 속도 상승 |
| 골드 | **대물 저격** (`sn_antimater`) `[mutex:gold_form]`<br/>단발 피해가 크게 오르고, 조준과 장전이 조금 길어진다<br/><br/>**반자동 저격** (`sn_semi`) `[mutex:gold_form]`<br/>장탄 4, 조준이 짧다<br/><br/>**레일 저격** (`sn_rail`) `[mutex:gold_form]`<br/>피해가 오르고, 명중 궤도의 적을 같이 벤다<br/><br/>**유령탄** (`sn_ghost`) `[mutex:gold_form]`<br/>약한 적을 강하게 추적하고, 명중 후 잔상이 한 번 더 때린다 |
| 프리즘 | **처형 조준** (`sn_execute`)<br/>체력 40% 이하 적에게 피해 4배<br/><br/>**충격파 탄두** (`sn_shockwave`)<br/>명중할 때마다 주변에 40% 피해를 주는 충격파<br/><br/>**오버워치** (`sn_overwatch`)<br/>장전 중이거나 사격을 멈추면 자동 저격<br/><br/>**관통 궤도** (`sn_pierce_all`)<br/>관통 무한. 멀수록 피해 증가, 가까울수록 치명타율 증가 |

### 기관총 (`machine_gun`)

```mermaid
flowchart TD
  acq_w_machine_gun["기관총 획득"] --> silver_meta_w_machine_gun
  silver_meta_w_machine_gun["실버 · 장비 획득 후 특성 1개 선택<br/>예비 탄띠 / 연장 탄띠 / 냉각 재킷 / 견착 자세 / 예광탄"] --> silver_stats_w_machine_gun
  silver_stats_w_machine_gun["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_machine_gun
  gold_meta_w_machine_gun["골드 · 특성 1개 선택<br/>개틀링 전환 / 제압 사격 / 철갑 기관총 / 소이 기관총"] --> gold_stats_w_machine_gun
  gold_stats_w_machine_gun["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_machine_gun
  prism_meta_w_machine_gun["프리즘 · 특성 1개 선택<br/>탄막 폭풍 / 과열 방출 / 고정포대 / 납비 세례"] --> prism_stats_w_machine_gun
  prism_stats_w_machine_gun["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_machine_gun
  done_w_machine_gun["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **예비 탄띠** (`mg_sun`)<br/>탄창 +35발, 재장전 시간 +10%<br/><br/>**연장 탄띠** (`mg_belt`)<br/>장탄 +20<br/><br/>**냉각 재킷** (`mg_cool`)<br/>재장전 속도 상승<br/><br/>**견착 자세** (`mg_brace`)<br/>정지 시 명중/피해 상승<br/><br/>**예광탄** (`mg_tracer`)<br/>연속 명중 시 치명타 확률 증가 |
| 골드 | **개틀링 전환** (`mg_gatling`) `[mutex:gold_form]`<br/>연사 가속, 이동속도 감소<br/><br/>**제압 사격** (`mg_suppress`) `[mutex:gold_form]`<br/>피격 적 감속<br/><br/>**철갑 기관총** (`mg_ap`) `[mutex:gold_form]`<br/>관통 +2, 연사 소폭 감소<br/><br/>**소이 기관총** (`mg_incendiary`) `[mutex:gold_form]`<br/>명중 시 화상 도트 |
| 프리즘 | **탄막 폭풍** (`mg_storm`)<br/>주 탄환 양옆으로 각각 35% 피해의 탄환을 추가 발사<br/><br/>**과열 방출** (`mg_overheat`)<br/>12발마다 전방에 450% 화염 피해. 마지막 탄은 대신 사방에 900% 폭발 피해<br/><br/>**고정포대** (`mg_anchor`)<br/>구르기 후 3초간 연사 속도 +65%, 이동 속도 +25%<br/><br/>**납비 세례** (`mg_lead`)<br/>처치 시 탄약 +3 |

### 레이저 소총 (`taser`)

```mermaid
flowchart TD
  acq_w_taser["레이저 소총 획득"] --> silver_meta_w_taser
  silver_meta_w_taser["실버 · 장비 획득 후 특성 1개 선택<br/>섬광 / 급속냉각 파츠 / 중력 광선 / 공명 표식 / 유도 분사"] --> silver_stats_w_taser
  silver_stats_w_taser["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_taser
  gold_meta_w_taser["골드 · 특성 1개 선택<br/>레이저 리피터 / 집광 렌즈 / 고출력 레이저 / 반발 레이저"] --> gold_stats_w_taser
  gold_stats_w_taser["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_taser
  prism_meta_w_taser["프리즘 · 특성 1개 선택<br/>이온 잔류 / 플라즈마 폭발 / 작열 궤적 / 분광 렌즈"] --> prism_stats_w_taser
  prism_stats_w_taser["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_taser
  done_w_taser["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **섬광** (`lz_sun`)<br/>충전 시간 -25%, 피해 -10%. 리피터는 대신 3발마다 충전탄<br/><br/>**급속냉각 파츠** (`lz_cool`)<br/>충전 시간 -30%. 리피터는 3발마다 충전탄<br/><br/>**중력 광선** (`lz_gravity`)<br/>충전 공격 시 적을 사선으로 끌기<br/><br/>**공명 표식** (`lz_mark`)<br/>재명중 시 전격 폭발. 한 발에 적마다 한 번씩 피해<br/><br/>**유도 분사** (`lz_homing`)<br/>공격 시 유도 레이저 추가 |
| 골드 | **레이저 리피터** (`lz_repeater`) `[mutex:gold_form]`<br/>즉시 연사, 4발마다 충전탄. 급속냉각 파츠나 섬광 장착 시 3발마다 발동<br/><br/>**집광 렌즈** (`lz_focus`) `[mutex:gold_form]`<br/>빔 폭 감소, 피해 증가<br/><br/>**고출력 레이저** (`lz_high`) `[mutex:gold_form]`<br/>충전 증가, 충전 피해 대폭 상승<br/><br/>**반발 레이저** (`lz_push`) `[mutex:gold_form]`<br/>충전 공격이 적을 강하게 밀어냄 |
| 프리즘 | **이온 잔류** (`lz_afterimage`)<br/>발사 경로에 잔상 추가 피해<br/><br/>**플라즈마 폭발** (`lz_plasma`)<br/>충전 공격 끝에서 대폭발<br/><br/>**작열 궤적** (`lz_trail`)<br/>충전 레이저 경로에 장판<br/><br/>**분광 렌즈** (`lz_split`)<br/>명중 시 주변에 35% 피해의 레이저. 한 발에 적마다 한 번씩 피해 |

### EMP발사기 (`emp_launcher`)

```mermaid
flowchart TD
  acq_w_emp_launcher["EMP발사기 획득"] --> silver_meta_w_emp_launcher
  silver_meta_w_emp_launcher["실버 · 장비 획득 후 특성 1개 선택<br/>자기 가속 / 고속 커패시터 / 광역 코일 / 마비 펄스 / 여분 전지"] --> silver_stats_w_emp_launcher
  silver_stats_w_emp_launcher["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_emp_launcher
  gold_meta_w_emp_launcher["골드 · 특성 1개 선택<br/>연쇄 EMP / 지연 구체 / EMP 지뢰 / 집속 EMP"] --> gold_stats_w_emp_launcher
  gold_stats_w_emp_launcher["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_emp_launcher
  prism_meta_w_emp_launcher["프리즘 · 특성 1개 선택<br/>블랙아웃 / 피드백 루프 / 이온 폭풍 / 과충전"] --> prism_stats_w_emp_launcher
  prism_stats_w_emp_launcher["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_emp_launcher
  done_w_emp_launcher["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **자기 가속** (`em_sun`)<br/>탄속 +45%, 피해 +10%<br/><br/>**고속 커패시터** (`em_fast`)<br/>발사속도 상승<br/><br/>**광역 코일** (`em_wide`)<br/>폭발 범위 증가<br/><br/>**마비 펄스** (`em_stun`)<br/>폭발 범위 내 적을 0.7초 경직. 블랙아웃과 함께 쓰면 1.85초<br/><br/>**여분 전지** (`em_cell`)<br/>장탄 +3 |
| 골드 | **연쇄 EMP** (`em_chain`) `[mutex:gold_form]`<br/>폭발이 근처 적으로 한번 더 전이<br/><br/>**지연 구체** (`em_orb_slow`) `[mutex:gold_form]`<br/>첫 충돌 지점에서 0.45초 후 폭발. 피해 +35%, 반경 +45%<br/><br/>**EMP 지뢰** (`em_mine`) `[mutex:gold_form]`<br/>궤도에 잔류 지뢰 생성<br/><br/>**집속 EMP** (`em_focus`) `[mutex:gold_form]`<br/>범위 감소, 피해 증가 |
| 프리즘 | **블랙아웃** (`em_blackout`)<br/>폭발 반경의 135% 범위에 1.15초 경직. 마비 펄스와 함께 쓰면 1.85초<br/><br/>**피드백 루프** (`em_feedback`)<br/>처치 시 EMP 재장전 단축<br/><br/>**이온 폭풍** (`em_storm`)<br/>폭발 후 추가 전격 장판<br/><br/>**과충전** (`em_overcharge`)<br/>마지막 탄 EMP 피해 3배 |

### 유탄발사기 (`grenade_launcher`)

```mermaid
flowchart TD
  acq_w_grenade_launcher["유탄발사기 획득"] --> silver_meta_w_grenade_launcher
  silver_meta_w_grenade_launcher["실버 · 장비 획득 후 특성 1개 선택<br/>열풍 / 충격 신관 / 지연 신관 / 예비 탄띠 / 고속급탄 시스템"] --> silver_stats_w_grenade_launcher
  silver_stats_w_grenade_launcher["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> gold_meta_w_grenade_launcher
  gold_meta_w_grenade_launcher["골드 · 특성 1개 선택<br/>네이팜 유탄 / 중력장 유탄 / 열압력 유탄 / 고밀도 소형탄"] --> gold_stats_w_grenade_launcher
  gold_stats_w_grenade_launcher["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> prism_meta_w_grenade_launcher
  prism_meta_w_grenade_launcher["프리즘 · 특성 1개 선택<br/>철갑 직사탄 / 확산 집속탄 / 융단 폭격 프로토콜 / 연쇄 기폭"] --> prism_stats_w_grenade_launcher
  prism_stats_w_grenade_launcher["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격속도 · 장탄수 · 장전속도 · 공격범위 · 치명 피해"] --> done_w_grenade_launcher
  done_w_grenade_launcher["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **열풍** (`gl_sun`)<br/>폭발 범위 +30%, 탄창 1발 감소<br/><br/>**충격 신관** (`gl_impact`)<br/>즉시 폭발, 투사체 속도 대폭 상승<br/><br/>**지연 신관** (`gl_delay`)<br/>커서 지점에 늦게 착탄하고 피해가 오른다<br/><br/>**예비 탄띠** (`gl_belt`)<br/>자동 탄약 충전<br/><br/>**고속급탄 시스템** (`gl_fast`)<br/>발사/재장전 속도 상승 |
| 골드 | **네이팜 유탄** (`gl_napalm`) `[mutex:gold_form]`<br/>폭발 범위에 화염 지속 피해<br/><br/>**중력장 유탄** (`gl_gravity`) `[mutex:gold_form]`<br/>폭발 전 적을 중심으로 끌기<br/><br/>**열압력 유탄** (`gl_thermobaric`) `[mutex:gold_form]`<br/>폭발 넉백 강화, 피해 상승<br/><br/>**고밀도 소형탄** (`gl_cluster_small`) `[mutex:gold_form]`<br/>장탄 +20, 폭발범위 축소 |
| 프리즘 | **철갑 직사탄** (`gl_ap`)<br/>직선 즉시폭발, 반경 -20%, 피해 +45%<br/><br/>**확산 집속탄** (`gl_spread`)<br/>발사 시 추가 자탄<br/><br/>**융단 폭격 프로토콜** (`gl_barrage`)<br/>탄약 소진까지 무차별 연사<br/><br/>**연쇄 기폭** (`gl_chain`)<br/>유탄으로 적을 처치하면 그 자리에서 80% 피해로 한 번 더 폭발 |


## 지원 장비별 흐름

### 폭격 지원 (`bomb_support`)

```mermaid
flowchart TD
  acq_s_bomb_support["폭격 지원 획득"] --> silver_meta_s_bomb_support
  silver_meta_s_bomb_support["실버 · 장비 획득 후 특성 1개 선택<br/>쌍투하 / 유도 표식 / 파편 폭격"] --> silver_stats_s_bomb_support
  silver_stats_s_bomb_support["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> gold_meta_s_bomb_support
  gold_meta_s_bomb_support["골드 · 특성 1개 선택<br/>네이팜 / 융단 투하 / 충격 폭격"] --> gold_stats_s_bomb_support
  gold_stats_s_bomb_support["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> prism_meta_s_bomb_support
  prism_meta_s_bomb_support["프리즘 · 특성 1개 선택<br/>종말 투하 / 고리 폭격 / 핀포인트"] --> prism_stats_s_bomb_support
  prism_stats_s_bomb_support["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> done_s_bomb_support
  done_s_bomb_support["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **쌍투하** (`bs_dual`)<br/>폭격을 한 번 더 떨어뜨린다<br/><br/>**유도 표식** (`bs_mark`)<br/>가장 가까운 적을 추적. 핀포인트가 빗나가면 대신 유도<br/><br/>**파편 폭격** (`bs_fast`)<br/>폭격 직전 착탄점 주변에 십자형 파편 폭발 |
| 골드 | **네이팜** (`bs_napalm`) `[mutex:bs_gold]`<br/>탄착 후 잔화 폭발이 한 번 더<br/><br/>**융단 투하** (`bs_carpet`) `[mutex:bs_gold]`<br/>탄착점 주변에 소형 폭격 3발<br/><br/>**충격 폭격** (`bs_shock`) `[mutex:bs_gold]`<br/>탄착 시 적을 강하게 밀어낸다 |
| 프리즘 | **종말 투하** (`bs_doomsday`) `[mutex:bs_prism]`<br/>초대형 폭심과 충격파<br/><br/>**고리 폭격** (`bs_orbit`) `[mutex:bs_prism]`<br/>착탄 뒤 고리 모양으로 잔해가 터진다<br/><br/>**핀포인트** (`bs_precision`) `[mutex:bs_prism]`<br/>조준선의 적에게 정밀 폭격 후 소형 폭탄을 추가 투하 |

### 자동 지뢰 (`auto_mine`)

```mermaid
flowchart TD
  acq_s_auto_mine["자동 지뢰 획득"] --> silver_meta_s_auto_mine
  silver_meta_s_auto_mine["실버 · 장비 획득 후 특성 1개 선택<br/>연쇄 기폭 / 미끼 매설 / 연막 매설"] --> silver_stats_s_auto_mine
  silver_stats_s_auto_mine["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> gold_meta_s_auto_mine
  gold_meta_s_auto_mine["골드 · 특성 1개 선택<br/>집속 지뢰 / 추적 지뢰 / 도약 지뢰"] --> gold_stats_s_auto_mine
  gold_stats_s_auto_mine["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> prism_meta_s_auto_mine
  prism_meta_s_auto_mine["프리즘 · 특성 1개 선택<br/>전술핵 지뢰 / 섬광 지뢰 / 함정망"] --> prism_stats_s_auto_mine
  prism_stats_s_auto_mine["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> done_s_auto_mine
  done_s_auto_mine["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **연쇄 기폭** (`am_chain`)<br/>지뢰 폭발 시 주변에 2차 파편 폭발<br/><br/>**미끼 매설** (`am_decoy`)<br/>지뢰를 하나 더 심는다<br/><br/>**연막 매설** (`am_quick`)<br/>매설 순간 주변 적을 둔화시킨다 |
| 골드 | **집속 지뢰** (`am_cluster`) `[mutex:am_gold]`<br/>폭발이 짧게 3연타로 갈라진다<br/><br/>**추적 지뢰** (`am_seek`) `[mutex:am_gold]`<br/>폭발 직전에 주변 적을 지뢰 중심으로 끌어당긴다<br/><br/>**도약 지뢰** (`am_wide`) `[mutex:am_gold]`<br/>설치할 때 가까운 적 쪽으로 지뢰가 도약한다 |
| 프리즘 | **전술핵 지뢰** (`am_nuke`) `[mutex:am_prism]`<br/>폭발 반경이 크게 커지고 화염 잔광<br/><br/>**섬광 지뢰** (`am_barrage`) `[mutex:am_prism]`<br/>적을 둔화시키고 더 넓은 범위에 2차 폭발<br/><br/>**함정망** (`am_trapnet`) `[mutex:am_prism]`<br/>전방 양쪽에 소형 지뢰를 하나씩 추가 설치 |

### 폭발탄약 보급 (`explosive_rounds`)

```mermaid
flowchart TD
  acq_s_explosive_rounds["폭발탄약 보급 획득"] --> silver_meta_s_explosive_rounds
  silver_meta_s_explosive_rounds["실버 · 장비 획득 후 특성 1개 선택<br/>도비 폭약 / 작열 궤적 / 연속 뇌관"] --> silver_stats_s_explosive_rounds
  silver_stats_s_explosive_rounds["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 발동 간격 · 공격범위"] --> gold_meta_s_explosive_rounds
  gold_meta_s_explosive_rounds["골드 · 특성 1개 선택<br/>연발 뇌관 / 충격 폭약 / 고열 탄두"] --> gold_stats_s_explosive_rounds
  gold_stats_s_explosive_rounds["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 발동 간격 · 공격범위"] --> prism_meta_s_explosive_rounds
  prism_meta_s_explosive_rounds["프리즘 · 특성 1개 선택<br/>대격변 탄 / 폭염 폭풍 / 공명 코어"] --> prism_stats_s_explosive_rounds
  prism_stats_s_explosive_rounds["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 발동 간격 · 공격범위"] --> done_s_explosive_rounds
  done_s_explosive_rounds["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **도비 폭약** (`er_ricochet`)<br/>폭발탄이 근처 적에게 한 번 더 튀김<br/><br/>**작열 궤적** (`er_trail`)<br/>폭발 위치에 잔화 장판<br/><br/>**연속 뇌관** (`er_pack`)<br/>폭발이 전방으로 한 번 더 이어진다 |
| 골드 | **연발 뇌관** (`er_burst`) `[mutex:er_gold]`<br/>폭발탄이 짧은 2연폭<br/><br/>**충격 폭약** (`er_shock`) `[mutex:er_gold]`<br/>폭발 시 강한 넉백<br/><br/>**고열 탄두** (`er_heat`) `[mutex:er_gold]`<br/>폭발 직후 같은 자리가 한 번 더 타오른다 |
| 프리즘 | **대격변 탄** (`er_cataclysm`) `[mutex:er_prism]`<br/>폭발 반경과 화염이 대폭 강화<br/><br/>**폭염 폭풍** (`er_storm`) `[mutex:er_prism]`<br/>폭발 주변에 불길이 세 갈래로 남는다<br/><br/>**공명 코어** (`er_core`) `[mutex:er_prism]`<br/>폭발과 함께 전격이 퍼진다 |

### 저격 지원 (`sniper_support`)

```mermaid
flowchart TD
  acq_s_sniper_support["저격 지원 획득"] --> silver_meta_s_sniper_support
  silver_meta_s_sniper_support["실버 · 장비 획득 후 특성 1개 선택<br/>표적 마킹 / 관통 지원 / 예광 조준"] --> silver_stats_s_sniper_support
  silver_stats_s_sniper_support["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> gold_meta_s_sniper_support
  gold_meta_s_sniper_support["골드 · 특성 1개 선택<br/>지원 연사 / 처형 조준 / 약점 조준"] --> gold_stats_s_sniper_support
  gold_stats_s_sniper_support["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> prism_meta_s_sniper_support
  prism_meta_s_sniper_support["프리즘 · 특성 1개 선택<br/>레일 지원 / 지평선 사격 / 유령 탄도"] --> prism_stats_s_sniper_support
  prism_stats_s_sniper_support["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> done_s_sniper_support
  done_s_sniper_support["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **표적 마킹** (`ss_mark`)<br/>저격 지원 명중 적에게 추가 표식 피해<br/><br/>**관통 지원** (`ss_pierce`)<br/>지원탄이 적을 관통해 뒤쪽도 타격<br/><br/>**예광 조준** (`ss_cool`)<br/>발사 전에 조준 광선으로 표적 주변 적을 1초간 50% 둔화 |
| 골드 | **지원 연사** (`ss_volley`) `[mutex:ss_gold]`<br/>저격 지원이 2연발<br/><br/>**처형 조준** (`ss_exec`) `[mutex:ss_gold]`<br/>체력 낮은 적에게 추가 피해<br/><br/>**약점 조준** (`ss_focus`) `[mutex:ss_gold]`<br/>체력이 낮은 적부터 저격한다 |
| 프리즘 | **레일 지원** (`ss_rail`) `[mutex:ss_prism]`<br/>레이저 궤적과 함께 고위력 일격<br/><br/>**지평선 사격** (`ss_horizon`) `[mutex:ss_prism]`<br/>먼 적부터 저격. 약점 조준과 함께 쓰면 거리와 남은 체력을 함께 고려<br/><br/>**유령 탄도** (`ss_ghost`) `[mutex:ss_prism]`<br/>같은 자리에 잔상 저격이 한 번 더 떨어진다 |

### 자동포탑 (`auto_turret`)

```mermaid
flowchart TD
  acq_s_auto_turret["자동포탑 획득"] --> silver_meta_s_auto_turret
  silver_meta_s_auto_turret["실버 · 장비 획득 후 특성 1개 선택<br/>이중 총열 / 광역 스캔 / 제압 사격"] --> silver_stats_s_auto_turret
  silver_stats_s_auto_turret["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> gold_meta_s_auto_turret
  gold_meta_s_auto_turret["골드 · 특성 1개 선택<br/>개틀링 / 장갑 파쇄 / 철갑탄"] --> gold_stats_s_auto_turret
  gold_stats_s_auto_turret["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> prism_meta_s_auto_turret
  prism_meta_s_auto_turret["프리즘 · 특성 1개 선택<br/>요새 포탑 / 연계 포대 / 공성 포탑"] --> prism_stats_s_auto_turret
  prism_stats_s_auto_turret["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> done_s_auto_turret
  done_s_auto_turret["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **이중 총열** (`at_twin`)<br/>다른 적에게 95% 추가 사격. 적이 하나면 같은 적에게 30% 추가 사격<br/><br/>**광역 스캔** (`at_scan`)<br/>포탑이 가장 먼 적도 우선 견제<br/><br/>**제압 사격** (`at_cool`)<br/>사격에 맞은 적을 잠시 둔화시킨다 |
| 골드 | **개틀링** (`at_gatling`) `[mutex:at_gold]`<br/>포탑 연사가 폭주한다<br/><br/>**장갑 파쇄** (`at_shred`) `[mutex:at_gold]`<br/>명중 지점에 35% 피해를 주는 소형 폭발<br/><br/>**철갑탄** (`at_heavy`) `[mutex:at_gold]`<br/>네 발마다 작은 폭발탄을 쏜다 |
| 프리즘 | **요새 포탑** (`at_bastion`) `[mutex:at_prism]`<br/>포탑 수명 +25%, 화력 +15%<br/><br/>**연계 포대** (`at_battery`) `[mutex:at_prism]`<br/>사격이 근처 다른 적에게 스파크로 튄다<br/><br/>**공성 포탑** (`at_siege`) `[mutex:at_prism]`<br/>6발마다 표적 위로 광역 포탄 낙하 |

### 궤도 레이저 (`orbit_laser`)

```mermaid
flowchart TD
  acq_s_orbit_laser["궤도 레이저 획득"] --> silver_meta_s_orbit_laser
  silver_meta_s_orbit_laser["실버 · 장비 획득 후 특성 1개 선택<br/>분광 빔 / 잔광 / 역궤도"] --> silver_stats_s_orbit_laser
  silver_stats_s_orbit_laser["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> gold_meta_s_orbit_laser
  gold_meta_s_orbit_laser["골드 · 특성 1개 선택<br/>소탕 스윕 / 궤도 랜스 / 작열 궤도"] --> gold_stats_s_orbit_laser
  gold_stats_s_orbit_laser["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> prism_meta_s_orbit_laser
  prism_meta_s_orbit_laser["프리즘 · 특성 1개 선택<br/>태양창 / 헤일로 / 펄스 궤도"] --> prism_stats_s_orbit_laser
  prism_stats_s_orbit_laser["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> done_s_orbit_laser
  done_s_orbit_laser["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **분광 빔** (`ol_split`)<br/>궤도 레이저가 갈라져 추가 타격<br/><br/>**잔광** (`ol_linger`)<br/>빔 경로에 짧은 잔열 피해<br/><br/>**역궤도** (`ol_cool`)<br/>반대 방향으로도 짧은 빔이 나간다 |
| 골드 | **소탕 스윕** (`ol_sweep`) `[mutex:ol_gold]`<br/>빔이 호를 그리며 쓸어버린다<br/><br/>**궤도 랜스** (`ol_lance`) `[mutex:ol_gold]`<br/>빔 길이 3칸 증가, 직격 피해 +20%<br/><br/>**작열 궤도** (`ol_burn`) `[mutex:ol_gold]`<br/>빔 경로를 따라 불길이 차례로 폭발 |
| 프리즘 | **태양창** (`ol_sun`) `[mutex:ol_prism]`<br/>빔 경로에 연쇄 화염 폭발을 일으키고 끝에서 폭발<br/><br/>**헤일로** (`ol_halo`) `[mutex:ol_prism]`<br/>발사 지점과 전방에서 수직으로 두 줄의 빔이 갈라진다<br/><br/>**펄스 궤도** (`ol_pulse`) `[mutex:ol_prism]`<br/>빔을 따라 충격파가 퍼지고 끝에서 한 번 더 폭발 |

### 전투드론 (`combat_drone`)

```mermaid
flowchart TD
  acq_s_combat_drone["전투드론 획득"] --> silver_meta_s_combat_drone
  silver_meta_s_combat_drone["실버 · 장비 획득 후 특성 1개 선택<br/>이중 사격 / 전격 탄두 / 표식 사격"] --> silver_stats_s_combat_drone
  silver_stats_s_combat_drone["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 공격범위"] --> gold_meta_s_combat_drone
  gold_meta_s_combat_drone["골드 · 특성 1개 선택<br/>마이크로 미사일 / 호위 드론 / 관통 드론"] --> gold_stats_s_combat_drone
  gold_stats_s_combat_drone["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 공격범위"] --> prism_meta_s_combat_drone
  prism_meta_s_combat_drone["프리즘 · 특성 1개 선택<br/>오버클럭 / 잔향 사격 / 강하 습격"] --> prism_stats_s_combat_drone
  prism_stats_s_combat_drone["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 공격범위"] --> done_s_combat_drone
  done_s_combat_drone["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **이중 사격** (`cd_twin`)<br/>드론이 두 번째 적에게도 사격<br/><br/>**전격 탄두** (`cd_zap`)<br/>명중 시 전격 스플래시<br/><br/>**표식 사격** (`cd_cool`)<br/>3발마다 표적에 섬광이 내려꽂혀 주변에 130% 피해 |
| 골드 | **마이크로 미사일** (`cd_missile`) `[mutex:cd_gold]`<br/>4발마다 표적에 소형 미사일을 발사해 150% 광역 피해<br/><br/>**호위 드론** (`cd_guard`) `[mutex:cd_gold]`<br/>드론이 더 가까이 돌며 연사<br/><br/>**관통 드론** (`cd_amp`) `[mutex:cd_gold]`<br/>뒤쪽 적을 관통한 탄환이 한 번 더 폭발 |
| 프리즘 | **오버클럭** (`cd_overclock`) `[mutex:cd_prism]`<br/>드론 사격이 폭주하며 궤적 이펙트 강화<br/><br/>**잔향 사격** (`cd_swarm`) `[mutex:cd_prism]`<br/>같은 적을 추가로 쏘고 근처 적에게도 잔상이 튄다<br/><br/>**강하 습격** (`cd_raider`) `[mutex:cd_prism]`<br/>5발마다 강하 폭격으로 200% 광역 피해 |

### 테슬라코일 (`tesla_coil`)

```mermaid
flowchart TD
  acq_s_tesla_coil["테슬라코일 획득"] --> silver_meta_s_tesla_coil
  silver_meta_s_tesla_coil["실버 · 장비 획득 후 특성 1개 선택<br/>분기 전격 / 잔류 전장 / 감전 둔화"] --> silver_stats_s_tesla_coil
  silver_stats_s_tesla_coil["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> gold_meta_s_tesla_coil
  gold_meta_s_tesla_coil["골드 · 특성 1개 선택<br/>뇌우 펄스 / 섬광 과전압 / 인력 코일"] --> gold_stats_s_tesla_coil
  gold_stats_s_tesla_coil["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> prism_meta_s_tesla_coil
  prism_meta_s_tesla_coil["프리즘 · 특성 1개 선택<br/>뇌신 회로 / 이중 아크 / 반응로"] --> prism_stats_s_tesla_coil
  prism_stats_s_tesla_coil["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> done_s_tesla_coil
  done_s_tesla_coil["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **분기 전격** (`tc_fork`)<br/>테슬라가 두 번째 적에게 갈라진다<br/><br/>**잔류 전장** (`tc_linger`)<br/>방전 위치에 짧은 전격 장판<br/><br/>**감전 둔화** (`tc_cool`)<br/>방전에 맞은 적을 잠시 둔화시킨다 |
| 골드 | **뇌우 펄스** (`tc_storm`) `[mutex:tc_gold]`<br/>코일이 더 자주 방전하고 주변으로 번개를 뿌린다<br/><br/>**섬광 과전압** (`tc_over`) `[mutex:tc_gold]`<br/>방전마다 하얀 섬광이 터지며 적을 둔화시킨다<br/><br/>**인력 코일** (`tc_pull`) `[mutex:tc_gold]`<br/>코일이 주변 적을 중심으로 끌어당긴다 |
| 프리즘 | **뇌신 회로** (`tc_god`) `[mutex:tc_prism]`<br/>코일에서 초대형 전격이 퍼진다<br/><br/>**이중 아크** (`tc_arc`) `[mutex:tc_prism]`<br/>코일 옆에 작은 방전이 하나 더 생긴다<br/><br/>**반응로** (`tc_reactor`) `[mutex:tc_prism]`<br/>방전마다 수명 +0.4초 (최대 4초) |

### EMP충격파 (`emp_shockwave`)

```mermaid
flowchart TD
  acq_s_emp_shockwave["EMP충격파 획득"] --> silver_meta_s_emp_shockwave
  silver_meta_s_emp_shockwave["실버 · 장비 획득 후 특성 1개 선택<br/>연쇄 EMP / 마비 파동 / 속박 파동"] --> silver_stats_s_emp_shockwave
  silver_stats_s_emp_shockwave["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 발동 간격 · 공격범위"] --> gold_meta_s_emp_shockwave
  gold_meta_s_emp_shockwave["골드 · 특성 1개 선택<br/>잔류 방전 / EMP 노바 / 과부하 전이"] --> gold_stats_s_emp_shockwave
  gold_stats_s_emp_shockwave["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 발동 간격 · 공격범위"] --> prism_meta_s_emp_shockwave
  prism_meta_s_emp_shockwave["프리즘 · 특성 1개 선택<br/>블랙아웃 / 이중 파동 / 코어 붕괴"] --> prism_stats_s_emp_shockwave
  prism_stats_s_emp_shockwave["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 발동 간격 · 공격범위"] --> done_s_emp_shockwave
  done_s_emp_shockwave["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **연쇄 EMP** (`es_chain`)<br/>EMP가 근처 적에게 한 번 더 튀김<br/><br/>**마비 파동** (`es_stun`)<br/>EMP 적중 적에게 강한 넉백<br/><br/>**속박 파동** (`es_cool`)<br/>파동에 맞은 적을 잠시 둔화시킨다 |
| 골드 | **잔류 방전** (`es_after`) `[mutex:es_gold]`<br/>EMP 후 짧은 2차 파동<br/><br/>**EMP 노바** (`es_nova`) `[mutex:es_gold]`<br/>EMP 반경 +35%. 잠시 후 더 넓은 2차 파동<br/><br/>**과부하 전이** (`es_amp`) `[mutex:es_gold]`<br/>전이가 한 대상 더 이어진다 |
| 프리즘 | **블랙아웃** (`es_blackout`) `[mutex:es_prism]`<br/>EMP 반경 +35%. EMP 노바와 함께 쓰면 총 +70%<br/><br/>**이중 파동** (`es_pulse`) `[mutex:es_prism]`<br/>잠시 뒤 작은 파동이 한 번 더 인다<br/><br/>**코어 붕괴** (`es_core`) `[mutex:es_prism]`<br/>체력이 낮은 적에게 파동이 한 번 더 박힌다 |

### 박격포 지원 (`mortar_support`)

```mermaid
flowchart TD
  acq_s_mortar_support["박격포 지원 획득"] --> silver_meta_s_mortar_support
  silver_meta_s_mortar_support["실버 · 장비 획득 후 특성 1개 선택<br/>공중폭발 / 확산 포격 / 연막 포탄"] --> silver_stats_s_mortar_support
  silver_stats_s_mortar_support["실버 능력치 3회 · +5% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> gold_meta_s_mortar_support
  gold_meta_s_mortar_support["골드 · 특성 1개 선택<br/>지진 탄착 / 집속 포탄 / 철갑 포탄"] --> gold_stats_s_mortar_support
  gold_stats_s_mortar_support["골드 능력치 3회 · +10% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> prism_meta_s_mortar_support
  prism_meta_s_mortar_support["프리즘 · 특성 1개 선택<br/>공성 포격 / 연장 포격 / 정점 포탄"] --> prism_stats_s_mortar_support
  prism_stats_s_mortar_support["프리즘 능력치 3회 · +15% · 중복 선택 가능<br/>피해량 · 쿨타임 · 공격범위"] --> done_s_mortar_support
  done_s_mortar_support["프리즘 완료 · 모든 선택 효과 누적"]
```

| 티어 | 선택지 |
|------|--------|
| 실버 | **공중폭발** (`ms_airburst`)<br/>탄착 전 공중에서 한 번 더 터진다<br/><br/>**확산 포격** (`ms_salvo`)<br/>더 넓은 원으로 포탄을 2발 더 발사<br/><br/>**연막 포탄** (`ms_cool`)<br/>탄착지가 적을 잠시 둔화시킨다 |
| 골드 | **지진 탄착** (`ms_quake`) `[mutex:ms_gold]`<br/>탄착 시 넓은 충격파<br/><br/>**집속 포탄** (`ms_cluster`) `[mutex:ms_gold]`<br/>탄착 후 소형 자탄 폭발<br/><br/>**철갑 포탄** (`ms_heavy`) `[mutex:ms_gold]`<br/>탄착이 적을 강하게 밀어낸다 |
| 프리즘 | **공성 포격** (`ms_siege`) `[mutex:ms_prism]`<br/>포탄 반경 +25%, 피해 +15%<br/><br/>**연장 포격** (`ms_barrage`) `[mutex:ms_prism]`<br/>외곽 포격 후 가까운 적을 향해 2발 추가 포격<br/><br/>**정점 포탄** (`ms_apex`) `[mutex:ms_prism]`<br/>가장 가까운 적 위로 정밀 포탄 1발 추가 |
