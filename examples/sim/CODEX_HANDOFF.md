# Codex 검증 인계

원 요청은 대회 폴더의 `codex_brief.md`에 있는 C1부터 C5까지의 작업입니다. 맥북 `my-agent`에서 C1부터 C4까지 작업했습니다. 현장 시각표와 상태는 `app/docs/TASKS.md`에 있습니다.

| 작업 | 현재 상태 | 확인 및 다음 행동 |
|---|---|---|
| C1 테스트 종료 | 완료, `afe3705` | 마지막 `timeout 90 npm test`는 5.19초에 종료, 138개 통과. 테스트 정리 순서, 현재 프롬프트, Chrome의 중앙 자르기, 실패 요청 타이머를 검증했습니다. Agora SDK의 fetch 거절 후 남는 타이머는 Claude 참고 사항입니다. |
| C2 무대 계기 | HTML과 브라우저 검증 완료, 실물 확인 막힘, `8bd18dc` | `app/props/p1.html`, `p2.html`, `t1.html`의 기본값은 3.1 bar, 4.6 bar, 92 °C입니다. `?value=`로 바늘값을 바꿉니다. `app/props/shots/`의 7장은 브라우저 캡처입니다. 사용자가 현재 촬영이 어렵다고 답했습니다. 현장에서 1m 떨어져 노트북 전체 화면을 카메라로 찍어 계기명, 눈금, 바늘을 세 장 모두 읽을 수 있으면 TASKS와 LOG를 갱신합니다. |
| C3 판독 채점 | 완료, `ffec9ea` | `app/scripts/eval-answers.json`에 합성 이미지 10장. `node --test scripts/eval.test.js`에서 4개 통과, 전부 정답 10 / 10, 오답 2개 포함 8 / 10. 실제 모델 결과로 채점하려면 Claude 서버에서 판독한 JSON으로 `node scripts/eval.js <결과.json>`을 실행합니다. |
| C4 시뮬레이터 | 완료, `d937edf` | 실제 `localhost:8788/sim/`에서 375, 800, 1440px와 세 계기 조합에서 겹침이 0이었습니다. 캡처는 `app/examples/sim/shots/`에 있습니다. 검증은 스크립트 장면을 사용했습니다. |
| C5 발표 이미지 | codex-mini 레인, 대기 | `a3a4052`에서 레인이 옮겨졌습니다. 승인된 7장 구성은 대회 폴더 `HANDOFF.md`의 11:30 기록을 따릅니다. 산출물은 `app/deck/images/`의 이미지, 프롬프트, 고증표입니다. |

이어갈 때 `docs/TASKS.md`를 먼저 엽니다. C2는 1m 사진을 받은 뒤 판독 기준을 확인하고, C5는 현재 담당 레인의 진행을 확인합니다.
