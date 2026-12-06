# TASKS

상태: 대기, 진행, 완료, 막힘. 담당: claude, codex.

| ID | 레인 | 할 일 | 완료 기준 | 상태 | 담당 |
|---|---|---|---|---|---|
| C1 | codex | `npm test`가 끝나지 않는 원인 찾기와 수정 | `npm test`가 60초 안에 끝나고 결과 줄이 나옴 | 완료 | codex |
| C2 | codex | 무대용 계기 HTML P-1, P-2, T-1 (`props/`) | 노트북 화면 전체로 띄워 안경 카메라에서 바늘과 눈금이 읽힘 | 막힘 | codex |
| C3 | codex | 계기 판독 정답셋과 채점기 (`scripts/eval*`) | 사진 10장 이상과 정답, 한 줄 결과(정답 수 / 전체) 출력 | 완료 | codex |
| C4 | codex | 시뮬레이터 다듬기 (`examples/sim/`) | 800px에서 렌즈 카드가 계기를 가리지 않음, 남산 아이콘 교체 | 완료 | codex |
| C5 | codex-mini | 발표 이미지와 프롬프트 (`deck/images/`) | 장 구성 7장 확정(HANDOFF.md 11:30), 프롬프트는 `deck/images/prompts.md` | 대기 | |
| A1 | claude | 안경 통합 (configuration.local.js, pack, 설치, 장면 1) | 실제 렌즈에서 장면 1이 돌아감 | 대기 | claude |
| A2 | claude | 리허설 2회와 백업 녹화 | 16:20까지 녹화 파일 있음 | 대기 | claude |
| A3 | claude | 저장소 공개 푸시(중립 이름 field-log, 키 검사 후) | 16:10 푸시 1회 | 대기 | claude |

시각표: 16:00 1분 영상 확보, 16:10 푸시, 16:15 사용자 제출, 16:30 마감.

- C2는 사용자가 현재 1m 촬영이 어렵다고 답해 실물 판독이 막혔습니다. 무대 HTML 3장과 브라우저 캡처 7장은 완료했습니다.
- Claude에게 인계합니다. Agora Agents SDK가 fetch 거절 뒤 15초 요청 타이머를 남기는 동작을 확인했습니다. C1에서는 테스트의 타이머를 격리했습니다. 서버에서 사용 중인 SDK의 수정 여부는 Claude 레인에서 확인합니다.
| C6 | codex | [긴급] 시뮬레이터 900px UI 깨짐과 권한 오류 문구 (`examples/sim/`). 상세는 `docs/C6_긴급.md` | 900, 1280, 1440 폭 스크린샷에서 줄바꿈과 겹침 0건, 권한 거부 때 마이크 안내 문구, npm test 통과, Prettier 통과 | 대기 | |
