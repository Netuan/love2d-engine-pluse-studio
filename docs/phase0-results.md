# Phase 0 — Kết quả & bằng chứng (Love2D Engine · Pluse Studio)

> Cập nhật: 27/12/2026 (UTC+7). Chỉ ghi những gì đã chạy thật; phần chưa kiểm chứng được ghi rõ là **chưa có bằng chứng**.

## Tóm tắt trạng thái

| Hạng mục | Trạng thái | Ghi chú |
|---|---|---|
| P0.0 Git repo riêng | **PASS** | Repo private `Netuan/love2d-engine-pluse-studio`; `gh auth login` device flow OK (account `Netuan`, scopes `gist,read:org,repo,workflow`); đã push `main`. |
| P0.1 Môi trường | **PASS (local)** | Có Lua/LuaJIT/Node/Python/git/gh; thiếu Flutter/Dart/Java/Android SDK/love → build qua GitHub Actions. |
| P0.2 Khung thư mục | **PASS** | `app/`, `editor/`, `native/`, `docs/`, `tools/`, `.github/workflows/`, `.pluse/`. |
| P0.3 GitHub API (SHA + conflict) | **PASS** | `verify_phase0.mjs --repo Netuan/love2d-engine-pluse-studio --models`: tạo/sửa/xoá file kèm SHA OK; ghi với SHA cũ bị từ chối HTTP 409. |
| P0.4 Presence + ETag | **PASS (probe)** | Đã tạo branch `presence` + `presence/Netuan.json`; probe `If-None-Match` nhận `304 Not Modified`. Test 2 account thật vẫn chờ collaborator. |
| P0.5 AI provider | **PARTIAL** | Đã chốt OpenRouter mặc định + BYOK presets; đã viết `OpenAiCompatibleProvider`; catalog công khai 496 model/18 free đã probe; chưa gọi completion thật (chờ API key). |
| P0.6 GitHub Actions | **PASS (Lua CI)** | `Lua CI (Lint & Unit Tests)` run 52107260207 thành công trên `main` (lint 5 file, test LuaJIT & Lua 5.1). |
| P0.7 Flutter + LÖVE native | **PARTIAL** | `Build Android APK` run 52107787998 thành công: `flutter analyze` sạch, APK debug 87.1 MB tải về kiểm tra (AndroidManifest + 5 dex + flutter_assets). Runner vẫn mock, **chưa nhúng love-android thật**. |

## 1. B1 — Kiểm tra local

### Lệnh đã chạy & kết quả

- `bash tools/check_env.sh`
- `python3 tools/lua_lint.py native/template tests`
- `lua tools/run_lua_tests.lua` (Lua 5.1) và `luajit tools/run_lua_tests.lua` (LuaJIT)
- `node tools/verify_phase0.mjs --dry-run`
- `node tools/verify_phase0.mjs --models`

## B1 — Kiểm tra local (chạy 2026-12-27)

### Môi trường
```

-- Available / Missing Tools --
  [MISSING] flutter   
  [MISSING] dart      
  [MISSING] java      
  [MISSING] javac     
  [MISSING] gradle    
  [MISSING] adb       
  [MISSING] love      
  [OK]      lua        /data/user/0/ai.antigem/files/usr/bin/lua
  [OK]      luajit     /data/user/0/ai.antigem/files/usr/bin/luajit
  [MISSING] luacheck  
  [MISSING] busted    
  [OK]      node       /data/user/0/ai.antigem/files/usr/bin/node
  [OK]      npm        /data/user/0/ai.antigem/files/usr/bin/npm
  [OK]      pnpm       /data/user/0/ai.antigem/files/usr/bin/pnpm
  [OK]      python3    /data/user/0/ai.antigem/files/usr/bin/python3
  [OK]      git        /data/user/0/ai.antigem/files/usr/bin/git
  [OK]      gh         /data/user/0/ai.antigem/files/usr/bin/gh

-- Versions --
  Lua 5.1.5  Copyright (C) 1994-2012 Lua.org, PUC-Rio
  LuaJIT 2.1.1794386141 -- Copyright (C) 2005-2026 Mike Pall. https://luajit.org/
  node v26.13.1
  pnpm 12.22.0
  Python 3.14.10
  gh version 2.105.0

-- GitHub Auth --
  You are not logged into any GitHub hosts. To log in, run: gh auth login
```

### Lua lint
```
Lua lint engine: luajit -bl
PASS native/template/conf.lua
PASS native/template/main.lua
PASS native/template/src/pluse_math.lua
PASS tests/test_pluse_math.lua
PASS tools/run_lua_tests.lua

Summary: 5 file(s), 0 error(s), 0 warning(s)
```

### Lua unit tests (Lua 5.1)
```
Runtime: Lua 5.1
PASS tests/test_pluse_math.lua :: clamp handles reversed bounds
PASS tests/test_pluse_math.lua :: clamp keeps value inside bounds
PASS tests/test_pluse_math.lua :: distance computes 3-4-5 triangle
PASS tests/test_pluse_math.lua :: lerp interpolates and clamps t
PASS tests/test_pluse_math.lua :: step_ring expands and expires

Summary: 5 total, 5 passed, 0 failed
```

### Lua unit tests (LuaJIT)
```
Runtime: LuaJIT 2.1.1794386141
PASS tests/test_pluse_math.lua :: clamp handles reversed bounds
PASS tests/test_pluse_math.lua :: clamp keeps value inside bounds
PASS tests/test_pluse_math.lua :: distance computes 3-4-5 triangle
PASS tests/test_pluse_math.lua :: lerp interpolates and clamps t
PASS tests/test_pluse_math.lua :: step_ring expands and expires

Summary: 5 total, 5 passed, 0 failed
```

### Phase 0 verifier dry-run
```
[INFO    ] Phase 0 verifier dry-run — No live GitHub calls executed.

Checks implemented:
  1. GitHub Auth (/user)
  2. Contents API create -> update -> stale SHA 409 conflict
  3. Branch `presence` ETag polling (304 Not Modified)
  4. AI model catalog (OpenRouter public; GitHub Models retired 2026-07-30)

To run live:
  GITHUB_TOKEN=<pat> node tools/verify_phase0.mjs --repo <owner>/<repo> --models
  node tools/verify_phase0.mjs --models   # AI catalog only (no token)
```

### OpenRouter catalog (public, không cần key)
```
[PASS    ] AI catalog (OpenRouter) — 496 models (18 free) — public, no key needed
[INFO    ] AI chat probe — Set OPENROUTER_API_KEY to test a real completion after provider is chosen
```

## 2. Editor preview — sửa lỗi & tối ưu hiệu năng (27/12/2026)

### Thay đổi đã làm (trong `editor/index.html`, bundle lại `editor/pluse-studio-preview.html`)

- **Incremental syntax highlighting**: mỗi lần gõ chỉ tokenize lại các dòng có text thay đổi; giữ nguyên DOM node các dòng không đổi (không còn `codeHighlight.innerHTML = html` toàn bộ mỗi phím).
- **Incremental gutter**: thêm/xóa dòng chỉ thêm/xóa đúng `.gn` tương ứng; có dòng mới thì không rebuild cả cột số.
- **Bỏ đo layout khi tắt word wrap**: khi wrap OFF, không gọi `getBoundingClientRect` cho từng dòng nữa (CSS `height: var(--code-lh)` lo); khi wrap ON chỉ đo dòng thay đổi (batch đọc trước, ghi sau), đo lại toàn bộ khi bật wrap/resize/đổi file/font.
- **Không rebuild tab mỗi phím**: `renderTabs()` bỏ qua nếu chữ ký tab/active/dirty không đổi; `updateSaveIndicator` chỉ ghi DOM khi giá trị đổi.
- **Giảm cấp phát khi tính vị trí con trỏ**: `getCursorLineInfo` đếm `\n` bằng vòng lặp, không `slice + split` cả đoạn trước con trỏ.
- **Autocomplete có giới hạn**: chỉ quét token trong vùng ±8.000 ký tự quanh con trỏ thay vì regex toàn bộ buffer; phần prefix chỉ cắt tối đa 80 ký tự cuối.
- **Tính `maxCols` nhanh hơn**: dùng `line.length` + đếm tab thay vì `charCodeAt` từng ký tự.
- Thêm bộ đếm `window.__plusePerf` (`syncs`, `fullHighlights`, `linesHighlighted`, `gutterRowsAdded`, `gutterRowsRemoved`, `lastSyncMs`) để đo hiệu năng.

