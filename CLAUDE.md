
## 프로젝트 기본

- Godot 4.7.2, GL Compatibility. 실행 파일: `C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe` (에디터는 같은 폴더의 `Godot_v4.7.2-stable_win64.exe`. 이전 4.7.1은 `C:\Tools\Godot\4.7.1\`에 보관)

## VFX workflow

VFX 작업 전 [공용 작업 안내](../DesktopIdleRacing/docs/VFX_EXPORT_PACKAGE_V1.md#shared-vfx-workflow)를 읽는다.

## Claude 작업 안내 (2026-12-13 정리)

Game = `C:\GodotProjects\DesktopIdleRacing`. 9~10월은 주로 Codex가 만들었고(`docs/handoffs/`), 11월부터 Claude가 생성 스크립트로 만든다. 처음 읽을 것: `docs/TALENT_VFX_GUIDELINES.md`(특히 9절 2026-12-13 보충), `docs/VFX_SCHEMA_V1.md`, `docs/contracts/`.

**원칙(2026-12-14 지훈): 모든 효과는 NPC와 플레이어가 똑같이 나온다.** 배포 package에 `HERO` 레이어를 두지 않는다(지침 9절).

### 폴더
- `src/`: `app/vfx_preset_pipeline.gd`(decode→normalize→validate), `model/`(schema·validator), `editor/`(화면), `preview/`(차량 미리보기·renderer), `export/`(compiler·writer), `performance/`(LOD).
- `presets/examples/<id>.vfx.json`: 원본 preset. `exports/packages/<id>/`: `manifest.json`·`runtime/vfx_runtime_definition_v2.json`·`source/`·`assets/*.png`.
- `assets/vfx/<name>.png`: 실제 텍스처(논리 id `fx.<name>`). `schemas/vfx_schema_v1.json`: enum·입력 정의. `config/`: export·성능 정책.
- `tools/*_preset_generator.gd`: preset 생성 스크립트, `tools/*_art_prep.gd`: PNG 가공.

### preset 만들기
- **생성 스크립트 방식을 쓴다**(값을 코드로 남겨 다시 만들 수 있음). 예: `tools/wheel_to_wheel_preset_generator.gd`(`_write`가 `VfxPresetPipeline.build_document_from_value`로 VALID/INVALID 출력).
- 실행: `& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path <Studio> --script res://tools/<name>_preset_generator.gd` → `presets/examples/`에 씀(export는 안 함).
- 에디터 화면은 확인용으로 쓴다.

### 미리보기·캡처
- Studio에는 명령줄 캡처가 없다. **실제 경기 크기 확인은 Game 쪽 probe로 한다**: `tests/vfx/manual/*GameProbe.gd`(`NightVisionGameProbe.gd` 상속, `--active=N --capture --motion --world-trail --capture-at=` 등). Game에서 `tools/Run-GameTest.ps1 -ScriptUri res://tests/vfx/manual/<Probe>.gd -GodotUserArguments '--active=8','--capture'`(격리 APPDATA, 창 모드). PNG는 `%TEMP%\night_vision_game_check`.
- 경기 크기: 소스 캔버스 256×512 → 화면 약 24×49 px(배율 약 0.09, `profiles/preview/game_display_scale_v1.json`). 텍스처는 굵은 형태·높은 대비로, 잔무늬는 사라진다.

### export와 Game 반영
- `src/export/vfx_export_service.gd::export_saved_source(path, REPLACE_EXISTING)` → `exports/packages/<id>/`. 명령줄 export 스크립트는 저장소에 없으니 작은 SceneTree 스크립트로 부른다(`validate_saved_source`는 쓰지 않고 검사만).
- Game 반영: 폴더를 그대로 `Game/assets/vfx/packages/<id>/`로 복사(manifest의 크기·sha256 검사가 있어 파일을 따로 고치지 않는다) → 새 id는 `Game/data/vfx/vfx_package_catalog.json`의 `package_ids`에 추가 → 연결 코드(부스트 `StandardBoostVfxIntegrationController`, 헤드라이트 `HeadlightVfxIntegrationController`, 재능 `RaceAbilityVfxIntegrationController.ABILITY_PRESET_IDS`).

### 시험
- `--headless --path <Studio> --script res://tests/run_<preview|contract|editor|export|export_contract|export_writer|performance>_tests.gd`. 끝줄 `..._ASSERTIONS=n FAILURES=n`.
- 시험 하나만 고르는 옵션은 없다. 재능별 시험은 `tests/preview/test_<talent>_authoring.gd`(`static func run(t)`), 하나만 돌릴 때는 임시 SceneTree 실행기를 scratch에 만든다.

### Studio vs Game 지원 (2026-12-13 기준)
| 항목 | Studio Preview | Game |
|---|---|---|
| TEXTURED_SPRITE, PARTICLE, RING, GLOW, CURVE_FLOW, LINK_STRIP | 됨 | 됨 |
| TRAIL, SHIELD | 됨 | **없음**(preflight 거부) |
| space_mode | 전부 | VEHICLE_LOCAL, PARTICLE만 VEHICLE_FOLLOW_WORLD_TRAIL(UNDER_VEHICLE), **WORLD_AREA**(2026-12-14 연출 2차: 모든 층이 WORLD_AREA인 package만, Game `VfxService.start_world_effect`로 트랙 위치에 시작. 이미지·입자·GLOW·RING만. 단위는 월드 px) |
| render_plane / blend | 전부 | UNDER/OVER_VEHICLE, WORLD(WORLD_AREA만), ALPHA/ADDITIVE |
| 모듈레이션 대상 | 위치·크기·회전·불투명도·bend·sag | 같음. **색 대상 없음**(색은 레이어 고정 `color_rgba`) |
| importance | CORE/DETAIL/EXTRA(+HERO, 2026-12 추가) | 불러오기만 함. HERO는 플레이어 차에서만 만듦 — 배포 package에서는 쓰지 않음(아래 원칙) |
| 입력 | `x_vfx_runtime_inputs` 전부 | 차량 공급: speed_normalized, longitudinal_load, turn_rate_normalized, boost_active, drift_active, battle_engaged(+brake_active 예정) |

### 주의
- Studio Preview 성공 ≠ Game 지원. Game loader → `VfxRendererFactory` preflight → renderer → 연결을 따로 확인한다.
- `sort_order`는 호스트 안 순서일 뿐 전역이 아니다(눈 wake 위는 Game `world_above_weather_wake` 옵션).
- 월드 잔류 PARTICLE은 실제 주행 속도·차 배율에서만 간격·이음새가 보인다(고정 차 preview로 판단하지 않는다).
- 순간 효과 package도 END > 0. TEXTURED_SPRITE는 END에서 서서히 줄이기 어렵다(파이널 랩은 PARTICLE 복사본으로 처리).
- 휘는 분사는 옆 여백이 필요하다(꼬리가 최대 약 80 px 이동).
- `LINEAR_PHASE`는 주기마다 0으로 돌아간다(Game `fposmod`). 오래 켜 두는 LOOP에는 START 곡선용 시간 값을 쓰지 않는다(결승 게이트는 LOOP를 고정 밝기 + OSCILLATOR로).
- GLOW에는 모듈레이션을 걸 수 없다(검사 거부). 서서히 꺼지는 빛은 `fx.talent_impact_aura` 스프라이트로(`tools/race_flow_preset_generator.gd`).
- WORLD_AREA 층에는 `anchors`를 넣지 않는다(빈 배열도 검사 거부).
- `AGENTS.md`는 Codex용이라 고치지 않는다. 같은 파일을 Codex와 동시에 고치지 않는다.
