# Kiến trúc Pluse Runner (Android)

> Quyết định: 30/12/2026. Tài liệu này là điểm vào bắt buộc cho AI tiếp tục phần Run. Phương án đang làm là **hai APK**, không nhúng LÖVE vào APK Studio.

## Quyết định

- `Pluse Studio`: Flutter + CodeMirror; giữ editor, project UI, AI và GitHub.
- `Pluse Runner`: companion app Android riêng, build từ `love2d/love-android`; package id `studio.pluse.runner`, app label `Pluse Runner`, LÖVE 12.0.
- Người dùng cài cả hai APK một lần. Studio gửi project mỗi lần bấm Run; Android chuyển sang Runner để chạy game. Back đóng game và quay về app trước đó.
- Chưa làm nhúng `liblove.so` vào APK Studio. Đây là đường có thể cân nhắc lại sau khi MVP hai APK chứng minh được nhu cầu.

## Luồng Run

```mermaid
sequenceDiagram
    participant U as User
    participant S as Pluse Studio
    participant P as FileProvider
    participant R as Pluse Runner
    participant L as LÖVE GameActivity
    U->>S: Bấm Run
    S->>S: Export buffers CodeMirror
    S->>S: Tạo project.love trong cache
    S->>P: Tạo content URI chỉ đọc
    S->>R: ACTION_SEND + EXTRA_STREAM + read grant
    R->>R: Sao chép content URI vào cache riêng của Runner
    R->>L: Mở file path nội bộ bằng IntentReceiverActivity
    L->>L: Chạy main.lua
    U->>L: Back
    L-->>S: Android quay lại app trước đó
```

### Hợp đồng Android

Studio gọi MethodChannel `studio.pluse.love/runner`:

- `getRuntimeStatus` → `{ ok, installed, packageId }`; Android kiểm tra `studio.pluse.runner`.
- `runProject` với `{ files: Map<String,String>, entry: "main.lua" }` → tạo ZIP `.love`, gửi `Intent.ACTION_SEND` với MIME `application/x-love-game`, package đích `studio.pluse.runner`, `EXTRA_STREAM` và `FLAG_GRANT_READ_URI_PERMISSION`.
- Nếu Runner chưa cài, Studio báo cài companion APK. Không mở chooser chung và không ghi project ra shared storage.
- FileProvider chỉ chia sẻ `cache/love_runs/`; project tối đa 24 MiB text; reject absolute path, `..`, backslash và control character. Archive giữ file Lua/JSON/Markdown đang có trong workspace.

Runner upstream có `IntentReceiverActivity` nhận `ACTION_SEND`, nhưng chuyển nguyên `content://` URI thành đối số đường dẫn cho LÖVE. `boot.lua` không mở được URI này. `tools/prepare_runner_intent.py` vá receiver của đúng commit upstream đã pin: chép stream (tối đa 24 MiB) vào cache riêng của Runner, dọn archive cũ hơn 24 giờ, rồi chuyển `file://` URI nội bộ cho `GameActivity`. Không sửa source upstream trong repo; CI áp patch sau khi checkout và dừng nếu source không còn khớp.

Ngoài ra, script vá `GameActivity.processOpenGame` để thêm `--excluderenderers vulkan` **sau** đường dẫn game: LÖVE 12 thử backend Vulkan trước OpenGL trên Android 10+ (`src/modules/graphics/Graphics.cpp: rendererOrder = {VULKAN, OPENGL}`), và blend cộng/MSAA/high-DPI trên Vulkan có thể làm sai màu (đã ghi nhận ngôi sao xanh dương/trắng hiển thị thành xanh lá đặc trên thiết bị). `boot.lua` + `arg.lua` đọc `--excluderenderers` từ `GameActivity.getArguments()` trước khi khởi tạo graphics, nên Runner luôn chạy OpenGL ES ổn định mà không cần sửa code game của người dùng. Đổi `conf.lua` mẫu sang `t.highdpi = true` (LÖVE 12 dời khoá này khỏi `t.window`). Bằng chứng nguồn: `love2d/love@ef388d4371f5932491fbdcdd65ac7240e11c31a8` (`Graphics.cpp`, `boot.lua`, `arg.lua`), `love2d/love-android@1c89bb0b2e35ac497e6b8f3f159c73df32cd5cb4` (`GameActivity.java`).

## Build và phát hành

`.github/workflows/flutter-android.yml` build hai artifact:

1. Clone LÖVE Android tại commit pin `1c89bb0b2e35ac497e6b8f3f159c73df32cd5cb4`, init submodules, đặt package/app label/orientation của Pluse Runner, build `assembleNormalNoRecordRelease`.
2. Build APK Pluse Studio với MethodChannel + FileProvider sender. Studio không chứa LÖVE native libraries.
3. Upload `pluse-runner-android-release` và `pluse-studio-android-release` riêng.

Cài Runner trước hoặc sau Studio đều được; bấm Run chỉ hoạt động sau khi cả hai cài xong. Workflow xanh mới chứng minh build; chỉ test trên máy thật mới chứng minh chuyển app, nhận URI, chạy game và quay lại.

## Giới hạn đã biết

- Runner là process/app khác. Studio chưa nhận stdout/stderr hoặc lỗi Lua trực tiếp, và chưa có lệnh Stop từ Studio. Dùng logcat khi debug. Không được hiển thị trạng thái `Running` như bằng chứng game đã boot thành công; MethodChannel chỉ xác nhận đã gửi Intent.
- Game trong Runner mở full-screen. Preview trong khung Studio và console live không thuộc MVP hai APK; UI không được gợi ý rằng hai mode Run hiện hoạt động khác nhau.
- Binary asset chưa nằm trong workspace app hiện tại; khi có asset manager, cần mở rộng archive export để gửi binary an toàn, không encode ảnh thành text.
- Hướng hiện tại Android-only. Chưa chốt companion runner cho iOS; đừng đưa iOS checkbox sang DONE bằng suy luận từ Android.
- APK Runner có source/binary upstream LÖVE, SDL và native dependencies. Giữ license/attribution của upstream khi phát hành.

## Tiêu chí nghiệm thu B5

1. CI build thành công cả hai APK; artifact tên và package id đúng.
2. Cài hai APK trên Android ARM64; Pluse Studio nhận ra Runner đã cài.
3. Run archive chứa `main.lua`, `conf.lua` và module `src/pluse_math.lua`; Runner mở đúng game ở portrait.
4. Back quay về Studio; cài thiếu Runner thì hiện hướng dẫn rõ; path traversal và project quá cỡ bị từ chối.
5. Ghi workflow URL/run id, package ids, phiên bản, logcat và ảnh/video thiết bị vào `docs/phase0-results.md`.

Chưa đạt đủ 5 điều kiện thì B5 vẫn PARTIAL/BLOCKED theo bằng chứng và không tick trong `PLAN.md`.
