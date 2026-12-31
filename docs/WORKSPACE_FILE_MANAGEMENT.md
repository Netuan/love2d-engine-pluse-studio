# Workspace và quản lý file

Cập nhật: 31/12/2026

## Dữ liệu project

- Mỗi project lưu một workspace riêng trong WebView localStorage (`pluse_studio_project_v1:<id>`), có index `pluse_studio_projects_v1`; chuyển project snapshot trước rồi thay toàn bộ `EditorState`. Key cũ `pluse_studio_workspace_v2` được migrate sang project `pluse-starter`.
- Editor là nguồn dữ liệu nội bộ hiện tại: `buffers` ánh xạ đường dẫn tương đối sang nội dung text; `folders` giữ các thư mục rỗng. Dữ liệu được lưu offline trong WebView `localStorage`.
- Tab Files của Flutter đọc cùng workspace qua bridge `PluseEditor`; Run lấy snapshot mới nhất từ CodeMirror trước khi tạo `.love`.
- Đường dẫn phải là tương đối, không chứa `.`/`..`, dấu `:` hoặc ký tự điều khiển. `main.lua` được bảo vệ mặc định; có thể xóa/đổi tên khi xác nhận rõ trong Flutter (force), nhưng `exportProjectSnapshot()` sẽ báo lỗi nếu thiếu entry khi bấm Run. Nút **Khôi phục template mặc định** trong menu Files luôn khôi phục được starter.
- Thư mục cha được suy ra từ đường dẫn file. Tạo thư mục rỗng được lưu riêng và đưa vào ZIP/`.love`.

## Các thao tác

- Tạo file và thư mục (trong thư mục đang mở nếu đang duyệt).
- Bấm vào thư mục để mở, dùng breadcrumb / "Lùi lên" để đi ngược; danh sách hiện con trực tiếp của thư mục hiện tại.
- Xóa file hoặc cả cây thư mục.
- Đổi tên/sửa đường dẫn hoặc chọn **Di chuyển tới thư mục** cho file/cây thư mục; chặn tự lồng và trùng đích.
- Nhân bản file hoặc cả cây thư mục.
- Nhập một hay nhiều file text vào workspace. Nếu đường dẫn đã tồn tại, thao tác bị từ chối để tránh ghi đè âm thầm.
- Nhập project ZIP, `.love` hoặc JSON snapshot; người dùng xác nhận trước khi thay workspace.
- Xuất file đang mở, project ZIP, project `.love` hoặc JSON snapshot qua Android Storage Access Framework.

## Run và file hỗ trợ

Runner nhận archive project gồm các file text trong workspace. LÖVE khởi chạy `main.lua`; module khác phải được gọi từ entry point, ví dụ `require("src.pluse_math")`. Việc có mặt trong archive không tự gọi callback của một file Lua.

Import/export binary asset như PNG, audio, font chưa được hỗ trợ trong workspace text này. Import ZIP/`.love` có binary sẽ báo rõ tên file không đọc được thay vì biến bytes thành text hỏng. Bổ sung kiểu dữ liệu bytes cho workspace và Run là bước riêng cần làm trước khi dùng các asset đó.

## Hiệu năng editor

- Mỗi lần gõ chỉ cập nhật trạng thái dirty và giao diện cần thiết; không stringify toàn bộ document ở từng keystroke.
- Snapshot document và localStorage được cập nhật theo debounce, khi lưu, chuyển file, ẩn app hoặc export.
- Lua autocomplete đọc vùng quanh caret; identifier scan chỉ chạy sau khoảng dừng gõ.
- Android vẫn cần đo thực tế trên thiết bị chậm. CI và jsdom không thay thế benchmark hoặc kiểm tra cảm giác gõ trên máy thật.
