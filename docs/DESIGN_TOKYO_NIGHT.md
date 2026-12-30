# Design System — Tokyo Night Deep (High-Contrast Portrait)

> Pluse Studio · Love2D Engine | Cập nhật: 27/12/2026 (bản tối hơn, tương phản cao)

## 1. Triết lý UI

- **Portrait-first (màn hình dọc):** tối ưu thao tác 1 tay trên điện thoại, nút hành động chính nằm ở vùng ngón cái.
- **Tối sâu, tương phản cao, chuyên nghiệp:** nền sâu gần đen kiểu OLED (`#0c0e14` / `#11131c`), chữ sáng rõ (`#e4e8f7`), viền mảnh sắc nét (`#282e44` / `#3e4666`), loại bỏ cảm giác mờ/đục.
- **Hai chế độ Run:**
  - **MVP companion Runner:** Studio đóng gói `.love` và mở Pluse Runner app full-screen; Android Back quay về Studio. Console hiện chỉ ghi launch result, chưa có log live.
  - Preview Windowed trong Studio cần runtime PlatformView/bridge in-process; chưa thuộc kiến trúc hai APK và không được trình bày như tính năng hoạt động.

## 2. Bảng màu Tokyo Night Deep (High Contrast)

| Token | Hex | Mục đích |
|---|---|---|
| `bgDark` | `#0c0e14` | Nền đáy OLED, bottom nav, gutter editor |
| `bg` | `#11131c` | Nền chính app & editor |
| `surface` | `#161925` | Top bar, drawer, sheet, input bar |
| `surfaceElevated` | `#1d2130` | Card project, bubble AI, chip |
| `selection` | `#253256` | Vùng chọn, item active |
| `border` | `#282e44` | Viền mảnh mặc định |
| `borderStrong` | `#3e4666` | Viền focus, card nổi bật |
| `fg` | `#e4e8f7` | Chữ chính (tương phản cao) |
| `fgMuted` | `#b8c2e0` | Chữ phụ sắc nét |
| `comment` | `#747fa6` | Ghi chú, line number, label phụ (đủ sáng để dễ đọc) |
| `blue` | `#82aaff` | Accent chính, hàm Lua |
| `cyan` | `#89ddff` | Tham số, API, sync |
| `purple` | `#c792ea` | Keyword Lua, AI assistant |
| `green` | `#a9dc76` | String, Run, verify PASS, online |
| `teal` | `#73daca` | Property, module, tag |
| `yellow` | `#ffd166` | Warning, soft lock, editing |
| `orange` | `#ff9e64` | Number, quota cảnh báo |
| `red` | `#ff757f` | Error, conflict SHA, BLOCKED |

## 3. Mapping vào Code

- Flutter: `app/lib/theme/tokyo_night.dart`
- Runner launcher (companion APK): `app/lib/features/runner/runner_screen.dart`; contract chi tiết `docs/LOVE_RUNNER_ARCHITECTURE.md`
- Editor WebView (CodeMirror 6): `editor/styles/tokyo-night.css`
- Bản xem trước UI tương tác: `editor/index.html`
