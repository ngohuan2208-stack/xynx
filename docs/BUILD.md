# Hướng dẫn Build Unsigned IPA

## 1. Build tự động bằng GitHub Actions

1. Push mã nguồn lên nhánh `main` hoặc mở tab **Actions → Build Unsigned IPA → Run workflow**.
2. Chọn cấu hình `Release` (mặc định) hoặc `Debug`.
3. Khi workflow chạy xong trên runner `macos-latest`, tải Artifact **`Xynx-unsigned-ipa`** (chứa tệp `Xynx-unsigned.ipa`).
4. Nếu bạn gắn tag phiên bản (ví dụ `git tag v0.1.0 && git push origin v0.1.0`), tệp `Xynx-unsigned.ipa` sẽ được tự động đính kèm vào **GitHub Releases**.

## 2. Build cục bộ trên macOS

```bash
brew install xcodegen
xcodegen generate

xcodebuild \
  -project Xynx.xcodeproj \
  -scheme Xynx \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  clean build

mkdir -p build/ipa/Payload
cp -R build/DerivedData/Build/Products/Release-iphoneos/Xynx.app build/ipa/Payload/
(cd build/ipa && zip -qry ../Xynx-unsigned.ipa Payload)
```

Kết quả sẽ nằm tại `build/Xynx-unsigned.ipa`.
