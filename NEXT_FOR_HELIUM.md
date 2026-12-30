# NEXT_FOR_HELIUM — Kế hoạch tiếp theo cho Gemini Helium

> Cập nhật 30/12/2026. Đọc `AGENTS.md`, `PLAN.md` và bắt buộc đọc `docs/LOVE_RUNNER_ARCHITECTURE.md` trước khi sửa Runner.
> Mục tiêu ngắn hạn: **hoàn tất bằng chứng Phase 0 → chốt sang Phase 1.**

## Trạng thái bàn giao hiện tại

**Đã có trong workspace** (scaffold có sẵn — rà soát, không viết lại từ đầu):

| Thành phần | Đường dẫn | Ghi chú |
|---|---|---|
| Flutter UI shell (mock data) | `app/` | `lib/main.dart`, các màn hình projects/editor/runner/chat/settings, theme Tokyo Night, `services/` (github, ai, quota, tools) |
| Editor HTML/CSS/JS | `editor/index.html`, `editor/src/editor-bridge.js` | Bản preview tự chứa: `editor/pluse-studio-preview.html` (do `tools/bundle_editor.py` tạo) |
| LÖVE Runner | `native/`, `native/template/` | Chốt companion APK riêng, package `studio.pluse.runner`; template `main.lua` sẽ được gửi dưới dạng `.love` qua Android Intent |
| Tool & probe | `tools/` | `check_env.sh`, `lua_lint.py`, `run_lua_tests.lua`, `verify_phase0.mjs`, `build_handoff.py`, `bundle_editor.py` |
| Test Lua | `tests/test_pluse_math.lua` | lint + test đã pass local (theo ghi chú trong PLAN.md) |
| CI workflows | `.github/workflows/` | `lua-ci.yml`, `flutter-android.yml`, `flutter-ios.yml` — chưa push lên GitHub lần nào |
| Design & brief | `docs/DESIGN_TOKYO_NIGHT.md`, `.pluse/project.json` | Palette Tokyo Night, cấu hình project |

**Chưa có / đang chặn:**
- Chưa có Pluse Runner companion APK được build/xác nhận trên thiết bị; chưa xong P0.7/B5.
- Local vẫn **chưa có** `flutter`, `dart`, `java`, Android SDK, `love` → build Android APK qua GitHub Actions CI.
- Runner flow đang được triển khai theo hai APK. Không mô tả launcher là chạy được cho đến khi đạt checklist trong `docs/LOVE_RUNNER_ARCHITECTURE.md`.
- Đã có `docs/phase0-results.md` (bằng chứng B1 + editor + AI adapter); chưa có `docs/phase0-report.md`.
- Đã `git init -b main` + commit local ở thư mục dự án (có `.gitignore`); chưa có remote/push.

## Kết nối MCP — `pluse-studio` (đã cấu hình)

- **Server:** `tools/mcp/pluse_mcp.mjs` — Node thuần, stdio, không phụ thuộc gói ngoài, chỉ ghi log ra stderr.
- **Config workspace:** `.agents/mcp_config.json` (tạo bằng `python3 tools/install_mcp.py`). Trên máy chạy Antigravity khác phải chạy lại lệnh này để đường dẫn tuyệt đối đúng; thêm `--global` nếu muốn ghi vào `~/.gemini/config/mcp_config.json`. Cần bật **Workspace Trust** trong Antigravity để nạp MCP workspace.
- **Resources:** `pluse://status` (JSON trạng thái), `pluse://plan`, `pluse://next`, `pluse://agents`, `pluse://evidence` (docs/phase0-results.md).
- **Tools:**
  - `pluse_status` — trạng thái mới nhất: checkbox PLAN.md, file đã có, toolchain, `gh auth`, bằng chứng gần nhất. **Gọi đầu mỗi phiên.**
  - `pluse_list_docs`, `pluse_get_doc` — đọc tài liệu trong workspace (chặn path traversal).
  - `pluse_append_evidence(title, content)` — ghi bằng chứng thật vào `docs/phase0-results.md` kèm timestamp UTC.
  - `pluse_tick_plan(match, checked)` — tick/bỏ tick 1 dòng checkbox trong `PLAN.md` (match phải duy nhất).
  - `pluse_run_checks` — chạy local `check_env.sh`, `lua_lint.py`, `run_lua_tests.lua`, `verify_phase0.mjs --dry-run` (nếu có).
  - `pluse_rebuild_handoff` — dựng lại `handoff.html` và `editor/pluse-studio-preview.html`.
