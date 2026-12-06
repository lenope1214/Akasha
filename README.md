# Akasha (Godot 4.7)

자동 전투 + 레벨업 증강 3택1 서바이벌. 규칙의 원본은 HTML 프로토타입이고, 여기로 1:1 이식했다.

- `src/data.gd` 증강·적·보스 수치
- `src/sim.gd` 게임 로직 (화면 없음, 시드 고정 가능). 일반 모드(10분 판)와 방치(끝없는 스테이지, `idle`이 있을 때)를 같이 돌린다
- `src/idle.gd` 방치 진행: 스테이지, 골드 무한 강화, 환생(기억), 각인, 오프라인 보상
- `src/main.gd` 화면·HUD·카드 UI. 메인 화면이 방치, 일반 모드는 거기서 들어가는 도전 판. 조각 상점(영구 강화·자동 선택 성향)
- `src/sfx.gd` 프로토타입의 합성 효과음을 시작 시 WAV로 생성
- `assets/fonts` Pretendard (OFL), 웹에서도 한글이 나오게 내장

실행: `godot --path .` 또는 `run_mac.command` / `run_windows.bat` 더블클릭 (Godot 4.7 필요)  (F 배속, A 자동 선택, 1~6 카드, R 다시 뽑기)

점검: `godot --headless --path . -s tools/check.gd` → 자동 선택으로 판을 끝까지 돌리고, 적 1200마리 3배속 부하를 잰다. `CHECK OK`가 나와야 한다.

방치 밸런스: `godot --headless --path . -s tools/idle_balance.gd` → 손 안 대고 45분 돌린 스테이지·골드·사망 수를 3분마다 찍는다.

스크린샷 (`AKASHA_SHOT_T`가 `menu`면 상점, `idle400`이면 방치 400초 뒤; 저장 파일은 건드리지 않음): `AKASHA_SHOT=out.png AKASHA_SHOT_T=300 [AKASHA_SHOT_SEED=2] [AKASHA_SHOT_PICK=1] godot --path . --resolution 1280x720`

빌드 (결과는 `build/`, 저장소에는 안 올림):
- 웹: `godot --headless --path . --export-release "Web"` → `build/web/` 를 아무 정적 서버로 올리면 됨 (스레드 없는 빌드라 특수 헤더 불필요)
- Mac: `--export-release "macOS"` → `build/mac/Akasha.zip` (서명 안 됨: 처음 열 때 우클릭 → 열기)
- Windows: `--export-release "Windows"` → `build/windows/Akasha.exe`
- Android: `--export-debug "Android APK"` → `build/android/Akasha.apk` (디버그 키)
