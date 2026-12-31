# Kế hoạch CI/CD — Autocut

> Trạng thái: **`ci.yml` đang chạy** (`.github/workflows/ci.yml`), gồm cả build app macOS. Các workflow còn lại (FFmpeg riêng, build app các nền tảng khác, phát hành) vẫn là phác thảo.
> Cập nhật: 2026-12-31 · Phụ trách: DevOps · Phần còn thiếu cho macOS/iOS: [`macos-ios-gap.md`](macos-ios-gap.md)

## 1. Mục tiêu

1. Mỗi PR: kiểm tra Dart (format, analyze, test) và C++ (build + test) — nhanh, rẻ.
2. Build FFmpeg cho mọi nền tảng **một lần**, cache lại; chỉ build lại khi đổi phiên bản hoặc cấu hình.
3. Build app cho 4 nền tảng, lưu artifact; khi gắn tag thì ký và phân phối nội bộ.
4. Không có khoá/mật khẩu/chứng chỉ trong repo hay log — tất cả qua GitHub Secrets.

## 2. Runner và chi phí

Repo **công khai** (chốt 2026-12-24) nên runner chuẩn của GitHub miễn phí, kể cả macOS; chạy macOS ở mỗi lần push được.

| Runner | Dùng cho |
|---|---|
| `windows-2025` (có Visual Studio 2026) | Engine Windows, app Windows, FFmpeg Windows |
| `macos-15-intel` | Engine cho cả hai chip (chip Apple build chéo), app macOS |
| `macos-15` (chip Apple; GitHub đang thiếu máy, có khi không cấp được) | Test engine và dùng thử app trên chip Apple; hỏng cũng không chặn CI |
| `ubuntu-24.04` | Android (làm sau) |

Ghim tên phiên bản runner, không dùng `*-latest`, để GitHub đổi máy ảo không làm CI hỏng bất ngờ.

Hệ quả của repo công khai:
- **Log và artifact của CI ai có tài khoản GitHub cũng xem/tải được.** `ci.yml` chỉ lưu log test khi lỗi, không lưu app.
- **GitHub Release của repo này là công khai.** Không đính kèm app, bản FFmpeg GPL hay mô hình AI ở đó, vì app chỉ dùng nội bộ. Cần kênh khác (mục 3.4).
- **Không gắn self-hosted runner** (MacBook của team) vào repo: người ngoài có thể gửi pull request chạy mã trên máy đó.

## 3. Các workflow dự kiến

### 3.1 `ci.yml` — mỗi lần push (đã viết)

| Job | Runner | Làm gì | Giới hạn |
|---|---|---|---|
| `engine-windows` | windows-2025 | Preset `windows-msvc-debug`, toàn bộ `ctest` | Không FFmpeg: không có test đọc media, xem trước, xuất |
| `engine-macos` | macos-15-intel | FFmpeg (có cache) và engine cho từng chip bằng `scripts/build-macos-engine.sh`; chip Intel chạy toàn bộ `ctest` | Máy ảo không có bộ mã hoá phần cứng, không loa, không micro |
| `engine-macos-apple-chip` | macos-15 | Như trên, chạy test trên chip Apple; build app cho chip Apple, mở app, nhập clip, phát, chụp hình, xuất (`scripts/smoke-macos.sh`) | Không chặn CI. `TextRender.GoldenHashes` lệch, chỉ để tham khảo |
| `app-windows` | windows-2025 | `pub get --enforce-lockfile`, `dart format`, `flutter analyze`, `flutter test` | Engine giả; test cần engine thật tự bỏ qua |
| `app-macos` | macos-15-intel | Đóng app cho cả hai chip (`scripts/build-macos-app.sh`), `flutter analyze`, rồi mở app, nhập clip, nhận dạng giọng nói | GPU ảo của máy Intel bị treo (kể cả với Flutter), nên không thử xem trước và xuất ở đây. Chưa chạy `flutter test`. App **không** được lưu lại vì repo công khai |