- **Prompt:** `pluse_start_phase0` — bắt đầu phiên Phase 0 theo đúng quy trình MCP.
- **Quy trình chuẩn:** `pluse_status` → làm việc → `pluse_run_checks` → `pluse_append_evidence` (log thật) → `pluse_tick_plan`.

## Nguyên tắc làm việc cho Helium

1. Mỗi phiên đọc `AGENTS.md` + `PLAN.md` + file này.
2. Mỗi bước xong phải có **bằng chứng thật** (log lệnh, output, ảnh, link workflow) ghi vào `docs/phase0-results.md`. Không có bằng chứng = chưa xong.
3. Không báo hoàn thành khi chưa chạy kiểm chứng; không `TODO`/stub/hardcode cho pass; không sửa test để pass.
4. Không tự đổi kiến trúc/stack, không thêm dịch vụ trả phí, không hardcode token. Token đọc từ env (`GITHUB_TOKEN`).
5. Commit message: `[agent] <mô tả>`; tick checkbox trong `PLAN.md` khi thực sự xong.
6. **Chưa làm multi-agent (Phase 4)** cho tới khi người dùng duyệt.

---

## Việc tiếp theo — thứ tự ưu tiên

### B1. Rà soát scaffold + kiểm tra local (làm ngay, không cần token)

- Chạy `bash tools/check_env.sh` → xác nhận toolchain có/không.
- Chạy `node tools/verify_phase0.mjs --dry-run` → xem probe chạy được ở chế độ dry-run.
- Chạy lint + test Lua local (`python3 tools/lua_lint.py`, `lua tools/run_lua_tests.lua`) → xác nhận pass, ghi log.
- Đọc nhanh `app/`, `editor/`, `native/`, workflows: ghi ra `docs/phase0-results.md` cái gì là thật, cái gì còn mock.
- **Bằng chứng:** output các lệnh trên vào `docs/phase0-results.md`.

### B2. Đưa dự án lên GitHub (cần người dùng cấp quyền)

- ~~Init git repo **riêng** ở thư mục dự án (không push thư mục home); thêm `.gitignore`; commit toàn bộ scaffold.~~ **Đã làm local (27/12/2026)** — còn tạo repo remote + push.
- Khi người dùng đã `gh auth login` hoặc cung cấp `GITHUB_TOKEN` (fine-grained PAT cần quyền **Contents: Read and write** + **Workflows: Read and write** để push `.github/workflows/`, và **Administration: Read and write** nếu tạo repo bằng token; không cần `models:read` vì GitHub Models đã retired):
  - tạo repo private `love2d-engine-pluse-studio`, push nhánh `main`.
  - không ghi token vào file/commit; không in token ra log.
- **Bằng chứng:** URL repo, `git log --oneline`, trạng thái push.

### B3. Chạy probe Phase 0 thật (sau khi có token)

- `GITHUB_TOKEN=... node tools/verify_phase0.mjs --repo <owner/repo>` → kiểm tra Contents API: tạo file, đọc, cập nhật kèm SHA, conflict khi SHA cũ, presence branch + ETag.
- **GitHub Models đã retired 30/07/2026** (docs.github.com/github-models) → không probe endpoint cũ. `node tools/verify_phase0.mjs --models` hiện chỉ kiểm tra catalog công khai của OpenRouter.
- **Provider AI đã chốt (27/12/2026): OpenRouter mặc định + BYOK presets**; đã cập nhật `app/lib/services/ai/ai_provider.dart` (`OpenAiCompatibleProvider`: chat, streamChat SSE, listModels, lỗi status code). Còn cần API key/OAuth để gọi 1 model thật (streaming, quota/lỗi 401/403/429) và ghi kết quả vào `docs/phase0-results.md`.
- **Bằng chứng:** output probe đã che token.