### Bằng chứng smoke test DOM (jsdom 31.3.0, node v26.13.1)

Lệnh: `node perf_smoke.js` (chạy trong thư mục tạm ngoài repo, dùng bản `editor/pluse-studio-preview.html` đã bundle — 134.848 bytes, 0 external script).

Kết quả chính (rút gọn JSON thật):

```json
{
  "errors": [],
  "initial": {
    "inputLines": 50, "highlightLines": 50, "gutterLines": 50,
    "gutterInlineHeightEmpty": true,
    "perf": { "syncs": 1, "fullHighlights": 1, "linesHighlighted": 50, "gutterRowsAdded": 49 }
  },
  "singleLineEdit": {
    "fullHighlightsDelta": 0, "linesHighlightedDelta": 1,
    "sameHeadNodeReused": true, "line10HasCommentToken": true,
    "lineCounts": [50, 50, 50]
  },
  "appendLine": {
    "fullHighlightsDelta": 0, "gutterRowsAddedDelta": 1,
    "lineCounts": [51, 51, 51],
    "lastLineHtml": "<span class=\"tok-kw\">local</span> yy = <span class=\"tok-num\">1</span>"
  },
  "deleteLine": {
    "fullHighlightsDelta": 0, "gutterRowsRemovedDelta": 1,
    "lineCounts": [50, 50, 50]
  },
  "wrapOn": {
    "wrapClass": true, "fullHighlightsDelta": 1, "gutterHasInlineHeights": true, "gutterLines": 50
  },
  "wrapEdit": {
    "fullHighlightsDelta": 0, "linesHighlightedDelta": 1,
    "editedRowHeight": "36px", "otherRowHeightUnchanged": "18px"
  },
  "wrapOff": { "wrapClass": false, "gutterInlineHeightsCleared": true },
  "errorState": { "status": "L1: unclosed 'if'", "clErrors": [1], "gnErrors": [1] },
  "errorCleared": { "clErrors": 0, "gnErrors": 0 },
  "autocomplete": {
    "positioned": { "open": true, "top": "auto", "bottom": "38px", "items": 8 },
    "dragScrollTop": 40, "stillOpen": true
  },
  "tabSwitch": {
    "tabsFound": 2, "fullHighlightsDelta": 1, "lineCounts": [14, 14, 14],
    "active": { "cl": 1, "gn": 1 }, "clErrors": 0, "gnErrors": 0
  }
}
```

Kiểm tra tĩnh: `python3 tools/bundle_editor.py` OK (0 external script); script inline preview giống hệt source; `node --check` OK.

> Lưu ý: jsdom không đo layout/render thật (số liệu `lastSyncMs` trong jsdom không đại diện máy thật). Cần đo lại trên WebView/điện thoại thật khi có APK.

## 3. AI provider — chốt & adapter (27/12/2026)

- **Quyết định:** OpenRouter là provider mặc định + preset BYOK dùng chung 1 adapter OpenAI-compatible: `openrouter`, `gemini`, `openai`, `deepseek`, `groq`, `ollama`, `custom`.
- **Code:** `app/lib/services/ai/ai_provider.dart`
  - `OpenAiCompatibleProvider`: `chat()`, `streamChat()` (SSE `data:`/`[DONE]`, usage token), `listModels()` (parse `context_length`, nhận diện `:free`/pricing 0), map lỗi HTTP → `AiProviderException(statusCode, body)`.
  - `AiPreset` + `AiProviders.openAiCompatible(...)`; key lấy từ callback (sẽ nạp từ `flutter_secure_storage`), không hardcode.
  - Đã xóa `GitHubModelsProvider` (endpoint retired 30/07/2026).
- **Chưa kiểm chứng:** chưa compile/analyze được do môi trường không có `dart`/`flutter`; chưa gọi completion thật do chưa có `OPENROUTER_API_KEY` (sẽ chạy khi CI hoặc khi có key).

## 4. Git repo riêng & GitHub live (27/12/2026)

