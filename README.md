# Xynx

**Xynx** là ứng dụng iOS viết bằng **SwiftUI**, được thiết kế với bộ nhận diện/asset riêng để quản lý dữ liệu ứng dụng, patch theo cấu trúc **`.3105`**, chỉnh sửa bản sao `plist` / `JSON` / `MobileGestalt`, xem trước icon pack và tự động đóng gói **unsigned `.ipa`** bằng **GitHub Actions**.

## Tính năng chính

- **Trang chủ (`Home`)**: Banner thương hiệu riêng, thẻ thông tin phiên bản/build iOS, chế độ provider hiện tại và lối tắt nhanh.
- **Tinh chỉnh (`Tweaks`)**:
  - **MobileGestalt Lab**: Các công tắc mẫu (Dynamic Island, Always-On Display, ProMotion UI Flag, Camera Control UI, Stage Manager Flag), xem trước **Diff**, xem **XML gốc** và **tự động backup** trước khi ghi.
  - **Icon App**: Bộ mẫu icon pack tùy chỉnh của riêng Xynx.
  - **Dọn dẹp**: Quét và dọn bộ nhớ tạm trong sandbox app.
- **Patch `.3105` (`Patches`)**: Tạo workspace patch mới, đọc `settings.json` (`string`, `bool`, `select`, `number`), thay thế biến `${field_id}`, ánh xạ theo `Application/<bundleID>` và `AppGroup/<groupID>`, tự backup trước khi áp dụng.
- **Trình duyệt Tệp (`Files`)**: Duyệt `Workspace`, `Application`, `App Group`, tìm kiếm nhanh và chỉnh sửa trực tiếp tệp `plist` / `JSON` / text kèm sao lưu tự động.
- **Cài đặt (`Settings`)**: Kiểm tra tương thích build iOS, trạng thái `SandboxAccessProvider`, quản lý/khôi phục/xóa các bản sao lưu.

## Build Unsigned IPA qua GitHub Actions

Repo sử dụng **XcodeGen** ([`project.yml`](project.yml)) để sinh `Xynx.xcodeproj` tự động trên runner `macos-latest` và build bằng workflow [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml):

- **Không ký sẵn**: `CODE_SIGNING_ALLOWED=NO`, `CODE_SIGNING_REQUIRED=NO`.
- **Đầu ra**: Artifact `Xynx-unsigned-ipa` chứa **`Xynx-unsigned.ipa`**.
- **Release tự động**: Đẩy tag dạng `v*` (ví dụ `v0.1.0`) để tự đính kèm IPA vào GitHub Release.

## Cấu trúc thư mục

```text
xynx/
├── .github/workflows/build-ipa.yml   # CI build unsigned IPA trên macOS
├── project.yml                       # Cấu hình XcodeGen
├── Xynx/
│   ├── App/                          # XynxApp, ContentView, AppState, Info.plist
│   ├── Assets.xcassets/              # AppIcon, HeroBanner, màu thương hiệu
│   ├── Core/
│   │   ├── Compat/                   # SystemCompatibilityInfo & SandboxAccessProvider
│   │   ├── Storage/                  # WorkspaceStore, backup/restore, cache cleaner
│   │   ├── PatchEngine/              # Models & engine tương thích .3105
│   │   └── Tweaks/                   # MobileGestaltEditor & AppIconPreset
│   └── Features/                     # Home, Tweaks, Patches, Files, Settings
└── docs/
    ├── BUILD.md                      # Hướng dẫn build & cấu trúc CI
    └── PATCH_FORMAT.md               # Đặc tả workspace .3105
```

## Kiến trúc an toàn & lưu ý

- Mã nguồn công khai sử dụng **`WorkspaceOnlyAccessProvider`** mặc định (chạy an toàn trong `Documents/XynxWorkspace`). Repo **không** chứa chứng chỉ ký, provisioning profile hay mã khai thác sandbox escape.
- Mọi thao tác lưu `plist` / `MobileGestalt` / `patch` đều tạo bản sao lưu trong `XynxWorkspace/Backups/`.
- Tài liệu định dạng `.3105` tham khảo cấu trúc workspace công khai của [YangJiiii/3105](https://github.com/YangJiiii/3105).

## Giấy phép

Phân phối theo nhu cầu nghiên cứu cá nhân. Vui lòng giữ nguyên ghi chú bản quyền nếu tham khảo định dạng từ các dự án mã nguồn mở bên thứ ba.