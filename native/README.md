# Pluse Runner

Pluse Runner là companion APK Android build từ `love2d/love-android` (LÖVE 12.0). Quyết định, luồng Intent, giới hạn và acceptance được ghi tại [`docs/LOVE_RUNNER_ARCHITECTURE.md`](../docs/LOVE_RUNNER_ARCHITECTURE.md).

## Giao thức Studio → Runner

Flutter gọi MethodChannel `studio.pluse.love/runner`:

| Method | Args | Kết quả |
|---|---|---|
| `getRuntimeStatus` | `{}` | `{ "ok": true, "installed": bool, "packageId": "studio.pluse.runner" }` |
| `runProject` | `{ "files": Map<String,String>, "entry": "main.lua" }` | `{ "ok": bool, "sessionId": String, "error"?: String }` |

Studio lấy workspace CodeMirror hiện tại, nén các file text thành `.love` trong `cache/love_runs`, rồi gửi `ACTION_SEND` với `EXTRA_STREAM`, MIME `application/x-love-game`, package đích rõ ràng và quyền URI read-only. Upstream `IntentReceiverActivity` mở URI bằng LÖVE `GameActivity`. Không ghi file project ra shared storage.

Runner chưa có giao thức trả log Lua về Studio hoặc lệnh Stop từ Studio. Người dùng thoát game bằng Back; log debug lấy từ logcat.

## Build

`.github/workflows/flutter-android.yml` tạo hai artifact riêng:

- `pluse-studio-android-release`: Studio + sender MethodChannel/FileProvider, không chứa `liblove.so`.
- `pluse-runner-android-release`: upstream LÖVE 12.0 đổi app label thành `Pluse Runner`, package `studio.pluse.runner`, orientation portrait.

Source pin: `love2d/love-android` commit `1c89bb0b2e35ac497e6b8f3f159c73df32cd5cb4`, gồm submodules LÖVE và Megasource. Upstream license/attribution phải đi cùng khi phân phối.

## Template mẫu

- `template/conf.lua`: cấu hình màn hình dọc, `390x844` mô phỏng điện thoại.
- `template/main.lua`: demo Pluse Studio, Tokyo Night, touch tạo ripple.
- `template/src/pluse_math.lua`: logic Lua thuần dùng bởi unit tests.
