---
description: "Bối cảnh, quyết định đã chốt và luật làm việc của Love2D Engine - Pluse Studio (dùng cho Antigravity / Gemini Helium)"
---

# Love2D Engine · Pluse Studio — AGENTS.md

Bạn là coding agent làm việc trong dự án này (ưu tiên **Gemini Helium** để xây nền). Trao đổi với người dùng bằng tiếng Việt, ngắn gọn, thực tế.

## 0. Trạng thái hiện tại (27/12/2026)

- Đã có tài liệu: `PLAN.md`, `AGENTS.md`, `NEXT_FOR_HELIUM.md`, `handoff.html` (bản HTML tổng hợp, tạo bằng `tools/build_handoff.py`).
- Đã có scaffold: `app/` (Flutter UI shell + services), `editor/` (HTML/CSS/JS + bản tự chứa `editor/pluse-studio-preview.html`), `native/template/` (LÖVE template), `tools/` (lint/test/probe/build), `.github/workflows/` (lua-ci, flutter-android, flutter-ios), `docs/`, `.pluse/project.json`.
- Chưa có: GitHub repo remote / `gh` chưa login; `docs/phase0-results.md`; nhúng LÖVE native thật (runner mới là mock); git repo riêng của dự án.
- Máy AntiGem hiện có: `lua`, `luajit`, `node`, `npm`, `python3`, `git`, `gh`. **Chưa có**: `flutter`, `dart`, `java`, Android SDK, `love` → build APK/IPA qua GitHub Actions CI.
- Việc cần làm trước: hoàn tất bằng chứng **Phase 0** (xem `NEXT_FOR_HELIUM.md` mục "Việc tiếp theo" B1–B6) rồi mới sang Phase 1. **KHÔNG** triển khai Phase 4 multi-agent khi người dùng chưa yêu cầu.

## 1. Mục tiêu & quyết định đã chốt — không tự thay đổi

- **App native Android + iOS**, không phải web app/webview wrapper.
- **Stack:** Flutter (Dart) làm vỏ app; nhúng **LÖVE native** (love-android / love-ios, LÖVE 12.x, zlib); editor Lua dùng **CodeMirror 6** trong WebView; HTML/CSS/JS chỉ dùng cho editor và hiển thị nội dung AI.
- **"Server" = GitHub**, không VPS:
  - Mỗi project = 1 GitHub repo private; đọc/ghi file qua GitHub Contents / Git Data API, luôn gửi kèm `sha` để phát hiện xung đột.
  - Đăng nhập: GitHub OAuth device flow hoặc fine-grained PAT; token lưu secure storage, không hardcode.
  - AI: **GitHub Models đã retired 30/07/2026** → không dùng. **Đã chốt (27/12/2026): OpenRouter là provider mặc định** qua 1 adapter OpenAI-compatible (chat, streaming SSE, listModels) + preset BYOK (Gemini/OpenAI/DeepSeek/Groq/Ollama/custom); quota token/ngày theo model; lưu key trong secure storage (`app/lib/services/ai/ai_provider.dart`: `OpenAiCompatibleProvider`).
  - Kiểm chứng: **GitHub Actions** chạy lint Lua + unit test Lua, đọc kết quả qua check run/commit status.
- **Teamwork MVP:** chỉ hiển thị người kia đang sửa file nào (branch `presence`, `presence/<login>.json`, poll 10–15s có ETag) + **soft lock** tránh ghi đè. **Không chat chữ trong app**; **không sửa đồng thời realtime/CRDT**.
- **Phân phối:** Android cài APK trực tiếp; iOS xuất IPA ký bằng **eSign**; chưa lên App Store.
- **Thứ tự:** code/tool layer + 1 trợ lý AI viết code trước → teamwork → multi-agent.
- **Chống agent làm qua loa:** "Done" do hệ thống chấm bằng bằng chứng thực tế (log, test, exit code), không tin lời khai; reviewer độc lập; worker không được sửa test; báo `PARTIAL`/`BLOCKED` trung thực.

## 2. Kế hoạch đầy đủ (đọc trước khi làm)

@[PLAN.md](PLAN.md)

## 3. Luật làm việc bắt buộc

- Nếu MCP `pluse-studio` đã kết nối: **gọi `pluse_status` đầu mỗi phiên**, ghi bằng chứng bằng `pluse_append_evidence`, tick `PLAN.md` bằng `pluse_tick_plan` khi đã có bằng chứng, chạy `pluse_run_checks` để kiểm tra local. Cấu hình ở `.agents/mcp_config.json` (tạo lại bằng `python3 tools/install_mcp.py`).
- Trước khi báo hoàn thành: **phải chạy kiểm chứng thật** (lệnh/test/log) và dẫn lại bằng chứng. Không có bằng chứng = chưa xong.
- Không làm qua loa: không để `TODO`/stub/hàm rỗng/hardcode cho pass test; không sửa test để test pass.
- Task nhỏ, chia bước rõ ràng; cập nhật checkbox trong `PLAN.md` khi xong; commit message dạng `[agent] <mô tả>` hoặc `[<user>] <mô tả>`.
- Không tự thêm dependency lớn, dịch vụ trả phí, hoặc đổi kiến trúc/stack khi chưa hỏi người dùng.
- Không đưa API key/token vào code hay commit.
- Khi chưa chắc về API/dịch vụ (OpenRouter/BYOK, Actions, LÖVE nhúng): kiểm tra thực tế trước, ghi lại kết quả vào `PLAN.md`.
- Nếu một bước không làm được (thiếu toolchain, thiếu quyền): báo rõ lý do + phương án thay thế, không giả vờ đã xong.

## 4. Việc đầu tiên cho Gemini Helium (Phase 0)

Kế hoạch chi tiết từng task P0.0–P0.8 (việc cần làm, bằng chứng, acceptance, thứ tự ưu tiên):
@NEXT_FOR_HELIUM.md

Tóm tắt:
1. Đọc `PLAN.md`, kiểm tra môi trường thực tế (`flutter`, `java`, Android SDK, `love`, `gh auth status`...).
2. Chọn cách build và hỏi người dùng nếu cần: **GitHub Actions CI (khuyến nghị)** hay cài toolchain local.
3. Tạo khung thư mục: `/app` (Flutter), `/native` (LÖVE), `/editor` (CodeMirror 6), `/docs`, `/tools`.
4. Làm checklist Phase 0 trong `PLAN.md` theo thứ tự P0.0 → P0.8 trong `NEXT_FOR_HELIUM.md`:
   - P0.0 khởi tạo git repo riêng; P0.1 môi trường; P0.2 khung thư mục.
   - P0.3 GitHub API (SHA + conflict), P0.4 presence + ETag, P0.5 AI provider thay thế (đề xuất OpenRouter) + quota, P0.6 Actions lint/test Lua.
   - P0.7 Flutter + LÖVE native chạy "Hello Pluse" trên Android (iOS làm sau qua CI/macOS) — rủi ro nhất, khởi động sớm.
5. Ghi kết quả + bằng chứng vào `docs/phase0-results.md`, cập nhật `PLAN.md`, rồi mới sang Phase 1.
