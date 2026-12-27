# Native LÖVE Integration (`/native`)

Thư mục này chứa tài liệu tích hợp **LÖVE 12.x** (`love-android` / `love-ios`) và template game mẫu màn hình dọc.

> **Trạng thái môi trường (27/12/2026):** Máy hiện tại chưa có `java`, Android SDK, `flutter`, `dart`, `love`. Mã nhúng `.so` / `.xcframework` sẽ được kéo/build qua **GitHub Actions CI** sau khi người dùng chốt phương án build.

## Hợp đồng MethodChannel (`studio.pluse.love/runner`)

Flutter gọi xuống native Activity (Android) / ViewController (iOS) thông qua kênh `studio.pluse.love/runner`:

| Method | Args | Kết quả |
|---|---|---|
| `runProject` | `{ "projectPath": String, "entry": "main.lua", "orientation": "portrait" }` | `{ "ok": bool, "sessionId": String, "error"?: String }` |
| `stopProject` | `{ "sessionId": String }` | `{ "ok": bool }` |
| `getLogs` | `{ "sinceSeq": int }` | `{ "logs": [{ "seq": int, "level": "info\|warn\|error", "message": String, "ts": int }] }` |

## Template mẫu (`native/template/`)

- `conf.lua`: cấu hình màn hình dọc (`390x844` mô phỏng điện thoại, `resizable = true`, `highdpi = true`).
- `main.lua`: màn hình demo **Pluse Studio** dùng bảng màu Tokyo Night (`#1a1b26`, `#7aa2f7`, `#bb9af7`, `#9ece6a`), có tương tác chạm tạo vòng sóng ripple.
- `src/pluse_math.lua`: module Lua thuần tách logic để unit test không cần runtime LÖVE.
