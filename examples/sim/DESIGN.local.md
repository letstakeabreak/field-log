# Rokid Glasses Simulator 디자인 가이드라인

기준 문서는 miro-design의 `WEB_DESIGN.md`입니다. 이 파일은 시뮬레이터에서만 다른 값과, 이 도구에 맞춘 규칙을 적습니다. 여기에 없는 값은 기준 문서를 따릅니다.

## 1. 디자인 계약 (확인할 수 있는 문장)

| 번호 | 결정 | 근거 | 확인 방법 |
|---|---|---|---|
| 1 | 주인공은 렌즈 화면입니다. 무대가 창 폭의 2/3 이상을 차지하고, 조작부는 오른쪽 한 줄(320px)뿐입니다 | Xcode Simulator와 Reality Composer Pro는 기기 화면이 창의 대부분이고 조작은 한쪽 패널에 모입니다 | 1440px에서 무대 폭이 960px 이상 |
| 2 | 조작은 여섯 가지뿐입니다: 화면 고르기, 보기 전환, 통화 시작과 종료, 사진 찍기, 시야 고르기, 장면 점프 | 꼭 필요한 조작만 둔다는 사용자 지시 | 화면에 이 여섯 가지와 보조 스위치 1개 외의 컨트롤이 없음 |
| 3 | accent 면은 화면에 하나(통화 버튼)입니다 | 기준 문서 1.7, 10장 폰 레스토프 | accent 배경 요소를 세면 1개 |
| 4 | 브라우저 기본 컨트롤이 없습니다. 메뉴, 구간 선택, 스위치, 아이콘, 파비콘을 직접 만듭니다 | 기준 문서 8장, 사용자 지시 | 소스에 `<select>`, 기본 체크박스 모양, 외부 아이콘 폰트가 없음 |
| 5 | 녹색 `#40FF5E`는 렌즈 안과 3D 안경 렌즈에만 씁니다. 도구 UI는 무채색과 accent 파랑만 씁니다 | 안경 화면과 도구를 한눈에 구분 | 패널 CSS에 녹색 값이 없음 |
| 6 | 상태는 색만으로 알리지 않습니다. 점 표시 옆에 문장을 둡니다 | 기준 문서 micro-interaction 규칙 | 통화 상태 표시에 글자가 항상 있음 |

## 2. 덮어쓰는 토큰 (다크 고정)

도구는 어두운 현장 화면과 녹색 렌즈를 보는 용도라 다크 한 가지만 둡니다.

| 토큰 | 값 | 용도 |
|---|---|---|
| `bg` | `#000000` | 창 배경, 무대 |
| `surface` | `#1C1C1E` | 패널 묶음, 버튼, 메뉴 |
| `surface/raised` | `#2C2C2E` | 구간 선택의 선택된 칸, hover |
| `text/primary` | `#F5F5F7` | 제목, 본문 |
| `text/secondary` | `#A1A1A6` | 설명, 단축키 |
| `divider` | `#38383A` | 패널 경계, 목록 사이 |
| `accent` | `#2F7CF6` | 통화 버튼, 포커스 |
| `danger` | `#FF453A` | 통화 종료 버튼 글자, 오류 문장 |
| `lens` | `#40FF5E` | 렌즈 안과 3D 렌즈만 |

- 글자: `body` 16px, `caption` 14px, 패널 묶음 제목 `h2` 대신 16px SemiBold(패널 폭이 320px이라 24px 제목은 쓰지 않습니다). 대문자 변환 없음.
- 간격: 패널 안쪽 여백 16px, 묶음 안 8px, 묶음 사이 32px.
- 반경: 컨트롤 12px, 무대의 시야 프레임 18px, 키캡 8px.
- 누를 수 있는 것은 높이 44px 이상.

## 3. 배치

