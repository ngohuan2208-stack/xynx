# Báo cáo trung thực — Xynx v0.4.0

Tài liệu này liệt kê chính xác từng hạng mục trong **Xynx v0.4.0**: phần nào **chạy thật**, phần nào **chỉ kiểm tra/tham khảo chỉ đọc**, và phần nào **bị giới hạn bởi iOS App Sandbox** kèm nguyên nhân cụ thể.

## 1. Gia cố lõi & sửa edge case (đã hoàn thành)

- **`ZipArchive.swift`**:
  - Vá edge case Zip-Slip (`hasPrefix(canonicalDest.path + "/")` + từ chối đường dẫn bắt đầu `/`, chứa `\` hoặc `..`).
  - Thêm kiểm tra **CRC-32 thật** bằng `zlib.crc32` để phát hiện tệp nén hỏng (`ZipError.crcMismatch`).
  - Chặn tệp đơn vượt 256 MB, kiểm tra tràn số `UInt64` cho `localHeaderOffset` / `extraLen` / `commentLen`, bỏ qua rác `__MACOSX/` và `.DS_Store`.
- **`WorkspaceStore.swift`**:
  - Thêm `NSLock` bảo vệ đọc/ghi chỉ mục `Backups/index.json`.
  - Chặn tạo/đổi tên trùng lặp, trống hoặc chứa `/`, `\`, `:`, `..`.
  - Thêm `duplicateItem(at:)` (nhân bản thật kèm hậu tố tự động) và `storageBreakdown()` (đo thật dung lượng từng thư mục).
- **`TendiesModels.swift`**:
  - Xóa sạch tệp `.tendies` vừa chép nếu `inspectAndExtract` hoặc kiểm tra CRC-32 thất bại (không để rác trong `Wallpapers/`).
- **`MobileGestaltModels.swift`**:
  - Mở rộng từ chỉ sửa `Bool` sang sửa **Bool / String / Number**, **thêm khóa mới**, **xóa khóa** trong `CacheExtra` (mọi thao tác đều tạo backup SHA-256 trước khi ghi).

## 2. Các phần hoạt động thật 100%

| Hạng mục | Tệp chính | Trạng thái |
| :--- | :--- | :--- |
| **Giải nén ZIP / `.3105` / `.tendies` + CRC-32** | `Xynx/Core/Storage/ZipArchive.swift` | Hoạt động thật bằng `zlib` tích hợp. |
| **Trộn sâu Plist/JSON & chuyển XML↔Binary** | `Xynx/Core/Storage/PlistJSONTools.swift` | Hoạt động thật bằng `PropertyListSerialization` & `JSONSerialization`. |
| **Quản lý Patch `.3105`** | `Xynx/Core/PatchEngine/PatchEngine.swift` | Nhập/giải nén, thay biến `${field_id}`, trộn sâu, backup & xóa gói thật. |
| **Quản lý & kiểm tra `.tendies`** | `Xynx/Core/Wallpapers/TendiesModels.swift` | Giải nén, đếm descriptor, xem ảnh preview thật bên trong gói, SHA-256, chia sẻ & xóa. |
| **MobileGestalt Plist Editor** | `Xynx/Core/Tweaks/MobileGestaltModels.swift` | Nạp plist thật, lọc kiểu dữ liệu, sửa Bool/String/Number, thêm/xóa khóa, Diff, lưu XML/Binary, xuất tệp. |
| **Trình quản lý Tệp** | `Xynx/Features/Files/FilesView.swift` | Tạo thư mục/tệp, đổi tên, **nhân bản**, **giải nén trực tiếp `.zip`/`.3105`/`.tendies`**, xóa, chia sẻ, SHA-256. |
| **Backup & Khôi phục** | `Xynx/Core/Storage/WorkspaceStore.swift` | Lưu kèm SHA-256 & đường dẫn gốc tương đối, khôi phục về đúng vị trí. |
| **Kiểm tra tương thích & Diagnostics JSON** | `Xynx/Core/Compat/CompatibilityMatrix.swift`, `CompatibilityView.swift` | Đọc thật iOS/build/model/RAM/ổ cứng, xuất báo cáo JSON qua `ShareLink`. |

## 3. Phần chỉ ở mức kiểm tra tương thích / bị giới hạn bởi iOS App Sandbox

| Tính năng | Trạng thái | Nguyên nhân cụ thể |
| :--- | :--- | :--- |
| **Kiểm tra phiên bản kiểu `hotd0g`** | Chỉ tham khảo (đọc phiên bản) | Chỉ so sánh `ProcessInfo.operatingSystemVersion` với khoảng công khai `iOS 15.0 – 27.3`. **Không** tích hợp mã khai thác, **không** gọi XPC hệ thống, **không** tự mở quyền ngoài sandbox. |
| **Respring `SpringBoard` (`RespringService`)** | Không hỗ trợ trong App Sandbox | Ứng dụng bên thứ ba chạy trong App Sandbox không có quyền kết thúc tiến trình `SpringBoard`. `triggerSafeRespring()` kiểm tra trước và trả về thông báo rõ ràng; nút **Tải lại Xynx** chỉ làm mới dữ liệu nội bộ app. |
| **Ghi trực tiếp `MobileGestalt` hệ thống** | Không hỗ trợ trong App Sandbox | iOS chặn ứng dụng ghi vào đường dẫn hệ thống; chỉ chỉnh sửa bản sao `.plist` do người dùng nhập vào workspace. |
| **Áp dụng `.tendies` vào `PosterBoard`** | Không hỗ trợ trong App Sandbox | App không có quyền ghi vào container của `PosterBoard`; chỉ giải nén, kiểm tra, xem trước và đánh dấu gói trong `XynxWorkspace/Wallpapers/`. |
| **Đổi icon app hệ thống khác** | Không hỗ trợ | iOS tiêu chuẩn chỉ cho phép app đổi icon của chính nó qua `UIApplication.shared.setAlternateIconName`. |
