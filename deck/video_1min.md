# Rounds 1분 데모 영상 콘티

첫 화면에 연결된 Rounds가 P-1을 읽고 정상으로 판정하는 동작을 배치한다. 아래 초는 편집 위치이며, 계기 값은 무대용 소품의 설정값이다. 음성 열은 영어 대사의 기준이다.

| 장면 | 시작초 | 화면 | 자막 | 음성 |
| --- | ---: | --- | --- | --- |
| 1. P-1 정상 | 0 | P-1 계기와 동작 중인 렌즈 화면. 첫 5초 안에 `3.1 bar`와 정상 판정 표시. | P-1 reads 3.1 bar. Within range. | Rounds “P-1 reads 3.1 bar. Limit is 4.0. Within range. Logged.” |
| 2. P-2 초과 및 정정 | 9 | P-2 계기와 초과 경고. `4.6 bar`와 기존 상한 `4.0 bar`를 함께 표시. 옆의 `/report`에는 아직 P-2 행이 없는 상태. | P-2 reads 4.6 bar. Limit is 4.0. | Rounds “P-2 reads 4.6 bar. Limit is 4.0. That's over. Should I flag it?”의 질문 도중 다음 행의 착용자 음성으로 전환. |
| 2. P-2 초과 및 정정 | 16 | 같은 화면에서 착용자가 입을 열고 Rounds 발화가 멈추는 구간. | Wait. The backup line limit is 5 bar. | Inspector “Wait, P-2 is the backup line. Its limit is 5 bar.” |
| 2. P-2 초과 및 정정 | 23 | P-2 판독값 `4.6 bar`가 유지된 채 상한이 `5 bar`, 판정이 `normal`로 바뀜. `/report`에 새 행과 정정 사유 표시. | 4.6 bar is within range. Logged with your note. | Rounds “Backup line, limit 5 bar. 4.6 is within range. Logged with your note.” |
| 3. T-1 확정 | 32 | T-1 계기와 `92 °C`, 상한 `80 °C` 경고. Rounds가 구두 결정을 기다리는 상태. | T-1 reads 92 °C. Flag it? | Rounds “T-1 reads 92 degrees Celsius. Limit is 80. Flag it?” |
| 3. T-1 확정 | 41 | 착용자가 말로 확정하고 `/report`에 T-1 행이 `flagged`로 추가됨. | Yes, flag it. | Inspector “Yes, flag it.” Rounds “Flagged. Photo attached.” |
| 4. 보고서 | 48 | `/report` 전체 표. P-1 `normal`, P-2 `normal`과 착용자 메모, T-1 `flagged` 및 해당 사진을 차례로 강조. 시간, 계기, 값과 단위, 상태, 메모, 사진 열을 60초 종료까지 유지. | Three readings, one correction, one flag. | Narrator “Three readings, one correction, one flag. The next shift can see what changed.” |

## 편집 시 대조 항목

- P-2의 처음 질문, 실제 음성 끼어들기, 정정 응답, 같은 세션의 새 보고서 한 행을 한 구간에서 이어 보여 준다. 착용자가 말을 시작하는 순간과 Rounds 음성이 멈추는 순간을 살린다. P-2 행의 `4.6 bar`, `normal`, 정정 사유인 `backup line, limit 5 bar`에 해당하는 메모와 사진을 실제 출력과 대조한다.
- 사진을 보낸 뒤 시작 발화가 필요한 실행에서는 그 발화도 장면 안에 둔다. 연결된 시뮬레이터 화면은 `Simulator`, 각본 재현 화면은 `Scripted replay`로 표시한다. 아래 정지 캡처는 편집 시 판정 표시를 대조하는 자료다.
- 장면 3의 사진 첨부 대사와 장면 4의 사진은 T-1 보고서 행에 해당 계기 사진이 들어간 경우에 사용한다.

## 근거

- 장면과 대사 기준은 `~/offload/field-log-assets/시연대본_빌드계획.md` 29행부터 50행이며, P-2 연결 장면 기준은 `~/offload/field-log-assets/1242_codex.md` 80행입니다.
- 무대용 수치는 [계기 소품 설정](../props/gauge.js#L4-L8), 판정과 기록 조건은 [판독 지시문](../examples/server/inspector-prompt.js#L19-L23), 보고서 표시 항목은 [보고서 화면](../examples/server/report.js#L67-L72).
- 판정 화면 참고는 [P-1 정상](../docs/shots/lens_3_inrange.png), [P-2 초과](../docs/shots/lens_4_alert.png), [P-2 정정](../docs/shots/lens_5_fixed.png).
