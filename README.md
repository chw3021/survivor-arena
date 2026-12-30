# Survivor Arena

Vampire Survivors / 탕탕특공대 스타일 서바이벌 프로토타입.

- 엔진: **Godot 4.7**
- 목표: Steam(PC) + GitHub Pages 웹 플레이 테스트

## 조작

| 키 | 동작 |
|---|---|
| WASD | 이동 |
| 마우스 좌클릭 / 우클릭 | 무기 1 / 2 조준 발사 |
| Space | 대시 |
| E | 상호작용 |
| Esc | 일시정지 · 무기 슬롯 순서 변경 |

두 버튼을 함께 누르면 나중에 누른 무기가 우선한다. 쉬는 무기는 탄약을 자동 회복한다. 터치는 오른쪽 숫자 스틱 두 개, 패드는 오른쪽 스틱과 RB를 사용한다.

**전투 시작 → 일반 전투 → 연습 · 자유 조합**에서 기록에 영향을 주지 않고 시험할 수 있다. 성장 연습과 일반전은 무기 획득 직후 실버, 무기별 능력치 강화 4회에 골드, 8회에 프리즘을 선택한다.

- 냉각 분무기로 앞줄을 얼린 다음 레이저를 쏴서 뒤쪽 적을 세 갈래로 맞힌다.
- 강철 작살의 골드 특성으로 기름 코팅을 고른다. 작살을 꽂고 화염 원반으로 줄을 점화한 뒤 옆으로 달린다.
- [전투 개편안](docs/elemental-combat-plan.md) · [효과음 제작](docs/elemental-sfx.md)

## 로컬 실행

1. Godot 4.7.x로 이 폴더를 Import / Open
2. F5 (Play)

CLI:

```bash
godot --path .
```

## GitHub Pages

- 사이트: https://chw3021.github.io/survivor-arena/
- 플레이: https://chw3021.github.io/survivor-arena/play.html
- 설계 문서: https://chw3021.github.io/survivor-arena/docs/
- [속성 전투 무기 도감](https://chw3021.github.io/survivor-arena/docs/arsenal.html)

`main` 푸시 시 Godot Web export + `site/` 허브·문서를 함께 배포한다.

`python tools/build_web.py`는 게임의 무기·개조·지원 장비 데이터로 웹 도감을 만든다.
개편 전 DPS 및 웨이브 통계는 이전 실험 메뉴에서만 제공한다.
전투 검증은 `python tools/regression.py`, 빌드 결과 검증은 `node --test tools/check_balance.mjs`로 실행한다.

로컬 Web export (export template 필요):

```powershell
./scripts/deploy-web.ps1
```

```bash
bash scripts/deploy-web.sh
# 또는
godot --headless --path . --export-release "Web" build/web/index.html
```

## 폴더

```
scenes/     메인·플레이어·적·HUD
scripts/    게임 로직
site/       GitHub Pages 허브·설계 문서 (HTML)
build/      export 결과 (gitignore)
```

신규 도트 아이콘과 효과음의 생성기는 각각 `tools/gen_elemental_icons.gd`, `tools/gen_elemental_sfx.py`에 있다.
