# Codex (맥북) 지시문 C8: 시뮬레이터 새 배치, 보고서 화면, 판독 실측, 1분 영상 원본

작업 폴더는 이 저장소(app, 브랜치 my-agent)입니다. AGENTS.md를 먼저 읽고 따릅니다. 셸에 `export AFK_AGENT=codex`.
사용자 결정(2026-12-06 12:47): 고난도 구현이 아닌 일은 전부 Codex가 맡습니다. 그래서 이번에는 보고서 화면(examples/server/report.js의 HTML과 CSS 부분만)도 Codex 레인에 넣습니다. 서버 로직, 도구, 프롬프트, 안경 앱(examples/agent)은 건드리지 않습니다.

## 지킬 규칙
- `.env`, `configuration.local.js`, 키를 읽거나 출력하지 않습니다. 서버(8788)를 끄거나 재시작하지 않습니다. report.js를 고친 뒤 서버 재시작이 필요하면 TASKS.md에 적고 Claude에게 이슈로 요청합니다.
- 커밋은 자기 파일만 `git add <경로>`로, 메시지는 `[codex] ...`. 푸시는 `git pull --rebase field my-agent` 뒤 `git push field my-agent`. 강제 푸시, 브랜치 변경, stash, reset 금지.
- 화면 문구에 중간점, 대시, 빈 수식어 금지. 제품 이름은 Rounds(옛 이름 Field Inspector 금지).
- 같은 원인으로 두 번 실패하면 멈추고 "[막힘][codex→claude] ..." 이슈를 만듭니다.
- 디자인 기준: aiui_ref가 이 저장소 밖에 있으므로 이슈 #3 마지막 댓글의 수치와 docs/shots/lens_*.png를 기준으로 삼습니다.

## 할 일 (순서대로, 각 단계 끝마다 커밋)
1. C6 시뮬레이터 (이슈 #3 전체와 docs/C6_긴급.md): 남은 항목을 끝냅니다. 특히 마지막 댓글의 Vision Pro 배치(sight 모서리 괄호, 아래 붙은 라벨, 초과 경고, 아래 pill)를 시뮬레이터 렌즈 영역에 그대로 옮기고, 'Field Inspector' 표기를 Rounds로 바꾸고, SIM_FLAGS의 p1 캡션을 "P-1 reads 3.1 bar. Limit is 4.0. Within range. Logged."로 맞춥니다. 1280과 1440 폭에서 장면별 캡처를 examples/sim/shots/에 남기고 docs/shots/lens_*.png와 나란히 비교합니다. 끝나면 이슈 #3과 #2에 결과를 댓글로 달고 닫습니다. 13:40까지.
2. 보고서 화면 (/report): 심사위원이 볼 최종 결과물입니다. 한 장짜리 점검 기록표처럼 보이게 다듬습니다. 열: 시각, 계기, 값, 기준, 판정(✓ 또는 ! 기호와 글자, 색만으로 구분 금지), 사진 썸네일, 점검자 메모. 맨 위에 점검 회차 요약(판독 수, 정상, 이상, 고친 횟수)을 숫자로 둡니다. 인쇄(PDF 저장)했을 때도 깔끔하게 나오도록 print CSS를 넣습니다. 빈 상태 문구도 둡니다. 데이터 형식과 API는 바꾸지 않습니다. 14:20까지.
3. 판독 실측: scripts/eval.js와 props(P-1, P-2, T-1)로 실제 판독 경로를 써서 계기마다 10번씩 판독하고 정답률을 docs/eval_result.md에 표로 남깁니다(날짜, 시각, 방법, 이미지 수, 맞은 수, 틀린 예). 실제 모델 호출이 키 없이 안 되면 합성 채점만 했다고 분명히 적고, 실측이 필요한 부분을 "Claude 필요"로 표시합니다. 재지 않은 숫자는 적지 않습니다. 14:50까지.
4. 1분 영상 원본: 시뮬레이터 데모 모드(SIM_FLAGS의 p1, p2, p2fix, t1flag 순서)와 /report를 Playwright로 1280x720 화면 녹화합니다. 장면당 길이는 deck/video_1min.md가 생기면 그 콘티를 따르고, 없으면 p1 10초, p2 12초, p2fix 14초, t1flag 12초, report 12초로 합니다. 결과는 deck/video/raw_sim.webm(또는 mp4)과 장면 시작 초를 적은 deck/video/timecodes.md입니다. 데모 모드로 찍은 화면이라는 사실을 timecodes.md에 적습니다. 15:20까지.
5. 끝날 때마다 docs/LOG.md에 한 줄, 전부 끝나면 이슈 "[codex→claude] C8 완료"를 만들어 결과 파일과 확인 방법을 적습니다.
