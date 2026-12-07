# Kế hoạch CI/CD — Autocut (phác thảo)

> Trạng thái: **bản nháp**, chưa tạo file workflow nào trong `.github/workflows/`. Cần chủ dự án duyệt trước khi triển khai.
> Cập nhật: 2026-12-04 · Phụ trách: DevOps

## 1. Mục tiêu

1. Mỗi PR: kiểm tra Dart (format, analyze, test) và C++ (build + test) — nhanh, rẻ.
2. Build FFmpeg cho mọi nền tảng **một lần**, cache lại; chỉ build lại khi đổi phiên bản hoặc cấu hình.
3. Build app cho 4 nền tảng, lưu artifact; khi gắn tag thì ký và phân phối nội bộ.
4. Không có khoá/mật khẩu/chứng chỉ trong repo hay log — tất cả qua GitHub Secrets.

## 2. Runner và chi phí

| Runner | Dùng cho | Ghi chú |
|---|---|---|
| `ubuntu-latest` | Dart analyze/test, C++ build/test (Linux, kiểm tra nhanh), FFmpeg Android, build APK/AAB | Rẻ nhất |
| `windows-latest` | FFmpeg Windows (MSVC + MSYS2), engine Windows, `flutter build windows`, đóng gói EXE/MSIX | Hệ số phút x2 |
| `macos-latest` (Apple Silicon) | FFmpeg macOS/iOS, `flutter build macos` / `ipa`, ký + notarize, upload TestFlight | Hệ số phút x10 với repo private |

Repo private dùng gói GitHub Free chỉ có 2.000 phút/tháng (tính theo hệ số) → **macOS chỉ chạy khi gắn tag hoặc bấm tay**, không chạy mỗi PR. Phương án tiết kiệm: đăng ký **self-hosted runner** trên MacBook M1 của team (cần chủ dự án đồng ý vì runner chạy code từ repo trên máy đó).

## 3. Các workflow dự kiến

### 3.1 `ci.yml` — mỗi push/PR
| Job | Runner | Bước chính |
|---|---|---|
| `dart` | ubuntu | `subosito/flutter-action` (ghim phiên bản Flutter, bật cache) → `flutter pub get` → `dart format --output=none --set-exit-if-changed .` → `flutter analyze` → `flutter test --coverage` |
| `engine` | ubuntu + windows (matrix) | Tải FFmpeg dựng sẵn (cache/artifact, mục 3.2) → `cmake -G Ninja -DCMAKE_BUILD_TYPE=Release` → `cmake --build` → `ctest --output-on-failure` |
| `engine-sanitizers` | ubuntu | Build Debug với ASan/UBSan → `ctest` (bắt lỗi bộ nhớ trong engine) |

Chỉ chạy job liên quan khi đổi file tương ứng (`paths:` `app/**`, `engine/**`).

### 3.2 `ffmpeg.yml` — build FFmpeg (bấm tay hoặc khi đổi `scripts/ffmpeg/**`)
- Matrix: `windows-x64`, `windows-arm64`, `macos-universal`, `ios-arm64`, `ios-sim-arm64` (+ `x86_64` nếu cần simulator Intel), `android-arm64-v8a`, `android-armeabi-v7a`, `android-x86_64`.
- Cấu hình LGPL: `--disable-gpl --disable-nonfree --disable-programs --disable-doc --disable-everything` rồi chỉ bật decoder/encoder/demuxer/muxer/filter/hwaccel cần thiết (danh sách chốt với `dev-be` trong ADR). Encoder H.264/HEVC dùng phần cứng hệ điều hành (MediaFoundation / VideoToolbox / MediaCodec).
- Android: NDK r27 + cờ `-Wl,-z,max-page-size=16384` (tương thích trang nhớ 16 KB).
- Đầu ra: `ffmpeg-<version>-<platform>.tar.zst` gồm `include/`, `lib/` và file `BUILDINFO` (phiên bản, cờ configure, hash script).
- Lưu trữ: **khoá cache = hash(phiên bản FFmpeg + script build + cờ configure + phiên bản NDK/Xcode)**.
  - Ngắn hạn: `actions/cache` + `actions/upload-artifact`.
  - Lâu dài (đề xuất): đính kèm vào một GitHub Release riêng kiểu `ffmpeg-7.x-r1` (repo private) để máy dev tải bằng `gh release download` — không commit nhị phân vào git.
- Phương án thay thế cần ADR: dùng **vcpkg** (port `ffmpeg` có chọn feature LGPL + binary caching qua GitHub Actions). Ít script tự viết hơn nhưng khó cắt gọn tới từng codec.

### 3.3 `build-apps.yml` — build app (push vào nhánh chính, bấm tay, tag)
| Nền tảng | Runner | Lệnh | Artifact |
|---|---|---|---|
| Windows x64 | windows | `flutter build windows --release` (CMake của app gọi build engine + chép DLL FFmpeg) | ZIP thư mục `Release/`; khi có chứng chỉ: MSIX hoặc EXE (Inno Setup) đã ký |
| Android | ubuntu | `flutter build apk --release --split-per-abi` + `flutter build appbundle` (Gradle `externalNativeBuild` build engine cho 3 ABI) | APK theo ABI, AAB |
| macOS universal | macos | `flutter build macos --release` → ký Developer ID → `create-dmg` → `xcrun notarytool submit --wait` → `xcrun stapler staple` | DMG |
| iOS | macos | `flutter build ipa --release --export-options-plist=...` (engine dạng XCFramework) | IPA |