### B4. GitHub Actions + build APK

- Push lên GitHub để `lua-ci.yml` chạy → xem check xanh; đọc check run qua API.
- Chạy `flutter-android.yml` → tải artifact APK → cài trên máy Android thật → chụp màn hình UI shell + ghi logcat.
- Ghi link/ID workflow run vào `docs/phase0-results.md`.
- **Bằng chứng:** workflow run xanh + APK cài được trên máy.

### B5. Pluse Runner companion APK (Android MVP)

- Đọc đầy đủ decision/contract/acceptance trong `docs/LOVE_RUNNER_ARCHITECTURE.md`.
- Nối `RunnerScreen` → export CodeMirror buffers → zip `.love` ở cache Studio → FileProvider read URI → `ACTION_SEND` explicit tới package `studio.pluse.runner`.
- CI build riêng Pluse Runner từ `love2d/love-android` pin `1c89bb0b2e35ac497e6b8f3f159c73df32cd5cb4` và Pluse Studio APK. Upload artifacts riêng; hướng dẫn cài cả hai.
- Build/cài cả hai trên Android ARM64, thử nhận URI, chạy template, Back quay lại; thử thiếu Runner, path traversal và file >24 MiB. Lấy logcat + ảnh/video. Chưa tick B5 nếu thiếu CI/device proof.
- Giới hạn MVP: không có stdout/stderr hoặc stop game từ Studio; không làm iOS runner trong task này.
- Nếu kẹt > 1 ngày: dừng, ghi rõ điểm kẹt + phương án, báo người dùng.
- iOS: giữ workflow `flutter-ios.yml`; chưa build trong Phase 0 Android (cần macOS runner + sau này eSign).
- **Bằng chứng:** APK cài được, bấm Run hiện game "Hello Pluse", Back về Flutter.

### B6. Hoàn thiện Phase 0 → xin duyệt Phase 1

- Viết `docs/phase0-report.md`: kết quả B1–B5, bằng chứng, rủi ro, đề xuất điều chỉnh `PLAN.md`.
- Tick checkbox Phase 0 trong `PLAN.md`; chạy `python3 tools/build_handoff.py` nếu muốn cập nhật `handoff.html`.
- Hỏi người dùng duyệt trước khi sang Phase 1 (editor + LÖVE + đồng bộ GitHub thật).

---

## Định nghĩa hoàn thành Phase 0

- Có `docs/phase0-results.md` + `docs/phase0-report.md` với bằng chứng thật cho từng mục.
- Repo GitHub private đã push, Actions xanh, APK Flutter + LÖVE cài chạy được trên máy Android thật.
- Có kết luận provider AI thay thế (đề xuất OpenRouter) hoạt động + quota thực tế.
- Người dùng duyệt sang Phase 1.

## Prompt ngắn để bắt đầu với Helium

```text
Đọc AGENTS.md, PLAN.md và NEXT_FOR_HELIUM.md trong workspace.
Dùng Gemini Helium. Nếu MCP pluse-studio đã kết nối: gọi pluse_status trước,
rồi làm theo mục "Việc tiếp theo": bắt đầu B1 (chạy check_env, probe dry-run,
lint/test Lua local, rà soát scaffold), ghi kết quả bằng pluse_append_evidence.
Đến B2 thì xin tôi đăng nhập GitHub / cấp token trước khi push hoặc chạy probe thật.
Mỗi bước phải có bằng chứng thật; chưa làm multi-agent.
```