- **Auth:** `gh auth login` device flow thành công; tài khoản `Netuan`, scopes `gist, read:org, repo, workflow`; `gh auth setup-git` đã cấu hình credential cho HTTPS.
- **Repo:** private `Netuan/love2d-engine-pluse-studio` (https://github.com/Netuan/love2d-engine-pluse-studio), nhánh mặc định `main`, đã push code local.
- **Probe live:** `GITHUB_TOKEN="$(gh auth token)" node tools/verify_phase0.mjs --repo Netuan/love2d-engine-pluse-studio --models`
  ```
  [PASS] GitHub auth — login=Netuan
  [PASS] SHA conflict detection — stale SHA correctly rejected with HTTP 409
  [PASS] Presence ETag polling — 304 Not Modified saved rate-limit quota
  [PASS] AI catalog (OpenRouter) — 496 models (18 free) — public, no key needed
  ```
  - Đã tạo branch `presence` + commit `presence/Netuan.json`.
  - Lưu ý: các probe tạo/sửa/xoá file probe để lại commit `[probe] ...` trên `main` (file đã xoá sạch, lịch sử còn commit — chấp nhận được ở Phase 0).
- **Lua CI:** run 52107260207 `success` — job `lua-verify` pass (lint 5 file, test LuaJIT + Lua 5.1).
- **Android CI:** run 52107787998 `success` — các bước `flutter pub get`, `flutter analyze` (0 issue), `flutter build apk --debug`, upload artifact đều pass.
  - Tải artifact `pluse-studio-android-debug` → `app-debug.apk` **87.1 MB**, 151 entries, có `AndroidManifest.xml`, 5 `.dex`, 9 `assets/flutter_assets/*`.
  - Sửa cần thiết đã làm trong CI: xoá `test/widget_test.dart` mặc định của `flutter create` (tham chiếu `MyApp`), nâng AGP sinh tự động `8.1.0 → 8.2.2` vì `webview_flutter 4.10` kéo `androidx.webkit:1.14.0` yêu cầu AGP ≥ 8.1.1.
  - **Chưa test APK trên máy thật** (chưa cài/chạy); runner vẫn là mock, chưa nhúng LÖVE native.

### 4.1. Sửa lỗi APK test máy thật (28/12/2026)

- **Lỗi:** mở tab Code thấy trắng, app lag.
- **Nguyên nhân trắng:** `pubspec.yaml` khai báo asset `../editor/index.html` (Flutter không đóng gói đường dẫn ra ngoài package) → APK không có `editor/index.html`; WebView `loadFlutterAsset('../editor/index.html')` thất bại. Xác nhận bằng cách liệt kê `assets/flutter_assets/` trong APK cũ: không có file editor nào.
- **Sửa trắng:** `tools/bundle_editor.py` xuất thêm bản tự chứa `app/assets/editor/index.html` (134,848 bytes, bridge inline); `pubspec.yaml` chỉ khai báo `assets/editor/index.html`; `EditorScreen` dùng `loadFlutterAsset('assets/editor/index.html')`; workflow chạy `python3 tools/bundle_editor.py` trước khi build.
- **Nguyên nhân lag:** APK debug (JIT, chưa AOT, kèm debug overhead). Chuyển CI sang `flutter build apk --release`.
- **Sửa CI release:** `android.enableJetifier=false` (release lint model lỗi Jetify `byte-buddy` class version 68).
- **Bằng chứng:** run 52236486182 `success`; artifact `pluse-studio-android-release` → `app-release.apk` **19.76 MB**, 1 dex, có `assets/flutter_assets/assets/editor/index.html` (134,848 bytes). Chưa test lại trên máy thật.

### 4.2. Sửa lỗi UI sau khi test máy thật (28/12/2026)

- **Lỗi quan sát từ ảnh chụp máy thật:**
  1. Chrome bị lặp: WebView render toàn bộ prototype HTML (topbar `Pluse / pluse-starter`, nút Run, bottom nav Files/Code/...); Flutter bọc thêm AppBar + bottom nav + hàng quick tokens → 2 AppBar, 2 bottom nav, 2 hàng token, chiếm màn hình.
  2. Bấm tab Files/Code trong HTML làm WebView đổi sang view Files nội bộ (`PLUSE-STARTER · MAIN`, lọc file, +New) trong khi Flutter vẫn ở tab Code → lệch trạng thái.
  3. Đổi file trong Flutter Files không mở file trong editor; đổi tab trong HTML không cập nhật tiêu đề Flutter (`main · main.lua` vẫn hiện khi tab `pluse_math.lua` active).
  4. Tab bar bị cắt khi tab active nằm ngoài vùng nhìn thấy; `tabs-scroll` thiếu `min-width: 0`.
- **Đã sửa:**
  - `editor/index.html`: thêm chế độ `.embedded` (CSS ẩn `.topbar`, `.bottom-nav`, mọi `.view` trừ `#view-code`; `switchView` bị khóa về `code`); `tabs-scroll { min-width: 0 }`; `openFile` gọi `requestAnimationFrame(revealActiveTab)` để cuộn tab active vào tầm nhìn; expose `window.__pluseOpenFile`; gửi message `{type:"file", payload:{path}}` lên host khi đổi file (bỏ qua lần init đầu).
  - `editor/src/editor-bridge.js`: thêm `PluseEditor.openFile(path)`.
  - `tools/bundle_editor.py`: bản preview standalone giữ nguyên full prototype; bản asset Flutter chèn `window.__PLUSE_EMBED__ = true` trước khi load.
  - `app/lib/features/editor/editor_screen.dart`: bỏ hẳn hàng quick tokens Flutter (dùng quick bar của HTML), thêm `JavaScriptChannel('PluseHost')`, đồng bộ 2 chiều `activeFile` Flutter ↔ HTML (`onActiveFileChanged`, `didUpdateWidget`, `onPageFinished`).
  - `app/lib/app.dart`: `_onEditorFileChanged` cập nhật `_activeFile` khi HTML đổi tab.
- **Bằng chứng:**
  - jsdom smoke test trên `app/assets/editor/index.html`: PASS 12/12 kiểm tra (embedded class, ẩn topbar/bottom-nav/files view, giữ quick-bar, `__pluseOpenFile('src/pluse_math.lua')` đổi code + active tab + notify host, `switchView("run")` bị ép về code, preview standalone không embedded); lỗi canvas chỉ do jsdom thiếu canvas package.
  - CI run 52269867986 **success**; artifact `pluse-studio-android-release` → `app-release.apk` **19.71 MB**; kiểm tra bên trong APK có `__PLUSE_EMBED__ = true`, CSS `.app-shell.embedded .topbar`, `__pluseOpenFile`.
  - **Chưa test lại trên máy thật** (chờ người dùng cài bản mới).

### 4.3. Sửa lỗi số dòng hiển thị sai so với dòng đang viết (28/12/2026)

- **Ảnh chụp lỗi (Chrome trên máy thật):** gutter chỉ có 30–50 trong khi file đã dài 56 dòng (các dòng `function love.draw()` trở đi không có số); gutter highlight đứng ở dòng 45, status `Ln 45, Col 21` trong khi con trỏ ở dòng 51; `.cl.active` lại nằm ở dòng 51.
- **Nguyên nhân:**
  1. `updateActiveClasses()` chỉ dựa vào biến `lastActiveLine` và bỏ qua khi `lastActiveLine === activeLine`; khi highlight/gutter thay đổi số dòng, class `active` cũ bị kẹt (stale) và dòng mới không được tô lại.
  2. Gutter và status chỉ cập nhật qua `keyup`/`click`/`selectionchange`/rAF; bàn phím ảo Android không phát `keyup` ổn định → số dòng/status đứng ở vị trí cũ. `.gn` thiếu các dòng mới thêm trong khi `.cl` đã có do lệch thời điểm cập nhật hai lớp.
  3. `openFile()` đặt `codeInput.value` làm con trỏ nhảy về cuối file (Ln 50) dù scroll về đầu.
- **Đã sửa (`editor/index.html`):**
  - Lưu tham chiếu phần tử active (`activeClEl`/`activeGnEl`) + quét sạch `.cl.active`/`.gn.active` sót lại trước khi tô dòng hiện tại (`clearActiveClasses`, `updateActiveClasses`).
  - `updateCursorUI()` chạy ngay trong `onCodeChanged` (mọi `input`, kể cả bàn phím ảo) và cả `compositionend`: tính `countTextLines(codeInput.value)`, đồng bộ ngay gutter (`ensureGutter`) và yêu cầu sync highlight nếu lệch; thêm clamp `selectionStart` trong `getCursorLineInfo`.
  - `syncEditorLayout` kiểm tra bất biến `highlight.length === gutter.length === lineCount`; nếu lệch thì rebuild cả hai lớp từ đầu.
  - CSS khoá chiều cao dòng: `.cl`/`.gn` cố định `var(--code-lh)` (18px) khi tắt wrap (bỏ `max-height` khi bật wrap), `box-sizing: border-box`, `text-size-adjust: 100%` để Android WebView không tự phóng chữ làm lệch hàng.
  - `openFile()` đặt con trỏ về đầu file `setSelectionRange(0, 0)` → mở file hiển thị `Ln 1, Col 1` và active dòng 1.
  - Xoá inline `height` cũ còn sót trên `.gn` khi tắt word-wrap để số dòng không bị đẩy lệch.
- **Bằng chứng:**
  - jsdom `line_sync_test.cjs`: **11/11 PASS** (active ban đầu dòng 1; gõ thêm 6 dòng chỉ với `input`, không `keyup` → status/gutter/active đúng dòng 56 ngay lập tức; chuyển con trỏ `Ln 45, Col 21` → gutter + highlight + status khớp; xoá về 50 dòng → khớp).
  - jsdom `line_invariant_test.cjs`: **PASS** (chỉ `input` không `keyup`: 56 dòng sau `input` gutter 56/active 51/status `Ln 51, Col 1`, sau rAF highlight 56/active 51; shrink 50 dòng → gutter/active đúng ngay; 2 lần input liên tiếp trước rAF → vẫn khớp; không có lỗi runtime).
  - jsdom `embed_test.cjs`: **12/12 PASS** (không hồi quy chế độ embedded).
  - CI run 52274859685 **success**; artifact `pluse-studio-android-release` → `app-release.apk` **19.71 MB**; kiểm tra trong APK có `countTextLines`, `compositionend`, `clearActiveClasses`, `setSelectionRange(0, 0)`.
  - **Chưa test lại UI trên máy thật** (chờ cài bản mới).

### 4.4. Sửa lỗi highlight không theo dòng đang chọn khi chạm vào code trên Android (28/12/2026)

- **Ảnh chụp lỗi (APK release, bàn phím ảo):** con trỏ native đang ở dòng 25 (`function love.load()`, có handle xanh), nhưng gutter highlight + `.cl.active` + status vẫn đứng ở dòng 21 (`Ln 21, Col 4`).
- **Nguyên nhân:** WebView/Chrome Android di chuyển caret native khi chạm vào textarea, nhưng `click`/`selectionchange` có thể bắn **trước** khi `selectionStart` cập nhật (hoặc không bắn với cú chạm đặt caret đơn thuần). Trước đó chỉ cập nhật khi `input`/`keyup`/`click`/`selectionchange` nên highlight/status bị kẹt ở vị trí cũ.
- **Đã sửa (`editor/index.html`):**
  - `refreshCursorNow()` so sánh `selectionStart/selectionEnd/value.length`; chạy sau `click`/`touchend`/`pointerup`/`mouseup`/`selectionchange` qua `requestAnimationFrame` + timeout 70ms.
  - Poll nhẹ 80ms khi textarea đang focus (`startCursorWatcher`/`stopCursorWatcher`), dừng khi blur; chỉ gọi `updateCursorUI` + `ensureCursorVisible` khi vị trí con trỏ thực sự đổi.
  - Gọi `scheduleCursorRefresh()` mỗi khi selection có thể vừa đổi, kể cả trường hợp `click` thấy selection cũ.
- **Bằng chứng:**
  - jsdom `cursor_tap_test.cjs`: **7/7 PASS** — đặt dòng 21 (`Ln 21, Col 4`), mô phỏng chạm đổi caret sang dòng 25 **không bắn event nào** → poll cập nhật `Ln 25, Col 4`, active dòng 25 cả gutter + highlight, dòng 21 cũ bị xoá; mô phỏng `click` bắn trước khi selection đổi → delayed refresh vẫn cập nhật đúng dòng 25.
  - `line_invariant_test.cjs` và `line_sync_test.cjs`: vẫn PASS toàn bộ; `embed_test.cjs` 12/12 PASS.
  - CI run 52278159266 **success**; `app-release.apk` **19.71 MB**, bên trong có `refreshCursorNow`, `startCursorWatcher`, `compositionend`, `countTextLines`.
  - **Chưa test lại UI trên máy thật** (chờ cài bản mới).

### 4.5. Gia cố đồng bộ con trỏ/dòng cho WebView Android (28/12/2026)

- **Phản hồi 17:55:** người dùng báo vẫn gặp lỗi cũ, kèm ảnh APK. Trong ảnh, highlight/gutter/status đang ở dòng 34 trùng với caret native (trên dòng 34), nhưng dòng `ring.alpha =` bị tách khỏi `pluse_math.clamp(...)` (thao tác Enter/Backspace khi test) và người dùng vẫn gặp lỗi khi chạm/kéo con trỏ.
- **Gia cố thêm (`editor/index.html`):**
  - Poll `refreshCursorNow()` **luôn bật** (60ms) khi đang ở view Code và trang hiển thị — bỏ điều kiện `document.activeElement === codeInput` (WebView có thể báo focus khác), bỏ phụ thuộc sự kiện `focus`; dừng khi ẩn trang.
  - Phát hiện chỉnh sửa native/IME **không bắn `input`** bằng so sánh `value` (short-circuit theo độ dài) → gọi `onCodeChanged()` để đồng bộ lại gutter/highlight/status.
  - Thêm refresh trễ sau `touch/pointer/mouse/selection/input/composition/select` (rAF + 70ms + 200ms), bắt cả sự kiện ở document (capture) vì thao tác kéo handle chọn của Android không nổi bọt qua textarea.
  - Reset `codeInput.scrollTop/scrollLeft = 0` trong mỗi lần poll để caret native không trôi khỏi lớp highlight; gọi refresh sau khi resize/visualViewport đổi (bàn phím ảo).
  - `syncEditorLayout`/`updateCursorUI` luôn ghi nhớ `lastCursorKey` + `lastKnownValue`.
- **Dễ xác minh bản cài:** bump `pubspec.yaml` lên `0.1.1+2`, AppBar hiển thị `main · main.lua · v0.1.1`, tab Sync có mục `Pluse Studio v0.1.1 / Editor cursor sync v3`.
- **Bằng chứng:**
  - jsdom `cursor_poll_hardening_test.cjs`: **10/10 PASS** — không focus/không event vẫn cập nhật `Ln 25, Col 4` + active dòng 25; sửa giá trị không có `input` (IME) vẫn cập nhật số dòng gutter/highlight/status; `input` bắn khi selection cũ + selection đổi sau đó vẫn hội tụ đúng; reset `scrollTop/scrollLeft` về 0.
  - `cursor_tap_test.cjs` 7/7 PASS, `line_sync_test.cjs` PASS, `line_invariant_test.cjs` PASS, `embed_test.cjs` 12/12 PASS.
  - CI run **52283024328 success**; `app-release.apk` **19.71 MB** có `lastKnownValue`, `cursorRefreshTimeout2`, `onCursorMaybeMoved`, `startCursorWatcher`.
  - Đã tạo GitHub Release **v0.1.1** với APK tải trực tiếp: https://github.com/Netuan/love2d-engine-pluse-studio/releases/download/v0.1.1/pluse-studio-v0.1.1.apk (asset `pluse-studio-v0.1.1.apk`, 20,668,081 bytes).
  - **Chưa test lại UI trên máy thật**: cần người dùng cài bản v0.1.1 (kiểm tra AppBar hiện `v0.1.1`) và báo lại thao tác cụ thể nếu còn lệch.

### 4.6. Rebuild editor từ đầu trên CodeMirror 6 (28/12/2026)

- **Yêu cầu người dùng:** sau v0.1.1, lỗi caret/highlight/gutter/status lệch dòng vẫn còn trên máy thật → yêu cầu "build phần đấy lại từ đầu và đảm bảo không có sai sót".
- **Nguyên nhân kiến trúc cũ:** editor cũ dùng `<textarea>` trong suốt + lớp HTML highlight + gutter tự vẽ, phải đồng bộ bằng poll/sự kiện; WebView Android có thể cập nhật caret native trước/sau sự kiện nên gutter/active-line/status dễ kẹt dòng cũ.
- **Cách làm mới:** thay toàn bộ bằng **CodeMirror 6** (offline bundle, không gọi mạng):
  - `editor/src/pluse-codemirror.js`: controller `PluseCM` bọc `EditorView`/`EditorState`; theme Tokyo Night dùng CSS vars (`--code-fs`, `--code-lh`, `--code-pad-*`); syntax highlight Lua/JSON/Markdown; `lineNumbers`, `highlightActiveLine`, `highlightActiveLineGutter`; error line bằng `StateField` + `Decoration.line` + `GutterMarker` (tự xoá khi sửa); keymap riêng (Tab/Shift-Tab, Enter smart-indent, Backspace cặp ngoặc, Ctrl/Cmd-/ comment, Ctrl/Cmd-D nhân dòng, Alt-↑/↓ di chuyển dòng, Ctrl/Cmd-G goto) + smart pair/overtype bỏ qua IME (`isComposing`/keyCode 229).
  - `editor/index.html`: DOM cũ (`.code-scroll`, `.gutter`, `.code-highlight`, `.code-input`, `.cl`, `.hscroll`, poll `refreshCursorNow`/`startCursorWatcher`) bị xoá; chỉ còn `#cm-host`; `openFile` gọi `cm.openDocument`, status/cursor lấy từ `cm.getCursorInfo()`, active-line/gutter/caret do CM tự vẽ; undo/redo, find/replace, goto, autocomplete, quick tokens, check Lua, word wrap, font A-/A+ đều đi qua CM; cache state theo file, ngăn cách, reset về `Ln 1, Col 1` khi mở file.
  - `editor/vendor/pluse-codemirror.js`: bundle esbuild IIFE (~531 KB, MIT deps CodeMirror/Lezer) commit sẵn để WebView chạy offline; `tools/bundle_editor.py` inline cả vendor + `editor-bridge.js` vào `editor/pluse-studio-preview.html` và `app/assets/editor/index.html` (0 external script).
  - `tools/editor_cm_test.cjs`: regression jsdom (23 test) kiểm tra bất biến **engine line/col == status `Ln x, Col y` == `.cm-activeLine` == `.cm-activeLineGutter`** trên từng dòng, selection, edit/undo/redo, quick token, phím tắt/IME, line commands, error line check Lua, autocomplete, find/replace/goto, wrap, font clamp, chuyển file qua bridge + click tab, save/localStorage, embedded/standalone, không lỗi runtime.
  - `.github/workflows/editor-tests.yml`: CI cài deps editor, chạy lại `bundle_editor.py`, fail nếu bundle commit lệch source, `node --check` bridge và chạy `tools/editor_cm_test.cjs`.
- **Bằng chứng local (28/12/2026):**
  - `python3 tools/bundle_editor.py` → `editor/pluse-studio-preview.html` 647,124 bytes, `app/assets/editor/index.html` 647,177 bytes, `external script còn lại: 0`.
  - `NODE_PATH=... node tools/editor_cm_test.cjs` → **23 passed, 0 failed**.
  - `node --check editor/src/editor-bridge.js` OK; `python3 tools/lua_lint.py` + `luajit/lua5.1 tools/run_lua_tests.lua` vẫn PASS (chạy lại trước khi release).
- **Dấu hiệu nhận biết bản cài:** AppBar `main · main.lua · v0.1.2`; tab Sync có mục `Pluse Studio v0.1.2 / Editor CodeMirror 6 (v4)`.
- **CI/APK/release v0.1.2 (đã kiểm tra):**
  - Workflow `Editor Tests (CodeMirror 6)` run **52298985213 success**: `npm install` deps editor, `bundle_editor.py` tạo lại bundle, `git diff --exit-code` xác nhận bundle commit khớp source, `node --check editor/src/editor-bridge.js`, `node tools/editor_cm_test.cjs` → 23/23 PASS.
  - Workflow `Build Android APK` run **52298985230 success** (head `acb45fc`): `flutter analyze` sạch, `Build Release APK` thành công; artifact `pluse-studio-android-release` → `app-release.apk` **20,846,694 bytes** (sha256 `d9a99e2cbc04513adb64baf1490d16848515f96ecd7ed8b8137526c459cf5b7a`).
  - Kiểm tra APK tải về: 149 entries; `assets/flutter_assets/assets/editor/index.html` **647,177 bytes**, sha256 `1c9c7b08cc1cb1774a3866cebe8e0de71d1736498ce758e2013e85c4c881a21b`, **khớp byte-for-byte** với `app/assets/editor/index.html` trong repo; bên trong có `PluseCM`, `window.__pluseCm = cm`, `id="cm-host"`, `engine: "codemirror6"`, `version: "0.1.2"`, `.cm-activeLine`, `cm-error-gutter`; **không** còn `code-input`, `gutter`, `code-highlight`, `refreshCursorNow`, `startCursorWatcher`, không có `<script src=...>`; có `lib/arm64-v8a/libflutter.so` + `libapp.so`.
  - Đã tạo GitHub Release **v0.1.2**: https://github.com/Netuan/love2d-engine-pluse-studio/releases/download/v0.1.2/pluse-studio-v0.1.2.apk (asset `pluse-studio-v0.1.2.apk`, 20,846,694 bytes, state `uploaded`, published 2026-12-28T13:01:41Z). Repo là **private** nên tải qua trình duyệt cần đăng nhập GitHub, hoặc CLI: `gh release download v0.1.2 -R Netuan/love2d-engine-pluse-studio -p pluse-studio-v0.1.2.apk`. Đã tải lại bằng `gh release download` và đối chiếu sha256 `d9a99e2c...` khớp APK gốc.
- **Chưa xác nhận trên máy thật:** môi trường AntiGem không có browser/emulator nên chưa quay được màn hình thật; cần người dùng cài APK v0.1.2 (kiểm tra AppBar hiện `v0.1.2`, tab Sync hiện `Editor CodeMirror 6 (v4)`) và thử lại thao tác chạm/kéo caret, cuộn, gõ với bàn phím Gboard.

## 5. Việc còn chặn / cần làm tiếp

1. **Cài & test APK debug trên máy thật** (artifact ở GitHub Actions run 52107787998) — kiểm tra UI, editor WebView + bàn phím Gboard thật.
2. **OpenRouter key** → chạy probe chat/stream thật (`OPENROUTER_API_KEY=... node tools/verify_phase0.mjs --models`), ghi kết quả vào đây.
3. **Nhúng LÖVE native thật** (love-android) thay runner mock + build APK qua CI, test chạy "Hello Pluse" trên máy thật; sau đó quyết định thay CodeMirror 6 nếu cần.
4. **Test presence giữa 2 tài khoản thật** (mời collaborator) — probe ETag 1 tài khoản đã pass.


## Rà soát bug, sửa bàn phím, tối ưu hiệu năng & nền Phase 1 (30/12/2026)
- Thời gian (UTC): 2026-12-30T05:52:25.836Z

Đã rà soát toàn bộ `editor/`, `app/lib/`, `tools/` và áp dụng sửa bug, lỗi bàn phím, tối ưu hiệu năng và hoàn thiện nền Phase 1:

- **Editor (`editor/index.html` → re-bundle `editor/pluse-studio-preview.html` + `app/assets/editor/index.html`):**
  - Bàn phím Android WebView: thêm `interactive-widget=resizes-content`; giữ focus khi bấm nút toolbar (`pointerdown` `preventDefault`); bỏ `setPointerCapture` trên `.qchip` để vuốt ngang mượt hơn; thêm `mousedown` `preventDefault` + `touch-action: pan-y` cho `.ac-popup`; thêm phím Enter/Shift+Enter/Escape cho `#find-input`, `#replace-input`, `#new-file-name`; sửa `Ctrl+F` thiếu `runFind()`; tự cuộn caret vào vùng nhìn thấy khi bàn phím thu nhỏ chiều cao viewport; dời `copy` vào thanh cuộn token để tăng không gian chèn Lua.
  - Hiệu năng: cache `cachedDoc` (1 lần `cm.getDoc()` mỗi lần sửa thay vì 2–3 lần); cache `lastAppliedWrap`/`lastAppliedFs` tránh gọi `cm.setWordWrap()` mỗi lần đổi tab (tránh reconfigure toàn bộ CodeMirror states); debounce quét identifier autocomplete 220ms (`±3000` ký tự) + cache signature DOM; dời `positionAutocomplete()` vào `requestAnimationFrame` (`scheduleAcPosition()`) xoá forced reflow khi gõ/cuộn; gộp `ResizeObserver`/`resize`/`visualViewport.resize` vào 1 rAF (`scheduleEditorResize()`); bỏ ghi DOM thừa cho status/cursor/undo/redo; chỉ render `renderFileList()` khi mở tab Files; debounce `persistWorkspace()` lên 700ms; cache radial gradient và bỏ cấp phát chuỗi `rgba()` từng frame trong canvas Run.
  - Bug logic: viết lại `checkLuaBalance` dạng single-pass (hỗ trợ `--[=[...]=]`, bỏ qua `t.end`/`x:repeat`, sửa lỗi giả trên `({ a = function() end })`, bắt unclosed string và gợi ý dòng lỗi JSON); sửa `btn-replace-one` giữ vị trí match kế tiếp; lọc `openTabs` cũ trong `loadWorkspace()`; chặn path traversal `..` khi tạo file; đếm byte UTF-8 thật trong file list; cập nhật trạng thái AI/Sync khớp quyết định OpenRouter 27/12/2026 & probe Phase 0.
- **Flutter (`app/lib/`):**
  - `editor_screen.dart`: xử lý message `ready` từ WebView (tránh race condition với `onPageFinished`).
  - `runner_screen.dart` + `app.dart`: thêm `isActive` + post-frame callback thoát fullscreen an toàn khi rời tab Run; giới hạn `_logs` tối đa 200 dòng + nút `Clear`.
  - `projects_screen.dart`: thêm ô lọc file và badge `locked` cho `tests/`.
  - `ai_chat_screen.dart` + `settings_screen.dart`: xoá text cũ `Connect GitHub token` / `#1a1b26`, cập nhật OpenRouter/BYOK và `#11131C`.
  - `github_service.dart`: thêm timeout 20s, sửa `PresenceRecord.fromJson` an toàn với `double`, bắt 422 rõ ràng, bổ sung `listFiles`, `writePresence`, `getCheckRuns`, `close()`.
  - `ai_provider.dart`: bọc `FormatException` trong `_uri()`, thêm timeout theo chunk trên `streamChat()`.
  - `quota_tracker.dart`: tự động reset quota theo ngày UTC + `getOrRegister()`.
  - `tool_layer.dart`: bổ sung `InMemoryToolLayer` (kiểm tra SHA conflict, khóa ghi `tests/`, giới hạn log, kiểm tra cân bằng ngoặc có bỏ qua `--[[...]]`).
- **Tools:** `tools/bundle_editor.py` sửa regex kiểm tra script ngoài.

**Bằng chứng local đã chạy (30/12/2026):**
- `python3 tools/bundle_editor.py` → exit 0 (`pluse-studio-preview.html`: 656,721 bytes UTF-8 / 656,539 chars, `external script còn lại: 0`).
- `node --check editor/src/editor-bridge.js` + `node --check` 3 block script trong `pluse-studio-preview.html` → OK (544,799 / 1,186 / 65,047 chars).
- Unit check `checkLuaBalance` trích trực tiếp từ `editor/index.html` → 9/9 PASS.
- Bundle invariant checks (preview + asset) → ALL PASSED.
- `pluse_run_checks`: 4/4 PASS (`check_env.sh`, `lua_lint.py` 5/5 0 lỗi, `lua` 5/5, `verify_phase0.mjs --dry-run`); `luajit tools/run_lua_tests.lua` → 5/5 PASS.

**PARTIAL / Chưa xác minh:**
- `tools/editor_cm_test.cjs` (jsdom) chưa chạy local vì thiếu `editor/node_modules` (cần GitHub Actions `editor-tests.yml`).
- `flutter analyze` / `flutter build apk` chưa chạy local vì thiếu `flutter`/`dart`/Android SDK (cần GitHub Actions `flutter-android.yml`).
- Chưa test lại trên máy thật Android/Gboard sau bản sửa; chưa nhúng LÖVE native thật.


## Build & Release APK v0.1.3 (30/12/2026)
- Thời gian (UTC): 2026-12-30T06:05:15.656Z

- Commit `460b546` (bump `0.1.3+4`, sửa bug/bàn phím/hiệu năng + nền Phase 1):
  - `Editor Tests (CodeMirror 6)` run **52690641350 success** (bundle đồng bộ + jsdom regression pass).
  - `Build Android APK (Pluse Studio)` run **52690641386 failure** ở `flutter analyze`: duy nhất 1 info `prefer_const_constructors` tại `lib/services/tools/tool_layer.dart:129:12`.
- Commit `795ff0d` (thêm `const ToolResult.fail`):
  - `Build Android APK (Pluse Studio)` run **52690859032 success** (5m8s): `flutter analyze` sạch, `Build Release APK` thành công.
- Kiểm tra APK tải về (`pluse-studio-v0.1.3.apk`):
  - Kích thước: **20,956,531 bytes**, 149 entries, sha256 `8521a1669ac199f3a2a637e45fc149079214471acc29275f6de5f80e7fffe2be`.
  - `assets/flutter_assets/assets/editor/index.html`: **656,774 bytes**, sha256 `bff1256b1edb1a441d11be251ace22b2e4cd84b0d1d8f488ebb941282e6892db`, khớp byte-for-byte với `app/assets/editor/index.html` trong repo.
  - Marker xác nhận trong APK: `interactive-widget=resizes-content`, `scheduleAcPosition`, `scheduleEditorResize`, `lastAppliedWrap`, `cachedDoc`, `version: "0.1.3"`, `PluseCM`, `window.__pluseCm = cm`; có `libflutter.so` + `libapp.so`.
- Đã tạo GitHub Release **v0.1.3**: https://github.com/Netuan/love2d-engine-pluse-studio/releases/tag/v0.1.3
  - Tải trực tiếp (repo private, cần đăng nhập GitHub): https://github.com/Netuan/love2d-engine-pluse-studio/releases/download/v0.1.3/pluse-studio-v0.1.3.apk
  - CLI: `gh release download v0.1.3 -R Netuan/love2d-engine-pluse-studio -p pluse-studio-v0.1.3.apk`
- **Chưa xác nhận trên máy thật:** cần người dùng cài APK v0.1.3 (AppBar hiện `v0.1.3`, tab Sync hiện `Editor CodeMirror 6 (v5 perf/kb)`) và kiểm tra độ mượt + bàn phím Gboard thật. Runner LÖVE vẫn là mock.

### Tiếp tục xử lý launcher, theme code và hiệu năng (30/12/2026)

- Ảnh từ APK v0.1.3 xác nhận Run ném `MissingPluginException` vì channel `studio.pluse.love/runner` chưa được đăng ký. Xác nhận lại trong source: `RunnerScreen` gọi MethodChannel nhưng repo chưa có `app/android/` native source (workflow chỉ tạo Flutter mặc định); project/file layer hiện vẫn là scaffold/in-memory, chưa cấp thư mục game thật cho native runtime.
- Đã khảo sát hướng upstream `love2d/love-android`: upstream hiện xây APK riêng (`assembleNormalRecord`) và runtime cần Android SDK 34 + NDK 26.1.10909125; repo không cung cấp AAR/Flutter plugin có thể thêm vào app bằng một dependency. Bởi vậy chưa thể coi launcher là chạy được nếu chỉ thêm một MethodChannel handler. Cần B5: dựng/đóng gói runtime native LÖVE rồi nối project storage → game launch, build APK qua CI và kiểm tra trên thiết bị.
- Cải thiện phần launcher Flutter: chống nhấn chạy chồng nhau, tránh `setState` sau dispose, báo rõ runtime chưa có khi thiếu channel; console log dùng list ảo hóa, chỉ dựng tối đa 40 dòng gần nhất (bộ đệm tối đa 200).
- Nâng syntax palette Tokyo Night trong CodeMirror: tách màu/độ đậm cho nhóm keyword điều khiển/khai báo/module, `self`, function, definition/property; build lại vendor, preview HTML và Flutter asset.
- **Bằng chứng local:** `pnpm build` thành công (`vendor/pluse-codemirror.js` 532.2 KB); `python3 tools/bundle_editor.py` thành công, 0 external script; `node tools/editor_cm_test.cjs` **23 passed, 0 failed**.
- **Chưa kiểm chứng:** Flutter analyze/build và APK mới (máy hiện không có Flutter/Dart/Android SDK). B5 vẫn chưa hoàn tất; chưa tick Phase 0 native runner trong `PLAN.md`.

### B5: lần thử nhúng runtime vào Studio (superseded 30/12/2026)

- Đã thay channel trống bằng đường chạy end-to-end trong source: `EditorScreen.exportProjectFiles()` yêu cầu workspace hiện tại từ CodeMirror; `RunnerScreen` chuyển map file qua `studio.pluse.love/runner`; Android đóng gói `.love` trong cache, cấp URI chỉ đọc qua `FileProvider`, rồi mở `PluseLoveActivity` kế thừa SDL/LÖVE. Có chặn path tuyệt đối, `..`, backslash, giá trị không phải text và payload >24 MiB; có method stop.
- `.github/workflows/flutter-android.yml` đã được mở rộng để build LÖVE Android source ở commit pin `1c89bb0b2e35ac497e6b8f3f159c73df32cd5cb4` bằng SDK 37 / NDK 30.0.16248370 / CMake 3.31.0, rồi `tools/prepare_love_android.py` chép Java/SDL và `.so` vào Android app Flutter trước khi build APK.
- **Bằng chứng local:** bundle editor được tạo lại; `tools/editor_cm_test.cjs` **23 passed, 0 failed**, gồm test export file map; Lua lint 5 file sạch; test LuaJIT 5/5 và Lua 5.1 5/5; `py_compile` cho `prepare_love_android.py` pass. Chạy script prep trên fixture APK/Flutter project kiểm tra copy native lib, source, Activity, manifest và dependency wiring.
- **Còn thiếu bằng chứng quyết định:** không có Flutter/Dart/Java/Android SDK ở máy local nên chưa build APK Flutter+LÖVE; fixture không thay thế build thật. Cần CI xanh và cài trên Android để xác nhận game chạy, quay về, stop và xử lý lỗi Lua. B5 và checkbox Phase 0 native runner vẫn chưa hoàn tất.

### Quyết định kiến trúc Run mới: hai APK (30/12/2026)

- Sau thảo luận với người dùng, **supersede** hướng nhúng LÖVE Activity/libs vào APK Studio ở mục B5 ngay trên: làm companion **Pluse Runner** riêng build từ `love2d/love-android`. Lý do: giữ LÖVE upstream ít patch native hơn và tách vòng đời Flutter khỏi SDL; đổi lại phải cài hai APK và MVP chưa stream log/stop.
- Handoff đầy đủ: [`docs/LOVE_RUNNER_ARCHITECTURE.md`](LOVE_RUNNER_ARCHITECTURE.md). Studio export workspace → `.love` trong cache → FileProvider read URI → explicit `ACTION_SEND` đến package `studio.pluse.runner`; Runner upstream nhận qua `IntentReceiverActivity`.
- Workflow build/upload artifact Studio và Runner riêng. CI run `52730478226` đã build thành công hai APK trong 29m25s; runtime vẫn chưa được xác nhận trên thiết bị.
- Source hiện tại đã chuyển sang protocol companion: `RunnerScreen` check package, export CodeMirror files, archive `.love`, gửi `ACTION_SEND`; `tools/prepare_studio_runner.py` thêm package query + FileProvider + MethodChannel vào generated Android Studio; workflow upload Runner và Studio thành artifact riêng. UI đã bỏ 2 mode giả; Runner full-screen là hành vi MVP.
- **Local verification sau pivot:** editor 23/23, Lua lint 5 file sạch, LuaJIT 5/5; script launcher glue chạy trên Flutter Android fixture và manifest XML/package visibility/FileProvider validation pass. Fixture không chứng minh Intent Android thật.
- **Acceptance runtime vẫn pending:** cài ARM64; xác nhận Studio tìm Runner, URI đọc được, game template chạy, Back quay về Studio, và thiếu Runner/path/file lớn được xử lý đúng. B5 tiếp tục chưa tick.

### B5: CI build và APK test đã ký (30/12/2026)

- GitHub Actions run [`52730478226`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52730478226) PASS: build Pluse Runner từ LÖVE Android 12.0, cài launcher glue vào Studio, `flutter analyze`/test, build Studio release và upload hai artifacts.
- Artifact Runner ban đầu là `release-unsigned.apk`. Workflow [`sign-runner-apk.yml`](../.github/workflows/sign-runner-apk.yml) ký bằng test keystore tạm trên CI. Run [`52736771454`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52736771454) PASS; `apksigner verify` qua cho cả hai APK và `aapt dump badging` xác nhận package Runner `studio.pluse.runner`, Studio `studio.pluse.pluse_studio`.
- APK test đã tải về workspace: `build-output/apks/pluse-runner.apk` (56,260,426 bytes, SHA-256 `696b3384771c1eeaa81a289aa5f4d462f3c5b15f2266ee7897ca33bf28e35bb7`) và `build-output/apks/pluse-studio.apk` (45,646,862 bytes, SHA-256 `d288bef0a7574a94c19336fb669abe41c17cbdc3f2e624278cb754fd69898d97`). Cả hai có signing block hợp lệ và ZIP CRC sạch.
- Cách test: cài Pluse Runner trước, sau đó cài Pluse Studio; mở project và bấm Run. APK Runner dùng khóa test tạm, nên đây là bản cài mới để thử, không dùng cập nhật đè một bản Runner ký bằng khóa khác.
- **Chưa có device proof:** cần xác nhận trên Android thật rằng Studio chuyển `.love` qua Intent, game chạy trong Runner và Back quay về Studio. P0.7/B5 vẫn PARTIAL cho đến lúc có bằng chứng này.

### Code/Run mobile follow-up (31/12/2026)

- Ảnh Run trên Android ghi `[error] Editor did not return a project file map.` Flutter export hiện unwrap tối đa ba lớp JSON và xử lý `files` bị JSON-encode thành string; lỗi shape trả thông báo có kiểu/keys để dễ chẩn đoán tiếp. Runtime WebView thật vẫn cần người dùng xác nhận.
- CodeMirror 6 giữ một EditorState duy nhất cho document, gutter, cursor và selection. Giảm code font `11.5px → 10.5px`, line height `18px → 16px`, tăng tương phản active line/selection. Regression editor: **23/23 PASS**, bao gồm cursor alignment từng dòng và selection.
- Đã tách CI Studio khỏi native Runner để chỉnh app/editor không biên dịch lại toàn bộ LÖVE. Studio-only run [`52910376027`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52910376027) PASS (analyze/test/build/upload); artifact là version `0.1.4+5`. APK tải về `build-output/apks/pluse-studio.apk`, signing block/ZIP CRC PASS, SHA-256 `bbec5c2397e2271f13a16e373926615e261080af18119a04f8d78776b91b9695`.

### Lua highlight, performance và workspace tools (31/12/2026)

- Commit `dba2ee9` cập nhật Lua token colors: keyword tím, lời gọi hàm xanh, LÖVE namespace cyan, string xanh lá, number cam và comment dịu; giữ Tokyo Night Deep và font mặc định 10.5px.
- Gõ code không còn stringify toàn document ở mỗi keystroke. Snapshot/lưu localStorage theo debounce hoặc trước khi đổi file, ẩn app, save, export và Run; autocomplete quét vùng nhỏ quanh caret.
- Tab Files dùng cùng buffer với CodeMirror: tạo file/thư mục, xóa cây thư mục, nhân bản, đổi tên/di chuyển; import file text hoặc project ZIP/`.love`/JSON; export file, ZIP, `.love`, JSON qua Android Storage Access Framework.
- `tools/editor_cm_test.cjs`: 23/23 PASS; workspace bridge smoke check: create/rename/duplicate/delete, nested folder, merge/replace và export snapshot PASS; Lua lint 5 file sạch; Lua unit tests 5/5.
- Studio-only Actions run [`52924597447`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52924597447) PASS: Flutter analyze/test, Android Gradle build và artifact upload. APK `0.1.6+7`, file local `build-output/apks/pluse-studio.apk`, SHA-256 `e84323fb903a6433162d1f71610a827298fcdd022a735469f8462b1cc9e0b346`.
- **Chưa có xác nhận thiết bị:** chưa benchmark gõ trên điện thoại và chưa thao tác Android picker thật. Binary assets chưa hỗ trợ trong workspace text; iOS import/export cũng chưa được wiring.
### Sửa lỗi nhận `.love`, khởi tạo Files và dịu theme editor (31/12/2026)

- Commit `3f20469` sửa Run: source LÖVE Android pin tại `1c89bb0b2e35ac497e6b8f3f159c73df32cd5cb4` chuyển `content://` thành đối số path mà `boot.lua` không đọc được. CI áp `tools/prepare_runner_intent.py`; Runner chép archive có giới hạn 24 MiB vào cache riêng rồi chuyển file path nội bộ cho GameActivity. Patch áp thành công trong run [`52930315703`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52930315703).
- Tab Files trì hoãn load đến frame đầu để editor sibling đã mount; thao tác workspace vẫn đợi WebView sẵn sàng.
- Theme CodeMirror giảm độ chói ở nền, chữ, active line và selection; token LÖVE `love.*` có màu riêng `--love-api`.
- Regression CodeMirror local: **23/23 PASS**. GitHub Editor Tests run [`52930315718`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52930315718) PASS. Studio Android APK build run [`52930315738`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52930315738) PASS; full Studio + Runner build run [`52930315703`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52930315703) PASS; Runner signing run [`52933545780`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52933545780) PASS.
- APK tải về: `Pluse-Studio.apk` (46,375,038 bytes, SHA-256 `0e3cf284da409d59c0b419a476ecbbdd481fd6ddd03b002d443ab81323c070ca`, package `studio.pluse.pluse_studio`) và `Pluse-Runner.apk` (56,260,426 bytes, SHA-256 `0eb6242bf9c1abf5cd898364a9e1d91d588e651da0602c57f7e3ba3cc7da7cf1`, package `studio.pluse.runner`). Signing workflow xác nhận chữ ký; ZIP CRC và AndroidManifest có mặt ở cả hai APK.
- **B5 vẫn chưa nghiệm thu trên thiết bị:** chưa có log/ảnh từ Android thật chứng minh game mở từ `.love`, quay lại Studio và Files hiển thị workspace. Kết quả build không thay cho kiểm tra đó.

### Sửa hiển thị Runner, theme Lua đậm hơn, mở/di chuyển folder & Reset (31/12/2026)

- **Nguyên nhân ảnh xanh lá trên Runner:** người dùng gửi `main.lua` tự viết (`Epic Pulse Star`, `setBlendMode("add")`, `polygon`, `newImage` + `mapPixel`, `msaa=4`). Code gọi `love.graphics.setColor(0.4,0.85,1,0.8)` / `(1,1,1,1)` đáng lẽ ra xanh dương/trắng nhưng lên xanh lá đặc. Đối chiếu source LÖVE đã pin (`love2d/love@ef388d4371f5932491fbdcdd65ac7240e11c31a8`): `src/modules/graphics/Graphics.cpp` đặt `rendererOrder = { RENDERER_VULKAN, RENDERER_OPENGL }` trên Android 10+, còn `boot.lua`/`arg.lua` hỗ trợ `--excluderenderers`. Kết luận: khả năng cao backend **Vulkan** của LÖVE 12 gây sai màu khi blend cộng/MSAA/high-DPI trên GPU thiết bị; Runner cũng vẫn chạy đúng code Lua (không phải crash hay lỗi nhận `.love`).
- **Giải pháp Runner (`tools/prepare_runner_intent.py`):** ngoài patch `IntentReceiverActivity` chép `content://` vào cache riêng, script vá thêm `GameActivity.processOpenGame` để truyền `args = {path, "--excluderenderers", "vulkan"}` → Runner luôn dùng **OpenGL ES**, không cần sửa code game của người dùng. Script fail loud nếu source upstream đổi; đã thử fixture với đúng source pin: áp patch 2 lần liên tiếp idempotent, cả 2 patch có mặt. Cập nhật `conf.lua` mẫu (`native/template/conf.lua`, `editor/index.html`): `t.highdpi = true` (LÖVE 12 dời khỏi `t.window`).
- **Theme Lua (`editor/src/pluse-codemirror.js`, `editor/index.html`):** trả palette Tokyo Night đậm (`--blue:#82aaff`, `--cyan:#89ddff`, `--purple:#c792ea`, `--magenta:#ff79c6`, `--green:#a9dc76`, `--orange:#ff9e64`, `--love-api:#f78c6c`), thêm `tokenTable` cho legacy Lua mode để tách riêng control keyword, declaration keyword (`local`/`function`), operator keyword (`and`/`or`/`not`), boolean/nil, `self`/`self.*`, `love.*`, hàm gọi, số, chuỗi, comment; tăng tương phản active line/gutter/selection.
- **Files/folder & main.lua (`projects_screen.dart`, `app.dart`, `editor/index.html`, `editor-bridge.js`, `editor_screen.dart`):** bấm thư mục để mở (breadcrumb + "Lùi lên"), thêm menu **Di chuyển tới thư mục** (chọn đích, chặn lồng/trùng), cho phép xóa/đổi tên `main.lua` có xác nhận rõ (Run báo thiếu entry), thêm **Khôi phục template mặc định** trong menu Files, auto-refresh Files khi workspace đổi từ WebView. Bumping `0.1.7+8`, AppBar `v0.1.7`.
- **Bằng chứng local:** `python3 -m py_compile tools/prepare_runner_intent.py` + fixture patch PASS; `python3 tools/bundle_editor.py` 0 external script; `tools/editor_cm_test.cjs` **26/26 PASS** (thêm test palette ≥7 màu token, move cây thư mục, force main.lua, reset starter, `t.highdpi`); Lua lint 5/5, unit LuaJIT/Lua 5.1 5/5.
- **Risk đã chặn trong lần sửa này:** `resetWorkspace()` ban đầu bị lỗi `openFile()` snapshot lại file cũ vào `media/hero.lua` khi activeFile không còn tồn tại → đã sửa bằng cách đặt `state.activeFile = "main.lua"` trước `openFile`, có test hồi quy; `_workspaceTransfer('reset-starter')` tránh gọi lồng `_perform` (vì `_busy` nuốt lệnh); `ProjectsScreen` tự validate `_folder` khi workspace thay đổi.
- **Chưa xác minh:** CI build Studio + Runner + ký và **xác nhận trên máy thật** rằng ngôi sao của người dùng hết xanh lá khi chạy bằng Runner OpenGL ES; không có thiết bị/Android SDK/local Flutter nên chưa đo được cảm giác gõ.

### Đợt B: Multi-project riêng biệt, mỗi project có `main.lua` (31/12/2026)

- **Mô hình lưu trữ:** WebView giữ index `pluse_studio_projects_v1` và từng workspace tại `pluse_studio_project_v1:<id>`; key cũ `pluse_studio_workspace_v2` được migrate tự động vào project `pluse-starter` và vẫn ghi mirror để tương thích bản cũ. Project có `{id, name, createdAt, updatedAt}`; tên cho phép Unicode/dấu cách (tối đa 40 ký tự), id được slug hoá + timestamp, chặn trùng tên không phân biệt hoa/thường.
- **Bridge (`editor/index.html`, `editor/src/editor-bridge.js`, `editor_screen.dart`):** `listProjects`, `createProject`, `switchProject`, `renameProject`, `deleteProject`; gửi message `project` về Flutter để cập nhật AppBar + danh sách. Chuyển project luôn `persistWorkspace()` (snapshot doc đang mở) trước khi `replaceWorkspace()` (xoá `EditorState` cũ) → không lọt buffer/dirty state giữa project.
- **Flutter UI (`app.dart`, `projects_screen.dart`):** chạm tên project trên AppBar hoặc card Files → bottom sheet **Projects**: tạo mới, chuyển, đổi tên, xoá (xoá project đang mở bị ẩn; luôn giữ lại ít nhất 1 project). Mỗi project có starter riêng nên có nhiều `main.lua` độc lập; chính sách `main.lua` đợt A (bảo vệ mặc định + force có xác nhận + reset starter) áp dụng trong từng project.
- **Bằng chứng local:** `tools/editor_cm_test.cjs` **27/27 PASS**, trong đó test multi-project: tạo A sửa `main.lua` + thêm `player.lua`, tạo B có starter sạch, chuyển qua lại khôi phục đúng từng `main.lua`/file, đổi tên/xoá B, chặn xoá project cuối, chặn tên trùng/rỗng, kiểm tra message `project` gửi host. `python3 tools/bundle_editor.py` 0 external script; Lua lint 5/5 + unit Lua 5/5.
- **Risk đã xét khi làm đợt B:** mất data khi chuyển (snapshot + persist trước), trạng thái CM cũ (clearDocuments trong replaceWorkspace), localStorage lỗi/parse hỏng (try/catch + fallback starter), trùng tên/id, xoá project đang mở hoặc project cuối, race `ready` ↔ `listProjects()` (await `_ready.future`), Files không refresh (message `workspace` tăng `workspaceVersion`).
- **Chưa xác minh:** CI build APK v0.1.8 + Runner đã vá OpenGL ES và **xác nhận trên máy thật** (tạo/chuyển project, chạy game đợt A hết xanh lá, cảm giác gõ).

### CI & phát hành v0.1.8 (Studio + Runner OpenGL ES) (01/01/2027)

- Commit `5c1c1b0` (đợt A + B): `Editor Tests (CodeMirror 6)` run **52944691832 success** (27/27 PASS, bundle đồng bộ); `Build Pluse Studio Android APK` run **52944691853 success**; `Build Android APKs (Pluse Studio + Pluse Runner)` run **52944691969 success** (đã áp `tools/prepare_runner_intent.py` lên source pin, biên dịch LÖVE 12.0 thành công với patch `GameActivity`); `Sign Pluse Runner test APK` run **53109880264 success** (`apksigner verify` qua).
- APK đã tải & kiểm tra:
  - `Pluse-Studio-v0.1.8.apk`: 46,655,806 bytes, SHA-256 `702509a9afc40f82412339a8bd3990aeb729d7e722e3815502f623f79b4e46b7`; `assets/flutter_assets/assets/editor/index.html` khớp byte-for-byte với repo, có `__pluseListProjects`/`__pluseCreateProject`/`__pluseSwitchProject`/`__pluseRenameProject`/`__pluseDeleteProject`, `pluse_studio_projects_v1`, `--magenta: #ff79c6`, `__pluseResetWorkspace`, `version: "0.1.8"`, không còn legacy cursor watcher.
  - `Pluse-Runner-v0.1.8.apk`: 56,260,426 bytes, SHA-256 `8e41bdc6a7b94397f7b499a0c87079ff8f1743f6b7fe174423b0354e64f7ac66`, 1033 entries; dex có `--excluderenderers`, `vulkan`, `copyGameToCache`; có `liblove.so`. **Runner bản ký test này là bản cài mới**, không cập nhật đè bản ký khóa khác.
- GitHub Release **v0.1.8**: https://github.com/Netuan/love2d-engine-pluse-studio/releases/tag/v0.1.8
  - https://github.com/Netuan/love2d-engine-pluse-studio/releases/download/v0.1.8/Pluse-Studio-v0.1.8.apk
  - https://github.com/Netuan/love2d-engine-pluse-studio/releases/download/v0.1.8/Pluse-Runner-v0.1.8.apk
  - CLI (repo private): `gh release download v0.1.8 -R Netuan/love2d-engine-pluse-studio -p 'Pluse-Studio-v0.1.8.apk'` và tương tự cho `Pluse-Runner-v0.1.8.apk`.
- **Chưa có device proof:** vẫn cần người dùng cài cả hai APK v0.1.8 trên Android thật, bấm Run với `main.lua` tự viết để xác nhận hết xanh lá, chuyển project, mở/di chuyển folder và đo cảm giác gõ.

### Public hóa repo để chia sẻ link APK (01/01/2027)

- Người dùng báo link release trả **404 khi gửi cho người khác** do repo private (GitHub trả 404 cho người chưa có quyền). Đã xác nhận chọn **public hóa repo hiện tại** thay vì tạo mirror hoặc mời collaborator.
- Trước khi đổi: quét `git log --all -p` (trừ bundle lớn) + working tree theo mẫu `gh[pousr]_`, `sk-`, `AIza`, Bearer token → **0 kết quả**; `.agents/`, `.env*` nằm trong `.gitignore`.
- `gh repo edit Netuan/love2d-engine-pluse-studio --visibility public --accept-visibility-change-consequences` → `PUBLIC`.
- Kiểm chứng **không xác thực** (curl): repo page `200`, release page `200`, cả `Pluse-Studio-v0.1.8.apk` và `Pluse-Runner-v0.1.8.apk` trả `206` + `application/vnd.android.package-archive`.
- Lưu ý: Runner APK v0.1.8 ký bằng **test keystore tạm**; nếu sau này đổi khóa ký thì người cài bản này phải gỡ cài đặt trước khi cài bản mới.
