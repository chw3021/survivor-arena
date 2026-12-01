# 무기 / 지원 메타 진행 흐름

```mermaid
flowchart TD
  start([레벨업 / 성흔 선택]) --> pickType{첫 픽?}

  pickType -->|무기 0개| weaponPick[무기 선택<br/>실버 메타 슬롯 1칸 채움]
  pickType -->|지원 슬롯 여유| supportPick[지원 장비 선택<br/>실버 메타 슬롯 1칸 채움]
  pickType -->|이미 장착| bandTrack[장착 트랙 진행]

  weaponPick --> silverBand
  supportPick --> silverBand
  bandTrack --> needTrait{현재 티어<br/>메타특성 미선택?}

  needTrait -->|예| traitPick[메타특성 1개 선택<br/>티어별 후보 3개 중 1]
  needTrait -->|아니오| needStats{능력치<br/>3칸 미만?}

  traitPick --> needStats
  needStats -->|예| statPick[능력치 선택]
  needStats -->|아니오| promote[티어 승급]

  statPick --> uniqueRule[같은 밴드는<br/>서로 다른 능력치 3종]
  uniqueRule --> lockCheck{실버에서<br/>3종 확정?}
  lockCheck -->|예| lockStats[locked_stat_ids 고정]
  lockCheck -->|이후 티어| onlyLocked[이전 티어 3종만<br/>상승 가능]
  lockStats --> fillBand
  onlyLocked --> fillBand

  fillBand[젬 4칸 = 메타1 + 능력치3] --> promote
  promote --> nextTier{다음 티어?}
  nextTier -->|골드/프리즘| silverBand[해당 티어 반복]
  nextTier -->|프리즘 완료| done([트랙 완료])

  silverBand --> needTrait
```

## 규칙 요약

| 구분 | 규칙 |
|------|------|
| 밴드 구성 | 메타특성 1 + 능력치 3 = 젬 4 |
| 능력치 중복 | 같은 밴드 안에서 동일 능력치 재선택 불가 |
| 티어 승급 후 | 실버에서 고른 능력치 3종만 계속 상승 |
| 무기 능력치 풀 | 데미지/공속/장탄/장전/사거리/치명 |
| 지원 능력치 풀 | 피해(dmg) / 쿨(cd) / 범위(area) |
