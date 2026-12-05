# Akasha (Godot 4.7)

자동 전투 + 레벨업 증강 3택1 서바이벌. 규칙의 원본은 HTML 프로토타입이고, 여기로 1:1 이식했다.

- `src/data.gd` 증강·적·보스 수치
- `src/sim.gd` 게임 로직 (화면 없음, 시드 고정 가능). 일반·방치 모드와 점검 도구가 모두 이것을 돌린다
- `src/main.gd` 화면·HUD·카드 UI, 일반/방치 모드

실행: `godot --path .`  (F 배속, A 자동 선택, 1~6 카드, R 다시 뽑기)

점검: `godot --headless --path . -s tools/check.gd` → 자동 선택으로 판을 끝까지 돌리고, 적 1200마리 3배속 부하를 잰다. `CHECK OK`가 나와야 한다.

스크린샷: `AKASHA_SHOT=out.png AKASHA_SHOT_T=300 [AKASHA_SHOT_SEED=2] [AKASHA_SHOT_PICK=1] godot --path . --resolution 1280x720`
