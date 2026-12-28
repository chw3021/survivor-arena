# 무기별 합동 공격 시절 자료

현재 시너지는 프로젝트 루트에서 아래와 같이 측정한다.

```sh
python tools/measure_synergy.py .godot/classes.jsonl --seconds 24 --seeds 1701
python tools/simulate_runs.py class_runs --dual --style precise --count 8
```

이 폴더의 자료는 이전 실험 기록을 읽거나 합동 공격 도구를 복원할 때만 쓴다. `measure_synergy.py`는 구 보고서의 JSONL 리더도 제공한다. 과거 측정을 재현하려면 해당 버전의 게임 사본에서 이 폴더의 파이썬 파일과 두 `.gd.txt` 파일을 `tools` 아래에 놓고 `.txt` 확장자를 뗀다. 이전 가이드 템플릿은 `synergies.html`이다. 새 전투 도구와 데이터 형식이 다르므로 이전 측정값을 새 실험에 섞지 않는다.