Bản build không ký (PR/nhánh) chỉ lưu artifact 7–14 ngày.

### 3.4 `release.yml` — khi đẩy tag `v*.*.*` (cần chủ dự án duyệt trước khi bật)
1. Gọi `build-apps.yml` với chế độ ký.
2. Phân phối nội bộ:
   - **iOS**: upload TestFlight (`xcrun altool`/`fastlane pilot` dùng App Store Connect API key) → nhóm *Internal testers*.
   - **Android**: APK đính kèm GitHub Release private, hoặc Firebase App Distribution / Google Play Internal testing (tuỳ chủ dự án chọn).
   - **Windows**: file cài (EXE/MSIX) đính kèm GitHub Release private.
   - **macOS**: DMG đã notarize đính kèm GitHub Release private.
3. Changelog tự sinh từ commit (Conventional Commits) + chỉnh tay.
4. Version: `pubspec.yaml` `version: X.Y.Z+build`; `build` = số lần chạy CI (`github.run_number`).

## 4. Cache

| Cache | Khoá | Ghi chú |
|---|---|---|
| Flutter SDK + pub | phiên bản Flutter + hash `pubspec.lock` | `subosito/flutter-action` `cache: true` |
| Gradle | hash `*.gradle*`, `gradle-wrapper.properties` | `gradle/actions/setup-gradle` |
| CocoaPods | hash `Podfile.lock` | |
| FFmpeg dựng sẵn | như mục 3.2 | Lớn nhất, quan trọng nhất |
| ccache/sccache cho engine | hash nhánh + compiler | Tuỳ chọn khi engine lớn |
| Model AI (nhận diện giọng nói, tách nhạc) | hash file danh sách model | Không commit model vào git (`models/` đã trong `.gitignore`); tải từ nơi lưu nội bộ |

Giới hạn cache GitHub: 10 GB/repo — FFmpeg cho 8 cấu hình ước tính 0.5–1.5 GB, đủ chỗ.

## 5. Secret cần tạo (chủ dự án tự tạo trong Settings → Secrets and variables → Actions)

Chỉ tạo khi bước tương ứng được duyệt. Đặt trong **Environment `release`** có yêu cầu người duyệt, để PR từ nhánh khác không đọc được.

| Secret | Dùng cho | Cách lấy |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | Ký APK/AAB | `keytool -genkeypair ...` rồi `base64` file `.jks` (giữ bản gốc an toàn ngoài repo) |
| `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Ký Android | Khi tạo keystore |
| `APPLE_TEAM_ID` | iOS/macOS | Apple Developer → Membership |
| `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8_BASE64` | Upload TestFlight, notarize | App Store Connect → Users and Access → Integrations → API key |
| `IOS_DIST_CERT_P12_BASE64`, `IOS_DIST_CERT_PASSWORD` | Ký IPA | Chứng chỉ *Apple Distribution* xuất `.p12` |
| `IOS_PROVISIONING_PROFILE_BASE64` | Ký IPA | Profile *App Store* cho Bundle ID (hoặc dùng fastlane match — khi đó cần thêm repo/khoá cho match) |
| `MACOS_DEVID_CERT_P12_BASE64`, `MACOS_DEVID_CERT_PASSWORD` | Ký app macOS | Chứng chỉ *Developer ID Application* |
| `WINDOWS_CERT_PFX_BASE64`, `WINDOWS_CERT_PASSWORD` | Ký EXE/MSIX (nếu dùng chứng chỉ file) | Mua chứng chỉ OV |
| hoặc `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET`, `TRUSTED_SIGNING_ACCOUNT`, `TRUSTED_SIGNING_PROFILE` | Ký Windows qua Azure Trusted Signing | Azure portal |
| `FIREBASE_APP_ID_ANDROID`, `FIREBASE_SERVICE_ACCOUNT_JSON` | (tuỳ chọn) Firebase App Distribution | Firebase console |

Mật khẩu keychain tạm trên runner macOS được sinh ngẫu nhiên trong job, không cần secret. Mọi bước giải mã secret phải ghi ra thư mục tạm và xoá ở cuối job; không `echo` secret.

## 6. Bảo mật workflow

- Ghim action theo commit SHA (hoặc ít nhất tag chính), `permissions:` tối thiểu (`contents: read` mặc định).
- Workflow chạy với PR từ fork: không truy cập secret (mặc định của GitHub — giữ nguyên).
- Bật Dependabot cho `github-actions` và `pub` (cần chủ dự án đồng ý vì là cài đặt repo).

## 7. Thứ tự triển khai đề xuất

1. `ci.yml` job `dart` + `engine` (Linux) — ngay khi có `app/` và `engine/`.
2. `ffmpeg.yml` cho `windows-x64` và `android-arm64-v8a` (đủ cho M1 trên máy Windows + S20 FE).
3. `build-apps.yml` Windows + Android (chưa ký).
4. Mở rộng FFmpeg + build cho macOS/iOS (sau khi có Apple Developer account).
5. Ký + `release.yml` + phân phối nội bộ.
