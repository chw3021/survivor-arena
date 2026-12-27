extends RefCounted
## 일반·승천의 출현 시각과 체력은 빌드와 무관하다. 30초 단위로 10분.
## 진형·보스는 별도 소환하며, 진형이 오는 구간은 기본 물량을 줄였다.
const SECONDS := 30
const SLOTS := 60
const BASE_SPAWN := 0.85
const ARRIVALS := [
	31, 39, 52, 40, 68, 81, 64, 105, 105, 102,
	128, 160, 140, 206, 224, 262, 310, 428, 480, 544,
]
# 30 × 적 종류별 HP 계수 × 구간 배율. 속도와 패턴 피해에는 적용하지 않는다.
const HEALTH := [
	1.7, 2.25, 2.65, 2.95, 3.25, 3.55, 3.75, 3.95, 4.15, 4.4,
	4.65, 4.9, 5.25, 5.85, 6.55, 7.25, 7.65, 8.4, 9.05, 9.55,
]
const MID_HP := [1250, 1650, 2050, 2350, 3000, 3900, 5500, 6900, 9300]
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
