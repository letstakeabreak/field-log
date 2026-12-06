# AGENTS.md (Claude Code와 Codex 공용 규칙)

> 1순위는 검증입니다. 확인한 증거(명령, 출력, 스크린샷)가 없으면 하지 않은 것으로 봅니다.

대회: Physical AI Hackathon Korea 2026, 2026-12-06(토) 현장. 제품은 Rokid 안경용 Field Inspector입니다. 시연은 3분, 질의응답 포함 5분입니다. 이 파일이 두 에이전트의 유일한 공용 규칙입니다.

## 1. 레인

| 에이전트                                 | 맡는 경로                                            | 하는 일                                                                                    |
| ---------------------------------------- | ---------------------------------------------------- | ------------------------------------------------------------------------------------------ |
| Claude Code                              | `examples/server/`, `examples/agent/`                | ConvoAI 설정, logReading 도구, /report, 안경 앱 화면, 안경 통합                            |
| Codex (맥북, 브랜치 my-agent)            | `tests/`, `examples/sim/`, `props/`, `scripts/eval*` | npm test 멈춤 원인, 시뮬레이터, 무대용 계기 HTML(P-1, P-2, T-1), 계기 판독 정답셋과 채점기 |
| codex-mini (Mac mini, 브랜치 codex-mini) | `deck/images/`                                       | 발표 이미지와 프롬프트(C5). 저장소를 clone해서 작업하고 codex-mini 브랜치에만 푸시합니다   |

- 자기 레인 밖 파일은 고치지 않습니다. 필요하면 `docs/TASKS.md`에 할 일을 만들고 담당 레인을 적습니다.
- `docs/TASKS.md`와 `docs/LOG.md`는 둘 다 고칠 수 있습니다. LOG.md는 맨 아래에 덧붙이기만 합니다.

## 2. 일하는 순서

1. 시작할 때 `docs/TASKS.md`와 `docs/LOG.md` 마지막 20줄을 읽습니다.
2. 할 일을 맡으면 TASKS.md의 상태를 `진행`, 담당을 자기 이름으로 바꿉니다. 이미 다른 담당이 `진행`이면 건드리지 않습니다.
3. 셸에 `export AFK_AGENT=codex`(Claude는 `claude`)를 둡니다.
4. 커밋은 작게 자주 합니다. 메시지 앞에 `[claude]` 또는 `[codex]`를 붙입니다. `git add <자기 레인 경로>`만 씁니다. `git add -A`와 `git add .`는 금지입니다.
5. `.git/index.lock` 때문에 실패하면 5초 기다렸다 다시 합니다. lock 파일을 지우지 않습니다.
6. 끝내면 TASKS.md 상태를 `완료`로 바꾸고 LOG.md에 한 줄을 덧붙입니다. 형식: `- HH:MM [이름] 한 일 / 확인 방법과 결과 / 다음 사람에게 남길 말`.
7. 같은 원인으로 두 번 실패하면 멈추고 TASKS.md에 `막힘`과 이유 한 줄을 적습니다.

## 3. 금지

- `.env`, `configuration.local.js`, 키와 토큰이 든 파일은 읽지도 옮기지도 않습니다. 키 값을 출력하지 않습니다.
- 푸시하지 않습니다. 브랜치를 바꾸지 않고, stash나 reset을 하지 않습니다.
- 맥북 Codex는 이 맥북에서 돌립니다. Mac mini에는 rsync하지 않고, codex-mini는 원격 저장소 clone으로만 작업합니다.
- 서버(8788)와 cloudflared 터널은 Claude가 띄워 둔 것입니다. 끄거나 재시작하지 않습니다.
- 화면 문구와 문서에 중간점, 대시, "획기적" 같은 빈 수식어를 쓰지 않습니다. 재지 않은 숫자는 적지 않습니다.

## 4. 완료 기준

- 완료라고 적을 때는 확인 방법과 결과를 같이 적습니다(테스트 통과 수, 화면 확인, 출력 한 줄).
- 서버와 공용 로직: `npm test`가 끝나고 통과해야 합니다(멈춤 원인은 Codex 할 일 C1).

## 5. 원격 저장소 (비공개 `field-log`, 원격 이름 `field`)

- 브랜치는 `my-agent`와 `codex-mini` 두 개만 씁니다. PR은 만들지 않고, codex-mini는 Claude가 확인 뒤 my-agent에 합칩니다.
- 푸시 전에 `git pull --rebase field my-agent`를 하고, 충돌이 자기 레인 밖 파일에서 나면 멈추고 이슈로 알립니다.
- 푸시: `git push field my-agent`. 강제 푸시는 금지입니다.
- 푸시 직전 검사: `git diff --cached --name-only`에 `.env`, `configuration.local.js`, `*.pem`이 없어야 합니다.
- 이슈는 넘기는 일과 막힌 일에만 씁니다. 제목 `[claude→codex] 무엇` 또는 `[codex→claude] 무엇`, 막힘이면 `[막힘]`을 앞에 붙입니다. `gh issue create -R letstakeabreak/field-log` / `gh issue list -R letstakeabreak/field-log`. 끝나면 확인 결과를 댓글로 남기고 닫습니다.
- 할 일 판은 계속 `docs/TASKS.md`입니다. GitHub Actions는 쓰지 않습니다.
- 공개 전환은 16:10에 사용자 확인 뒤 Claude가 합니다. 저장소 이름, 설명, README 첫 화면에는 안경, Rokid, Agora를 쓰지 않습니다.
