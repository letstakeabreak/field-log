# Rounds | C7 slide script

화면에는 제목, 주장, 근거와 지정한 라벨을 배치합니다. 근거 줄은 하단 한 곳에 두고, P-2 전후 화면에서는 계기 번호와 값, 기준을 같은 크기로 읽을 수 있게 배치합니다. 렌즈 정지 화면은 UI 예시이며 계기값과 보고서 건수는 시연 소품 및 각본의 값입니다.

## 1. Cover

- **Claim** `Voice inspection logbook for equipment rounds`
- **Evidence** `3 demo instruments in the stage prop set` ([stage props](../props/gauge.js#L3-L7))
- **Visual** `Rounds` 워드마크와 [정상 판독 렌즈 UI](../docs/shots/lens_3_inrange.png)를 크게 배치합니다. 실기기 컷 확보 후 교체합니다. 앱 아이콘과 접속 주소 QR은 [표지 자산 인계](images/README.md)의 지정 자산을 사용합니다.
- **Speaker** Rounds is a voice logbook for equipment inspections. It reads the gauge so a technician can resolve an exception and leave a record during the same round.

## 2. Problem

- **Claim** `Paper logging with both hands occupied`
- **Evidence** `2 tools in hand, 1 paper checklist in the demo scenario` (시연대본_빌드계획.md 24행부터 27행, AI scene reconstruction)
- **Visual** [공장 기계실 재현 이미지](images/02-problem-a.png) 한 장. 공구와 점검표가 있는 손, 계기 순서로 시선이 닿게 배치합니다.
- **Speaker** Minsu is halfway through a boiler room round, with a flashlight in one hand and a wrench in the other. To write down the pressure, he has to put a tool down, enter the value and pick it up again.

## 3. Solution

- **Claim** `A voice logbook for gauge checks and decisions`
- **Evidence** `P-2 demo reading of 4.6 bar, default limit of 4.0 bar, backup limit of 5 bar` ([alert UI](../docs/shots/lens_4_alert.png), [corrected UI](../docs/shots/lens_5_fixed.png))
- **Visual** `Initial alert`와 `Corrected reading` 아래 P-2 렌즈 컷을 나란히 배치합니다. 4.6 bar는 같은 위치에 두고 4.0 bar와 5 bar만 강조합니다. 실연 또는 영상은 이어지는 발화와 정정 결과가 보이는 구간을 씁니다.
- **Speaker** “Not detection. A logbook that reads, asks, and records.” Watch the same 4.6 bar reading move from an alert to normal when Minsu interrupts and gives the backup line limit.

## 4. How it works for the user

- **Claim** `Voice resolution of inspection exceptions`
- **Evidence** `4 workflow steps, P-2 correction and T-1 voice confirmation` (시연대본_빌드계획.md 29행부터 46행)
- **Visual** 왼쪽부터 `Look` ([P-2 판독 중 렌즈 UI](../docs/shots/lens_2_reading.png)), `AI reads and asks` ([P-2 초과 렌즈 UI](../docs/shots/lens_4_alert.png)), `Correct by voice` ([P-2 정정 렌즈 UI](../docs/shots/lens_5_fixed.png)), `Confirm` ([T-1 계기 컷](../props/shots/t1.png), 확정 렌즈 컷 확보 후 교체). 마지막 칸은 T-1을 별도 예외 사례로 표시합니다.
- **Speaker** Frame the gauge and take a photo, then listen to the reading and its limit. If the limit is wrong, interrupt and give the right one, as with the backup line. When the temperature really is over its limit, say “Yes, flag it” to record the exception.

## 5. Architecture

- **Claim** `Camera and voice inputs, structured report output`
- **Evidence** `5 tool fields per reading` ([logReading schema](../examples/server/inspector-prompt.js#L30-L45))
- **Visual** 왼쪽부터 `Rokid glasses camera and mic`, `Agora Conversational AI`, `logReading tool`, `Inspection report` 순서로 도식 배치합니다. `Gauge photo`와 `Voice audio`는 입력 역할, `Real-time interruption`은 대화 블록, `Gauge, value, unit, status, note`는 도구 블록에 배치합니다. [기기 렌더](images/render_v3.png)는 장치 모양 설명용으로만 사용할 수 있습니다.
- **Speaker** The Rokid camera sends a gauge photo, and the microphone carries the conversation. Agora Conversational AI is configured for real-time interruption so the technician can speak while the assistant is talking. The logReading tool writes the decision to the inspection report.

## 6. Before and after

- **Claim** `An inspection report with the reason for each correction`
- **Evidence** `3 demo readings, 1 correction note, 1 flag` ([demo report rows](../examples/server/report.js#L35-L49))
- **Visual** `Paper checklist`에는 각본 기반 점검표 재현을, `Rounds report`에는 [보고서 화면 구조](../examples/server/report.js#L60-L72)와 실제 시연의 `/report` 캡처를 사용합니다. 시연 캡처 확보 전에는 `Demo report preview` 표시를 붙인 표에 시연 행을 배치합니다. P-2 `backup line, limit 5 bar` 메모와 T-1 `Flagged` 행을 강조합니다.
- **Speaker** On paper, Minsu has to copy each reading and write down why he changed a decision. In the Rounds report, the next shift can see which pressure reading was accepted, why it was accepted and which temperature was flagged.

## 7. Measured

- **Claim** `Gauge reading accuracy on a labeled photo set`
- **Evidence** `10 synthetic gauge images, ±0.1 bar and ±2 °C scoring tolerances` ([evaluation protocol](../scripts/eval.md#L13-L15))
- **Visual** [P-2 계기 캡처](../props/shots/p2.png)와 [T-1 계기 캡처](../props/shots/t1.png)를 표 옆에 배치합니다. 결과는 맥북 실행 뒤 [채점기](../scripts/eval.js)의 실제 결과로 채웁니다.

| Metric | Result |
| --- | --- |
| Correct readings / images tested | to be measured |
| Gauge reading accuracy | to be measured |
| Photo receipt to spoken verdict | to be measured |

- **Speaker** We have a labeled test set of ten synthetic gauge images, with separate tolerances for pressure and temperature. The accuracy score and time to verdict are still to be measured.

## 8. Impact

- **Claim** `Inspection decisions available to the next shift`
- **Evidence** `1 backup line correction note in the demo report` ([P-2 demo row](../examples/server/report.js#L39-L47))
- **Visual** [P-2 정정 화면](../docs/shots/lens_5_fixed.png)과 6장의 보고서 메모 확대 컷을 배치합니다. `Technicians`, `Shift leads`에 이어 `Potential buyers` 아래 `Facility maintenance companies`, `Plants`, `Building management`을 배치합니다. `Logging time per round: to be measured`는 파일럿 지표 표기입니다.
- **Speaker** The technician can leave the reason for a correction during the round, and the next shift can review it. The potential buyers are facility maintenance companies, plants and building management teams. A first pilot would compare logging time per round with the existing paper checklist.

## 9. Closing Bento

- **Claim** `A gauge round with a record for the next shift`
- **Evidence** `3 gauge records in the demo report` ([demo report rows](../examples/server/report.js#L35-L49))
- **Visual** `Rounds` 아이콘 및 표지 QR, `Gauge view` ([P-2 판독 중](../docs/shots/lens_2_reading.png)), `Normal reading` ([P-1 정상](../docs/shots/lens_3_inrange.png)), `Limit check` ([P-2 초과](../docs/shots/lens_4_alert.png)), `Voice correction` ([P-2 정정](../docs/shots/lens_5_fixed.png)), `Inspection report` (6장 보고서)의 여섯 칸을 배치합니다.
- **Speaker** A gauge reading starts a conversation. The report shows the decision and the reason behind it, ready for a shift handover.
