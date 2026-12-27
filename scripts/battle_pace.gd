extends RefCounted
## 일반·승천의 출현 시각과 체력은 빌드와 무관하다. 30초 단위로 10분.
## 진형·보스는 별도 소환하며, 진형이 오는 구간은 기본 물량을 줄였다.
const SECONDS := 30
const SLOTS := 60
const BASE_SPAWN := 0.85
const ARRIVALS := [
	26, 36, 46, 38, 60, 76, 58, 98, 112, 91,
	136, 158, 149, 205, 236, 255, 340, 407, 462, 570,
]
# 30 × 적 종류별 HP 계수 × 구간 배율. 속도와 패턴 피해에는 적용하지 않는다.
const HEALTH := [
	1.3, 2.1, 2.4, 2.6, 3.0, 3.3, 3.6, 3.9, 4.2, 4.5,
	4.8, 5.1, 5.5, 6.0, 6.6, 7.2, 8.0, 8.7, 9.3, 9.8,
]
const MID_HP := [1150, 1550, 2000, 2400, 3200, 4100, 5400, 7800, 10000]
const GUARDIAN_HP := 17200
const FINAL_HP := 28500


static func block(seconds: float) -> int:
	return clampi(floori((seconds + 0.000001) / SECONDS), 0, ARRIVALS.size() - 1)


static func count(index: int, spawn_mul: float) -> int:
	return roundi(ARRIVALS[index] * spawn_mul / BASE_SPAWN)


# 0.25, 0.75, …, 29.75초에 누적 목표의 차이만큼 출현한다.
static func slots_due(seconds: float) -> int:
	return clampi(floori(seconds * SLOTS / SECONDS + 0.500001), 0, ARRIVALS.size() * SLOTS)


static func batch(slot: int, spawn_mul: float) -> int:
	var n := count(floori(float(slot) / SLOTS), spawn_mul)
	var i := slot % SLOTS
	return floori(float((i + 1) * n) / SLOTS) - floori(float(i * n) / SLOTS)


static func boss_hp(elapsed: float, final: bool, apostle: bool) -> int:
	if final:
		return FINAL_HP if apostle else GUARDIAN_HP
	var index := floori((elapsed + 0.000001) / (2 * SECONDS)) - 1
	return MID_HP[clampi(index, 0, MID_HP.size() - 1)]
