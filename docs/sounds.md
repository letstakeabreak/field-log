# Rounds 렌즈 효과음

렌즈의 상태가 바뀔 때마다 짧은 소리를 함께 냅니다. 화면을 보지 않아도 상태를 알 수 있게 하려는 접근성 장치입니다. 아이콘은 항상 소리와 짝을 이룹니다. 파일은 `examples/agent/assets/sounds/`에 둡니다. 코드로 합성한 소리는 쓰지 않습니다(Web Audio 오실레이터, numpy, sox 모두 제외). ElevenLabs Sound Effects나 CC0 녹음만 쓰고, 파일마다 출처를 이 표에 적습니다.

| 파일         | 렌즈 상태                    | 소리                                                 | 길이       | 출처                                                                                     |
| ------------ | ---------------------------- | ---------------------------------------------------- | ---------- | ---------------------------------------------------------------------------------------- |
| lock.wav     | 고리가 그려짐(읽는 중)       | 부드러운 틱                                          | 400ms 이하 | ElevenLabs Sound Effects (eleven_text_to_sound_v3), 2026-12-06 생성, ffmpeg로 0.4초 자름 |
| in-range.wav | 정상                         | 올라가는 두 음 차임                                  | 400ms 이하 | ElevenLabs Sound Effects (eleven_text_to_sound_v3), 2026-12-06 생성, ffmpeg로 0.4초 자름 |
| over.wav     | 초과                         | 낮은 이중 펄스. 3초 동안 답이 없으면 한 번 더 냅니다 | 400ms 이하 | ElevenLabs Sound Effects (eleven_text_to_sound_v3), 2026-12-06 생성, ffmpeg로 0.4초 자름 |
| done.wav     | 신고 완료                    | 맑은 완료 차임 한 번                                 | 400ms 이하 | ElevenLabs Sound Effects (eleven_text_to_sound_v3), 2026-12-06 생성, ffmpeg로 0.4초 자름 |
| pencil.wav   | 정정 저장                    | 연필 딸깍 소리                                       | 400ms 이하 | ElevenLabs Sound Effects (eleven_text_to_sound_v3), 2026-12-06 생성, ffmpeg로 0.4초 자름 |
| error.wav    | 연결 실패, 재시도, 읽지 못함 | 내려가는 음                                          | 400ms 이하 | ElevenLabs Sound Effects (eleven_text_to_sound_v3), 2026-12-06 생성, ffmpeg로 0.4초 자름 |

듣는 중을 알리는 짧은 열림 클릭은 아직 넣지 않았습니다. 착용자가 말하기 시작한 순간을 알려 주는 신호가 렌즈 쪽에 없기 때문입니다.

정상 범위의 값도 음성이 항상 읽습니다("P-1 reads 3.5 bar. Fine."). 그래서 저시력 사용자를 위한 별도의 음성 상세 모드를 따로 켤 필요가 없습니다.