- 도구 막대(56px, 아래 1px divider): 왼쪽에 계기 글리프와 이름, 그 옆 화면 메뉴. 오른쪽에 통화 상태 문장과 통화 버튼.
- 무대: 카메라 시야 프레임(16:10, 원본 비율 유지) 가운데에 렌즈(480x352)를 겹칩니다. 계기 이미지를 고르면 렌즈는 시야 오른쪽으로 옮기고 768px 미만에서는 시야 아래에 둡니다. 마지막 AI 문장은 무대 아래에 놓습니다.
- 도구 막대 가운데에 보기 전환(구간 선택): Glasses(실제 안경 3D 모델을 무대 전체에, 드래그로 회전, 렌즈가 켜지면 오른쪽 도파관 영역이 녹색으로 켜짐)와 Wearer view(착용자 시야 위에 렌즈 화면).
- 3D 모델은 `3d_glasses/tripo_v2/rokid_glasses_v3.blend`를 12만 면 목표로 줄여 Draco로 내보낸 `glasses.glb`(569KB)입니다. 상자로 만든 임시 모델은 쓰지 않습니다.
- 패널(320px): 시야, 장면, 보고서 순서. 1068px 미만에서는 패널이 무대 아래로 내려갑니다.

## 4. 컴포넌트

| 이름 | 모양 | 키보드와 낭독 |
|---|---|---|
| 메뉴(화면 고르기) | surface 버튼에 현재 이름과 아래 화살표 글리프, 누르면 surface 목록이 뜸(그림자 `0 4px 16px rgba(0,0,0,0.08)` 대신 다크에서는 1px divider) | `aria-haspopup=listbox`, 위아래 화살표, Enter, Esc |
| 구간 선택(시야) | surface 띠 안에 같은 폭 칸, 선택 칸은 surface/raised | `role=radiogroup`, 좌우 화살표 |
| 스위치(자르기 안내선) | 44x26 알약, 켜짐은 text/primary 손잡이와 accent 아닌 surface/raised 배경에 체크 글리프 | `role=switch`, Space |
| 장면 줄 | 왼쪽 키캡 숫자, 장면 이름 한 줄, 선택된 줄은 surface/raised와 체크 글리프 | 버튼, 숫자 키 1부터 6 |
| 통화 버튼 | 알약 48px, 시작은 accent, 통화 중에는 surface 배경과 danger 글자 "End call" | 버튼 |
| 사진 버튼 | 보조 버튼, 카메라 글리프와 "Take photo", 통화가 없으면 비활성 | Enter |

아이콘은 이 폴더의 인라인 SVG(선 굵기 1.75, 24px 격자)만 씁니다.

## 5. 상태와 문구

| 상태 | 표시 |
|---|---|
| 통화 없음 | 회색 점, "Not connected". 장면을 누르면 각본대로 보여 줍니다 |
| 연결 중 | 깜빡임 없는 반쯤 찬 점, "Connecting…" |
| 통화 중 | 꽉 찬 점, "Live. The AI can hear you." |
| 통화 실패 | danger 문장 "Could not start the call. Check the server and try again." |
| 카메라 권한 없음 | 시야 프레임 안 문장 "Camera is off. Pick a gauge below, or allow camera access." |
| AI 문장 없음 | "The AI's words appear here." |
| 사진 전송 중과 실패 | "Sending photo…", "Photo did not send. Try again." |

## 6. 모션

- 장면 전환과 메뉴 열림 200ms ease-out. 3D 안경은 자동으로 돌지 않습니다(주의를 끌 뿐 상태를 알리지 않음). 드래그로만 돌리고, 놓으면 감속하며 멈춥니다.
- `prefers-reduced-motion: reduce`이면 전환을 끕니다.

## 7. 화면을 추가하는 사람을 위한 규칙

- 렌즈 화면은 480x352, 검정 배경(실물에서는 투명), `#40FF5E` 한 색과 그 투명도만 씁니다. 선 1px, 반경 4px와 6px(공식 `aiui_ref/design/monochrome/design-system-green.md`).
- 기능마다 `SIM_FLAGS`에 한 줄을 적으면 장면 줄과 숫자 키, `#flag=` 주소가 자동으로 생깁니다.
