# PLAN — Love2D Engine · Pluse Studio

> Cập nhật: 31/12/2026. Tài liệu kế hoạch dự án (chưa phải code).

## 1. Mục tiêu và các quyết định đã chốt

- **Sản phẩm:** app native **Android + iOS** (không phải web) để viết và chạy game LÖVE/Lua trên điện thoại, tích hợp AI viết code và hệ thống đa agent.
- **Stack:** Flutter (Dart) làm vỏ Pluse Studio; game chạy trong companion app **Pluse Runner** (LÖVE 12.x, Android MVP), nhận project `.love` qua Android Intent; HTML/CSS/JS chỉ dùng cho editor (CodeMirror 6) và hiển thị nội dung AI. Quyết định ngày 30/12/2026, chi tiết tại `docs/LOVE_RUNNER_ARCHITECTURE.md`.
- **Phân phối:** Android cài APK trực tiếp; iOS xuất IPA ký bằng **eSign**. Chưa lên App Store.
- **"Server":** dùng **GitHub** thay cho VPS:
  - Mỗi project = 1 GitHub repo private (hoặc folder trong repo chung).
  - Đọc/ghi file qua GitHub Contents / Git Data API, kèm `sha` để phát hiện xung đột.
  - Đăng nhập bằng GitHub OAuth (device flow) hoặc fine-grained PAT; token lưu trong secure storage.
  - Kiểm chứng code bằng **GitHub Actions** (lint + unit test Lua → commit status).
- **AI (chốt 27/12/2026 — GitHub Models đã bị khai tử từ 30/07/2026):** không còn dùng GitHub Models. **Đã chốt: OpenRouter là provider mặc định** + **1 adapter OpenAI-compatible** dùng chung cho các preset BYOK (Gemini, OpenAI, DeepSeek, Groq, Ollama, custom URL). OpenRouter có ~500 model (Claude, GPT, Gemini, DeepSeek, Qwen…; nhóm `:free` giới hạn lượt), đăng nhập bằng OAuth PKCE hoặc API key lưu secure storage. Đã thay `GitHubModelsProvider` bằng `OpenAiCompatibleProvider` (chat, streaming SSE, listModels, lỗi có status code) trong `app/lib/services/ai/ai_provider.dart`; còn chờ key thật để probe trực tiếp.
- **Teamwork (MVP):** chỉ **hiển thị người kia đang sửa file nào** (presence theo file) + **soft lock** tránh ghi đè. **Không chat chữ trong app**, **không sửa đồng thời realtime/CRDT**.
- **Thứ tự triển khai:** làm code/tool layer + 1 trợ lý AI viết code trước → teamwork → multi-agent.

## 2. Kiến trúc

```
Flutter app (Android / iOS)
 ├─ Project & file manager  ── GitHub API (Contents/Git Data, SHA, commit)
 ├─ Editor Lua (WebView CodeMirror 6)
 ├─ Game runner ── MethodChannel + ACTION_SEND ── Pluse Runner (separate APK)
 ├─ AI Chat + quota panel ── Provider adapter (OpenAI-compatible: OpenRouter / BYOK)
 ├─ Presence + soft lock ── branch `presence` (poll 10–15s, ETag)
 └─ Tool layer (list/read/write/patch/run/log/verify) — nền cho AI & agent
GitHub repo (mỗi project)
 ├─ nhánh main: code game (main.lua, conf.lua, ...)
 ├─ nhánh `presence`: presence/<login>.json
 ├─ .pluse/project.json: Project Brief (mục tiêu, quy ước, cấu trúc)
 └─ GitHub Actions: lint Lua + unit test → check run
```

### Thành phần chính

1. **Flutter shell:** quản lý project, cây file, editor, chat AI, quota, cài đặt, màn hình chạy game.
2. **Pluse Runner:** app companion build từ `love-android`; Studio share archive `.love` bằng content URI read-only. MVP chuyển app full-screen; stdout/stop từ Studio và iOS runner để sau.
3. **Tool layer:** các hàm thuần `list_files`, `read_file`, `write_file/patch`, `run_game`, `get_logs`, `verify_task`. AI và agent chỉ gọi các hàm này.
4. **GitHub service:** auth, tạo repo, đọc/ghi file kèm SHA, commit, branch presence, đọc check run của Actions.
5. **AI service:** provider adapter (OpenAI-compatible) gọi OpenRouter/BYOK, streaming chat, function calling, đếm token/quota theo ngày/model. (GitHub Models đã retired 30/07/2026 — không dùng.)

