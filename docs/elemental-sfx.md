# 속성 전투 효과음

게임의 전투음 합성 도구를 이용해 발사음 8개와 반응음 5개를 만들었다. 외부 음원과 미리 듣기 샘플은 사용하지 않았다.

## 참고한 사운드 에셋 카탈로그

- [BOOM Library · Medieval Weapons](https://www.boomlibrary.com/sound-effects/medieval-weapons/)에서 망치와 쇠뇌의 휘두르기, 타격, 발사, 금속 마찰을 구분하는 방식을 참고했다. 망치는 둔탁한 저음 뒤에 쇳소리가 남도록 하고, 쇠뇌는 줄의 떨림이 짧게 사라지도록 했다.
- [BOOM Library · Assault Weapons](https://www.boomlibrary.com/sound-effects/assault-weapons/)의 단발음과 잔향, 총기 조작음 구분을 참고해 권총 격발음에 짧은 슬라이드 복귀음을 덧붙였다.
- [Mixkit · Shot](https://mixkit.co/free-sound-effects/shot/)에 소개된 1~3초 길이의 레이저 효과를 참고했다. 게임에서는 0.1초마다 피해가 발생해 짧은 0.18초 펄스를 겹치게 했다.
- [SONNISS · Magic and Spell Sounds](https://sonniss.com/sound-effects/magic-spell-sounds/)의 얼음 조각, 불티, 방전 같은 질감 설명을 참고했다. 얼음에는 가늘게 울리는 파편음을, 불에는 낮은 기류음을, 전기에는 불규칙하게 끊기는 잡음을 사용했다.

## 미리 듣기와 재생

| 호출 ID | 효과음 | 구별할 부분 |
|---|---|---|
| `pistol` | 관통 권총 | 격발과 슬라이드 복귀 |
| `hammer` | 충격 망치 | 휘두르는 바람과 둔중한 금속 충격 |
| `harpoon` | 강철 작살 | 줄이 풀리면서 톱니가 걸리는 소리와 마지막 장력 |
| `frost` | 냉각 분무기 | 가는 분사음에 섞인 얼음 알갱이 |
| `laser` | 레이저 | 연속 발사 중 높이가 일정한 광선 펄스 |
| `crossbow` | 독침 쇠뇌 | 시위가 풀리는 소리와 화살이 바람을 가르는 소리 |
| `disc` | 화염 원반 | 회전하면서 간격이 벌어지는 바람과 불티 |
| `bomb` | 점착 폭약 투척기 | 짧은 압력음과 발사 장치 복귀 |
| `prism` | 분광 | 한 지점에서 세 갈래로 벌어지는 고주파 |
| `ignite` | 점화 | 불이 퍼지면서 튀는 불티 |
| `shatter` | 파쇄 | 굵은 균열 뒤에 떨어지는 작은 파편 |
| `shock` | 전도 | 짧고 불규칙한 방전 |
| `blast` | 폭발 | 저음 충격과 길게 사라지는 잔향 |

게임에서는 `Sfx.elemental(id)`로 재생한다. 분무기와 레이저는 피해 판정 주기마다 한 번씩 호출한다. 짧은 소리가 자연스럽게 끝나므로 무기 교체나 게이지 소진 시 반복 재생을 멈추는 코드가 필요 없다. 동시 발생하는 반응음에는 종류별 최소 재생 간격을 적용한다. 폭발은 기존 폭발 채널의 중첩 제한과 음량 설정을 따른다.

## 재생성

Python과 NumPy가 설치된 환경에서 저장소 루트를 기준으로 실행한다. 고정 시드로 합성한 44.1 kHz 모노 16비트 WAV 13개를 `assets/sfx/element_*.wav`에 기록한다. 게임에서 쓰는 음량과 최소 재생 간격은 [scripts/sfx.gd](../scripts/sfx.gd)의 `ELEMENTAL`에 있다.

```sh
python -B tools/gen_elemental_sfx.py
godot --headless --path . --import
```