- Trang Summary của mỗi job test ghi số test đạt/lỗi/bỏ qua, tên test bị bỏ qua và phần **không** được kiểm. Trên Windows, CI xanh **không** có nghĩa là xem trước, xuất hay nhận dạng giọng nói chạy đúng; các phần đó vẫn phải chạy test trên máy dev có FFmpeg và mô hình.
- Chạy khi push nhánh bất kỳ, khi có pull request từ fork, hoặc bấm tay. Bỏ qua khi chỉ đổi `docs/`, `CLAUDE.md`, `.claude/`. Push mới huỷ lượt cũ cùng nhánh.
- Quyền `contents: read`, không dùng secret, action ghim theo commit, mỗi job có timeout.
- Phiên bản Flutter nằm ở `FLUTTER_VERSION` trong `ci.yml` và `environment: flutter` trong `app/pubspec.yaml`: nâng cấp thì sửa cả hai, lệch nhau là `pub get` lỗi.
- Cache mã nguồn thư viện engine (googletest, harfbuzz, zlib-ng...) và Flutter SDK + gói pub.

Chạy lại các bước này trên máy Windows:

```bat
:: engine, trong "x64 Native Tools Command Prompt"
cd engine
cmake --preset windows-msvc-debug
cmake --build --preset windows-msvc-debug
ctest --preset windows-msvc-debug
```
```powershell
cd app
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test packages
flutter analyze --no-pub
flutter test --no-pub
```

Khác với CI: nếu máy đã có `engine/build/windows-msvc-*`, `flutter test` sẽ chạy luôn các test engine thật.

Mở rộng sau, theo thứ tự có ích nhất:
1. Tải FFmpeg dựng sẵn (mục 3.2) để chạy đủ test đọc media và xuất trên Windows.
2. `flutter test` trên macOS; build preset `ios-release` (sau mục B2 của `macos-ios-gap.md`).
3. ASan/UBSan trên macOS.
4. `AC_WARNINGS_AS_ERRORS=ON`: bản không FFmpeg đã build sạch cảnh báo với MSVC 14.51 trên máy dev; bật cho job Windows sau khi lượt CI đầu xanh. Chưa bật cho macOS vì `-Wpedantic` sẽ báo `__int128` trong `flicks.cpp`, cùng các cảnh báo ở mục B9 của `macos-ios-gap.md`.
5. Chạy thêm các test engine thật không cần FFmpeg của app (`AUTOCUT_ENGINE_LIB` trỏ tới DLL do job engine tạo ra).

### 3.2 `ffmpeg.yml` — build FFmpeg (bấm tay hoặc khi đổi `scripts/ffmpeg/**`)
- Matrix: `windows-x64`, `windows-arm64`, `macos-universal`, `ios-arm64`, `ios-sim-arm64` (+ `x86_64` nếu cần simulator Intel), `android-arm64-v8a`, `android-armeabi-v7a`, `android-x86_64`.
- Cấu hình LGPL: `--disable-gpl --disable-nonfree --disable-programs --disable-doc --disable-everything` rồi chỉ bật decoder/encoder/demuxer/muxer/filter/hwaccel cần thiết (danh sách chốt với `dev-be` trong ADR). Encoder H.264/HEVC dùng phần cứng hệ điều hành (MediaFoundation / VideoToolbox / MediaCodec).
- Android: NDK r27 + cờ `-Wl,-z,max-page-size=16384` (tương thích trang nhớ 16 KB).
- Đầu ra: `ffmpeg-<version>-<platform>.tar.zst` gồm `include/`, `lib/` và file `BUILDINFO` (phiên bản, cờ configure, hash script).
- Lưu trữ: **khoá cache = hash(phiên bản FFmpeg + script build + cờ configure + phiên bản NDK/Xcode)**.
  - Ngắn hạn: `actions/cache` + `actions/upload-artifact`.
  - Lâu dài (đề xuất): repo hiện công khai nên **không** đính kèm bản GPL vào Release. Chọn một trong hai: chỉ phát bản LGPL công khai kèm mã nguồn và giấy phép, hoặc lưu ở repo/kho riêng tư. Cần chủ dự án chọn. Không commit nhị phân vào git.