## 3. Cấu trúc thư mục dự kiến

```
/app                     Flutter app (lib/, android/, ios/)
  lib/features/          editor, projects, runner, chat, presence, settings
  lib/services/          github, ai, tools, quota
/native                  mã nhúng LÖVE (love-android, love-ios) + patch
/editor                  bundle CodeMirror 6 (HTML/CSS/JS)
/docs                    tài liệu, PLAN.md
/tools                   script kiểm tra, build, test
```

## 4. Lộ trình

### Phase 0 — Khảo sát & kiểm chứng
- [x] Thử GitHub API: OAuth device flow / PAT → tạo repo → ghi file kèm SHA → conflict khi SHA cũ. *(PASS 27/12/2026: repo private `Netuan/love2d-engine-pluse-studio`; probe stale SHA nhận HTTP 409; `gh auth status` scopes `gist,read:org,repo,workflow`)*
- [x] Thử branch `presence` + polling ETag giữa 2 tài khoản. *(PASS 27/12/2026: tạo branch `presence` + `presence/Netuan.json`; probe gửi `If-None-Match` nhận `304 Not Modified`; phía 2 tài khoản thật vẫn chờ collaborator)*
- [ ] Chốt + thử AI provider thay GitHub Models (**đã chốt OpenRouter mặc định + BYOK preset**; đã có adapter `OpenAiCompatibleProvider`; chờ API key/OAuth để gọi thử thật streaming/401/429 và ghi bằng chứng)
- [x] Thử GitHub Actions: workflow lint + unit test Lua, đọc check run. *(PASS 27/12/2026: `Lua CI` run 52107260207 success trên `main`; lint + test LuaJIT & Lua 5.1 pass)*
- [ ] Kiểm chứng Studio → Pluse Runner companion chạy "Hello" trên Android (iOS qua CI/macOS để sau). *(Đã sửa luồng nhận `.love` và build/ký lại: run [`52930315703`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52930315703), sign [`52933545780`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52933545780); còn chờ xác nhận Intent, game và quay lại Studio trên máy Android thật. B5 chưa hoàn tất.)*
- [x] Chốt cách build: cài toolchain local hay build APK/IPA bằng GitHub Actions. *(Chốt: GitHub Actions CI; APK debug tải về 87.1 MB, 151 entries, có AndroidManifest + 5 dex + flutter_assets)*

### Ghi nhận tiến độ dựng nền (27/12/2026)
- Đã kiểm tra môi trường qua `tools/check_env.sh`: có `lua` 5.1.5, `luajit` 2.1, `node` v26.13.1, `pnpm` 12.22.0, `python3` 3.14.10, `git`, `gh` 2.105.0 (chưa login). Thiếu `flutter`, `dart`, `java`, `javac`, `gradle`, `adb`, `love`, `luacheck`, `busted`.
- Đã dựng khung thư mục theo kiến trúc: `/app`, `/editor`, `/native/template`, `/tests`, `/tools`, `/docs`, `/.pluse`, `/.github/workflows`.
- Đã thiết kế UI màn hình dọc theme **Tokyo Night** (`docs/DESIGN_TOKYO_NIGHT.md`, `app/lib/theme/tokyo_night.dart`, `editor/styles/tokyo-night.css`, bản xem trước tương tác offline `editor/index.html`).
- Đã kiểm chứng thực tế local: `tools/lua_lint.py` (5/5 file, 0 lỗi, 0 cảnh báo), `tools/run_lua_tests.lua` (5/5 pass trên cả LuaJIT và Lua 5.1), `editor/src/editor-bridge.js` + JS trong `editor/index.html` pass `node --check`.
- **Chưa kiểm chứng được do thiếu SDK/token:** `flutter analyze`/build APK/IPA, LÖVE native runner, và các API GitHub live.
- **Khai tử GitHub Models (kiểm chứng 27/12/2026):** `docs.github.com/github-models` + GitHub Changelog 30/07/2026 xác nhận GitHub Models đã retired hoàn toàn (playground, model catalog, inference API, BYOK). Đã bỏ khỏi kế hoạch AI; người dùng đã chốt **OpenRouter mặc định + BYOK presets**.
- **Quyết định editor (28/12/2026):** rebuild editor từ đầu trên **CodeMirror 6** (`editor/src/pluse-codemirror.js`, bundle offline `editor/vendor/pluse-codemirror.js`) vì overlay textarea + gutter/highlight tự vẽ bị lệch caret/active-line/status trên WebView Android (lỗi vẫn còn ở v0.1.1). CM6 sở hữu duy nhất caret, selection, active-line, gutter, word wrap, undo/redo, IME; Flutter WebView chỉ còn file tabs + editor + status + quick bar. Regression `tools/editor_cm_test.cjs`: 23/23 PASS; workflow `editor-tests.yml` kiểm tra bundle + test; APK v0.1.2 đã build qua CI (run `52298985230`) và phát hành GitHub Release (bằng chứng trong `docs/phase0-results.md` mục 4.6).
- **GitHub auth (hướng dẫn người dùng):** cần `gh auth login` (device flow) hoặc fine-grained PAT quyền Contents/Workflows (và Administration nếu tạo repo bằng token) trước khi push/probe thật.

