# Codex C8 인계

원본 지시는 `docs/C8_codex_mac.md`와 GitHub 이슈 #3입니다. 작업 브랜치는 `my-agent`입니다.

- C6 렌즈와 권한 배너 검증을 마쳤습니다. `examples/sim/shots/c8_*.png`, `docs/shots/compare_home.png`, `docs/shots/compare_app.png`에 증거를 남겼습니다.
- `examples/server/report.js`의 보고서 화면을 반영했습니다. 기존 API와 CSV를 유지했습니다. 격리 서버에서 문서 제목, 7열, 집계 3/2/1/1, 썸네일 1개, A4 1쪽을 확인했습니다. 현재 운영 서버 적용은 Claude 재시작에 달려 있습니다.
- Chromium의 8788 통화가 Ink WHIP 요구로 두 번 멈췄습니다. 준비한 30장 중 모델로 전송한 이미지는 0장입니다. 합성 채점은 `docs/eval_result.md`에 기록했습니다.
- 시뮬레이터와 보고서의 Playwright 원본을 `deck/video/raw_sim.mp4`와 `deck/video/timecodes.md`로 넘깁니다. 1280×720, 25 fps, 60.000초를 확인했습니다.
- 남은 일은 Claude의 운영 보고서 반영과 실기 판독입니다. 이슈 #5와 할 일 A4는 8788 재시작 후 보고서 7열 확인입니다. 이슈 #6과 할 일 A5는 Rokid의 Ink 통화에서 계기별 판독 10회입니다.
- 완료 정리는 이슈 #7입니다. 이어서 작업할 때는 “`docs/CODEX_C8_HANDOFF.md` 읽고 이슈 #5와 #6 이어서 해줘”로 시작합니다.
