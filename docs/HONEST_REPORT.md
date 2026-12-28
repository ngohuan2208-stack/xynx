# Báo cáo trung thực — Xynx v0.3.0

Tài liệu này ghi rõ từng phần của **Xynx v0.3.0**: chức năng nào **chạy thật hoàn toàn**, chức năng nào **đã gỡ bỏ dữ liệu giả/demo**, và giới hạn nào **không thể thực hiện trong iOS App Sandbox tiêu chuẩn**.

## 1. Các chức năng hoạt động thật (không giả lập, không demo)

| Hạng mục | Tệp mã nguồn | Hoạt động thực tế |
| :--- | :--- | :--- |
| **Giải nén ZIP thật (`zlib`)** | `Xynx/Core/Storage/ZipArchive.swift` | Đọc Central Directory, hỗ trợ `STORED (0)` & `DEFLATE (8)`, phát hiện tệp nén có mã hóa mật khẩu, chống path traversal (Zip-Slip). |
| **Công cụ Plist / JSON / SHA-256** | `Xynx/Core/Storage/PlistJSONTools.swift` | Phát hiện XML vs Binary plist, chuyển đổi XML ↔ Binary plist, kiểm tra cú pháp, pretty-print JSON, deep-merge cho `.3105`, băm SHA-256 bằng `CryptoKit`. |
| **Trình quản lý Patch `.3105`** | `Xynx/Core/PatchEngine/PatchEngine.swift` | Nhập và giải nén tệp `.3105` thật qua `fileImporter` / `onOpenURL`, đọc `settings.json`, thay thế biến `${field_id}`, trộn sâu plist/JSON, tự backup trước khi ghi, xóa gói. |
| **Trình kiểm tra `.tendies`** | `Xynx/Core/Wallpapers/TendiesModels.swift` | Đã gỡ toàn bộ gói mẫu giả. Giải nén `.tendies` thật, đếm tệp & descriptor, tìm và hiển thị ảnh preview thật trong gói, tính SHA-256, chia sẻ & xóa. |
| **MobileGestalt Plist Editor** | `Xynx/Core/Tweaks/MobileGestaltModels.swift` | Đã gỡ tệp plist giả. Chỉ làm việc trên tệp `com.apple.MobileGestalt.plist` thật do người dùng nhập; đọc động toàn bộ khóa trong `CacheExtra`, diff thật, lưu XML/Binary, xuất/chia sẻ, tự backup. |
| **Trình quản lý Tệp** | `Xynx/Features/Files/FilesView.swift` | Tạo thư mục, tạo tệp (`.json`, `.plist`, `.txt`), đổi tên, xóa, chia sẻ (`ShareLink`), xem thông tin SHA-256, sửa & kiểm tra cú pháp trước khi lưu. |
| **Backup & Khôi phục** | `Xynx/Core/Storage/WorkspaceStore.swift` | Không còn `seedSampleDataIfNeeded()`. Mọi bản sao lưu lưu kèm đường dẫn gốc tương đối và SHA-256, khôi phục về đúng vị trí cũ. |
| **Thông số thiết bị & Dọn tạm** | `Xynx/Core/Compat/SystemCompatibility.swift` | Đọc thật phiên bản iOS, build `kern.osversion`, model, RAM, dung lượng trống/tổng, dung lượng workspace và xóa thật tệp trong `tmp/`. |

## 2. Các giới hạn thực tế (không thể làm trong App Sandbox tiêu chuẩn)

- **Không tích hợp mã khai thác `hotd0g` hay cơ chế vượt sandbox**: Ứng dụng chỉ thực hiện **so sánh phiên bản chỉ đọc** để hiển thị thông tin tham khảo (khoảng phiên bản công khai iOS 15.0–27.3). Nó không gọi XPC hệ thống, không tạo/chạy exploit, và không tự mở quyền truy cập ngoài sandbox.
- **Không ghi trực tiếp vào `MobileGestalt` hệ thống**: Chỉ đọc/sửa/xuất tệp `.plist` do người dùng nhập vào `XynxWorkspace/Tweaks/`.
- **Không ghi trực tiếp `.tendies` vào `PosterBoard`**: Ứng dụng giải nén, xác minh, xem trước và đánh dấu gói đã chọn trong `XynxWorkspace/Wallpapers/`.
- **Không thể ép respring `SpringBoard`**: Nút **Tải lại dữ liệu Xynx** chỉ làm mới trạng thái và cache nội bộ của ứng dụng, không giả vờ respring máy.
- **Không đổi trực tiếp icon của app hệ thống khác**: Trên iOS tiêu chuẩn, app chỉ có thể đổi icon của chính nó qua API chính thức (`setAlternateIconName`).
- **Tệp `.3105` có mật khẩu**: Trình giải nén `ZipArchive` phát hiện chính xác cờ mã hóa và báo lỗi rõ ràng thay vì bỏ qua âm thầm.

## 3. Khác biệt chính so với v0.2.1

- Xóa toàn bộ dữ liệu demo tự tạo (`seedSampleDataIfNeeded`, `ObsidianFlow.tendies`/`AuroraGlass.tendies` giả, `MobileGestalt` giả, `com.example.demoapp` giả).
- Thêm engine ZIP thật không phụ thuộc thư viện ngoài (`zlib` có sẵn trong iOS SDK).
- Thêm `PlistJSONTools` (SHA-256, kiểm tra cú pháp, chuyển đổi XML↔Binary, deep-merge thật).
- Nâng cấp `FilesView`, `PatchesView`, `WallpapersView`, `TweaksView`, `HomeView`, `SettingsView` để phản ánh trung thực 100% trạng thái thật trên đĩa.
