# C5 발표 이미지

2026년 12월 6일 11시 30분에 확정한 7장 구성을 따릅니다. 파일명 열에서 링크가 있는 파일은 이 폴더에 있습니다. 인계 표시는 조립에 필요한 파일의 제안 이름입니다.

| 장 | 파일명 | 생성 여부 | 출처 |
|---|---|---|---|
| 1 표지 | `01-cover-lens.png`, `01-cover-icon.png`, `01-cover-qr.png` | 인계 | A1 실기기에서 대표 렌즈 화면 캡처. 발표 편집 담당에게 공식 앱 아이콘 원본과 최종 접속 주소의 QR 요청 |
| 2 문제 정의 | [02-problem-a.png](02-problem-a.png), [02-problem-b.png](02-problem-b.png) | AI 생성, 발표에는 1장 사용 | 기본 이미지 생성 도구. A안은 공장 기계실, B안은 빌딩 기계실. [생성 프롬프트](prompts.md) |
| 3 해결 방안 | [render_v3.png](render_v3.png), `03-verdict-normal.png`, `03-verdict-alert.png` | 기존 렌더 재사용, 판정 화면 인계 | `~/offload/field-log-assets/render_v3.png` Blender 원본. 정상과 이상 판정 화면은 A1 실기기에서 캡처 |
| 4 이용 과정 | `04-view.png`, `04-listen.png`, `04-attach.png`, `04-report.png` | 인계 | A1 실기기에서 보기, 듣기, 사진 첨부, 보고서 순서로 렌즈 화면 네 컷 캡처 |
| 5 작동 구조 | `05-architecture.svg` | Figma 작업 인계 | 발표 편집 담당. 안경 카메라, RTM, 서버, ConvoAI, logReading, /report를 실제 흐름에 맞춰 표시한 뒤 Figma에서 내보내기 |
| 6 실측 검증 | `06-eval-result.png`, `06-report.png` | 인계 | C3 채점 출력의 정답 수와 전체 건수, 실제 판정 소요 시간, A1의 `/report` 화면 |
| 7 맺음 Bento | `01-cover-icon.png`, `01-cover-qr.png`, `03-verdict-normal.png` 또는 `03-verdict-alert.png`, `04-attach.png`, `06-report.png` | 앞 장 자료 재사용 | 1장 표지, 3장 판정, 4장 사진 첨부, 6장 보고서의 같은 원본 |

확정 장 구성은 `~/offload/field-log-assets/chapters.md`에 있습니다. 1장, 3장부터 7장까지의 [배치 두 안](prompts.md#장별-배치-두-안)은 지정된 자료로 조립합니다. 4장은 실기기 화면 네 컷에 집중하도록 별도 배경을 생략했습니다.

2장에는 A안을 우선 권합니다. 점검원의 시선, 양손을 차지한 소품, 압력계를 한 화면에서 쉽게 찾을 수 있습니다. 두 사진 모두 1664 × 936 PNG입니다. Figma에서 하단에 출처 각주 **AI 생성 현장 재현 이미지**를 얹습니다.

6장에는 실제 측정 기록에서 가져온 값만 사용합니다. 제품 렌더와 기준 사진의 색 차이는 [고증표](고증표.md)에 기록했습니다.