- Phương án thay thế cần ADR: dùng **vcpkg** (port `ffmpeg` có chọn feature LGPL + binary caching qua GitHub Actions). Ít script tự viết hơn nhưng khó cắt gọn tới từng codec.

### 3.3 `build-apps.yml` — build app (push vào nhánh chính, bấm tay, tag)
| Nền tảng | Runner | Lệnh | Artifact |
|---|---|---|---|
| Windows x64 | windows | `flutter build windows --release` (CMake của app gọi build engine + chép DLL FFmpeg) | ZIP thư mục `Release/`; khi có chứng chỉ: MSIX hoặc EXE (Inno Setup) đã ký |
| Android | ubuntu | `flutter build apk --release --split-per-abi` + `flutter build appbundle` (Gradle `externalNativeBuild` build engine cho 3 ABI) | APK theo ABI, AAB |
| macOS universal | macos | `flutter build macos --release` → ký Developer ID → `create-dmg` → `xcrun notarytool submit --wait` → `xcrun stapler staple` | DMG |
| iOS | macos | `flutter build ipa --release --export-options-plist=...` (engine dạng XCFramework) | IPA |

Artifact của repo công khai thì người ngoài tải được, nên workflow này chỉ kiểm việc build; muốn lưu app cho team thì phải đẩy sang kho riêng tư.

### 3.4 `release.yml` — khi đẩy tag `v*.*.*` (cần chủ dự án duyệt trước khi bật)
1. Gọi `build-apps.yml` với chế độ ký.
2. Phân phối nội bộ, **không** dùng GitHub Release của repo này vì nó công khai. Kho riêng tư (repo riêng tư khác, ổ chung của team...) do chủ dự án chọn. iOS trước mắt cài bằng Xcode (Apple ID miễn phí), chưa có TestFlight:
   - **iOS**: upload TestFlight (`xcrun altool`/`fastlane pilot` dùng App Store Connect API key) → nhóm *Internal testers*.
   - **Android**: APK qua kho riêng tư, hoặc Firebase App Distribution / Google Play Internal testing (tuỳ chủ dự án chọn).
   - **Windows**: file cài (EXE/MSIX) qua kho riêng tư.
   - **macOS**: DMG (notarize khi có tài khoản trả phí) qua kho riêng tư.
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

- Ghim action theo commit SHA, `permissions:` tối thiểu (`contents: read` mặc định), `persist-credentials: false` khi checkout.
- `subosito/flutter-action` là action của bên thứ ba và tự gọi `actions/cache@v5` theo tag bên trong. Job dùng nó không có secret và chỉ có quyền đọc.
- Workflow chạy với PR từ fork: không truy cập secret (mặc định của GitHub — giữ nguyên).
- Bật Dependabot cho `github-actions` và `pub` (cần chủ dự án đồng ý vì là cài đặt repo).

## 7. Thứ tự triển khai

1. **Xong phần viết:** `ci.yml`. Cần push để chạy lần đầu, sửa lỗi lộ ra (nhất là job macOS).
2. Sửa CMake/engine theo `macos-ios-gap.md` bước 1–2, thêm build iOS vào CI.
3. `ffmpeg.yml`: `windows-x64`, rồi `macos-arm64`, `macos-x86_64` (ghép universal bằng `lipo`), `ios-arm64`, `ios-sim-arm64` (cần chọn nơi lưu, mục 3.2).
4. `build-apps.yml`: Windows, macOS, iOS `--no-codesign`.
5. Ký + `release.yml` + phân phối nội bộ, khi có tài khoản Apple Developer và kho riêng tư.
6. Android (sau khi MVP trên 3 nền tảng chính xong).