### Phase 1 — Lõi app (chưa AI)
- [ ] Flutter app: danh sách project, tạo/mở project gắn GitHub repo.
- [ ] Editor Lua (CodeMirror 6), lưu file → commit/push; xử lý conflict bằng diff. *(Nền CodeMirror 6 + test 23/23 đã xong 28/12/2026; còn lưu/commit lên GitHub + xử lý conflict bằng diff)*
- [ ] Workspace file manager: file/folder CRUD, import/export file và project. *(Studio-only CI run `52924597447` PASS; còn chờ kiểm tra SAF trên Android thật.)*
- [ ] Bấm Run → gửi `.love` qua Intent tới Pluse Runner companion APK; Back quay về Studio. (stdout/lỗi live chưa có trong MVP)
- [ ] Presence file-level + soft lock giữa 2 tài khoản.
- [ ] Tool layer cơ bản (`list/read/write/run/log`).

### Ghi nhận hoàn thiện Code/Files (31/12/2026)
- Lua highlight được tinh chỉnh theo token: keyword, lời gọi hàm, LÖVE API, string, number và comment có màu phân biệt; cỡ mặc định mới là 10.5 CSS px.
- Giảm công việc trên đường gõ: không tạo bản sao chuỗi toàn file cho từng ký tự; snapshot/lưu localStorage theo debounce và khi cần; autocomplete chỉ đọc vùng nhỏ quanh caret.
- Flutter Files nối vào workspace WebView thay cho danh sách tĩnh: tạo/xóa/nhân bản/đổi tên/di chuyển file hoặc cây thư mục; import/export được mô tả tại `docs/WORKSPACE_FILE_MANAGEMENT.md`.
- Import/export ZIP, `.love`, JSON và file text dùng Android Storage Access Framework. Import project xác nhận trước khi thay workspace; path collision bị từ chối.
- Studio-only Android CI run [`52924597447`](https://github.com/Netuan/love2d-engine-pluse-studio/actions/runs/52924597447) PASS: `flutter analyze`, test, Gradle APK build và artifact upload. APK version `0.1.6+7`.
- **Giới hạn còn lại:** binary asset chưa được hỗ trợ, iOS picker chưa có; cần test gõ và SAF import/export trên Android thật trước khi đánh dấu xong.

### Phase 2 — Trợ lý AI đơn
- [ ] Chat AI (1 model mạnh) qua provider đã chốt (OpenRouter/BYOK), streaming.
- [ ] Function calling vào tool layer: đọc/ghi/sửa file, chạy game, đọc log lỗi, tự sửa.
- [ ] Bắt buộc bằng chứng khi báo hoàn thành (tool output/log), trạng thái do hệ thống chấm.
- [ ] Bảng quota token/ngày theo model; cảnh báo khi gần hết.
- [ ] `verify_task`: lint Lua + unit test (local hoặc GitHub Actions).

### Phase 3 — Teamwork
- [ ] Mời collaborator GitHub cho repo; trạng thái online/đang sửa file nào.
- [ ] Soft lock file đang được người khác sửa; xử lý conflict khi lưu.
- [ ] Lịch sử revision/rollback (commit + diff); ghi chú task thay cho chat.
- [ ] (Tùy chọn sau) chat chữ dạng file JSONL hoặc GitHub Issues.

### Phase 4 — Multi-agent
- [ ] Vai trò: 1 Quản lý (model mạnh) + nhóm (1 kĩ sư trưởng + 2–3 worker model nhỏ) + 1–2 Reviewer độc lập.
- [ ] Task Contract + Project Brief dùng chung; nhóm sở hữu khu vực file cố định.
- [ ] Giao tiếp bằng tin nhắn cấu trúc (`QUESTION`, `RESULT`, `HANDOFF`, `BLOCKER`), giới hạn lượt.
- [ ] Pipeline chống "làm qua loa": reviewer khác model, test ẩn/khóa không cho worker sửa, tối đa 2 vòng sửa rồi escalate, trust score, khuyến khích báo PARTIAL/BLOCKED.
- [ ] Quota scheduler: hạn mức token/ngày từng model, chừa ~20% cho Quản lý + Reviewer.
- [ ] Task board + log cho người dùng duyệt cuối.

### Phase 5 — Mở rộng (tùy chọn)
- [ ] Thêm API/module Lua cho Pluse Engine, import asset, export `.love`/APK.
- [ ] Preview game trong editor bằng PlatformView.
- [ ] Đồng bộ realtime/CRDT nếu thật sự cần.
- [ ] Chat, thông báo đẩy, nhiều nhóm agent hơn.

## 5. Cơ chế chống agent làm qua loa

```
PENDING → WORKING → SELF_CHECK → REVIEW ──PASS──► VERIFIED → DONE
                        ▲           │
                        └─ REWORK ◄─┘ (tối đa 2 vòng) → ESCALATE
```

- Task nhỏ, tiêu chí nghiệm thu kiểm chứng được (Definition of Done).
- "Done" do hệ thống chấm dựa trên bằng chứng (log, test, exit code), không tin lời agent.
- Reviewer độc lập đọc diff, đối chiếu từng tiêu chí; bắt TODO/stub/hardcode/happy-path.
- Worker không được ghi vào thư mục test; test ẩn do reviewer/tester chạy.
- Báo `PARTIAL`/`BLOCKED` trung thực được ưu tiên hơn "done khống"; tái phạm giảm trust score.
- Người dùng duyệt cuối trên task board; mọi patch có thể rollback.

## 6. Định dạng dữ liệu trên GitHub

- `presence/<github-login>.json`: `{ "file": "src/main.lua", "editing": true, "ts": 1798... }`; quá 30–40s không cập nhật → offline.
- `.pluse/project.json`: Project Brief (tên, mục tiêu, quy ước code, cấu trúc thư mục, model/quota).
- Commit message: `[<login>] <mô tả>` hoặc `[agent:<role>] <mô tả>`.
- Ghi file luôn kèm `sha` bản đã đọc; lệch SHA → hiện diff, người dùng chọn tải lại/ghi đè.

## 7. Rủi ro và môi trường

- **Môi trường hiện tại (27/12/2026):** có `lua`, `luajit`, `node`, `python3`, `git`, `gh`; **chưa có** `flutter`, `dart`, `java`, Android SDK, `love`. Cần cài toolchain local hoặc build qua GitHub Actions (khuyến nghị CI cho APK/IPA).
- **iOS:** cần macOS/CI để build IPA; eSign vẫn cần chứng chỉ p12 + provisioning; chứng chỉ dùng chung có thể bị thu hồi.
- **iOS không có LuaJIT JIT** → LÖVE chạy interpreter, ổn cho game 2D.
- **GitHub không realtime:** presence/chat trễ 10–30s, tốn pin do polling; dùng ETag để tiết kiệm rate limit.
- **AI provider:** GitHub Models đã retired 30/07/2026; dùng aggregator/BYOK (OpenRouter, Gemini, OpenCode Zen…). Free tier có rate limit/đổi model; luôn có ít nhất 2 provider dự phòng và không phụ thuộc 1 tài khoản.
- **GitHub Actions:** repo private giới hạn phút/tháng; test Lua nhẹ, chạy LÖVE render trong Actions phức tạp (để sau).
- **Token:** dùng fine-grained PAT quyền tối thiểu (repo) hoặc OAuth; lưu secure storage, không hardcode. Key AI (OpenRouter/…) cũng lưu secure storage.

## 8. Việc tiếp theo

1. Chốt cách build (toolchain local hay GitHub Actions CI).
2. Bắt đầu Phase 0: chốt AI provider thay thế (đề xuất OpenRouter) + GitHub API + Pluse Runner companion.
3. Sau khi chốt kết quả Phase 0, bắt tay vào Phase 1.
