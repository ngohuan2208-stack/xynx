# Đặc tả định dạng Patch `.3105` trong Xynx

Xynx hỗ trợ cấu trúc workspace tương thích `.3105`:

```text
XynxWorkspace/Patches/<TênPatch>/
├── settings.json
├── Application/
│   └── <bundle.identifier>/
│       └── Library/Preferences/example.plist
└── AppGroup/
    └── group.<shared.identifier>/
        └── Library/Preferences/shared.json
```

## Schema `settings.json`

```json
{
  "schemaVersion": 1,
  "name": "Xynx Starter Theme",
  "author": "Xynx Studio",
  "description": "Mô tả ngắn cho gói patch",
  "fields": [
    {
      "id": "custom_badge",
      "label": "Nhãn hiển thị",
      "type": "string",
      "default": "XYNX"
    },
    {
      "id": "compact_mode",
      "label": "Bố cục gọn",
      "type": "bool",
      "default": true
    },
    {
      "id": "theme_style",
      "label": "Phong cách màu",
      "type": "select",
      "default": "obsidian",
      "options": ["obsidian", "cyan_glass", "indigo_night"]
    }
  ]
}
```

## Thay thế biến

Trong bất kỳ tệp văn bản (`plist` XML, `json`, v.v.) nằm trong `Application/` hoặc `AppGroup/`, bạn có thể đặt placeholder `${field_id}`. Khi bấm **Áp dụng & Backup tự động**, `PatchEngine` sẽ thay thế placeholder bằng giá trị người dùng đã chọn và sao lưu bản gốc trước khi ghi.
