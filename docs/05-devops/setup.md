# Thiết lập môi trường dev — Autocut

> Phạm vi: máy dev để build **Windows + Android** (máy Windows) và **macOS + iOS + Android** (MacBook Apple Silicon).
> Cập nhật: 2026-12-04 · Phụ trách: DevOps
> Kiểm tra nhanh máy hiện tại: `scripts/check-env.ps1` (Windows) hoặc `scripts/check-env.sh` (macOS) — chỉ đọc, không cài gì.

## 1. Ma trận máy ↔ nền tảng

| Máy | Build được | Thiết bị test thật |
|---|---|---|
| Windows 10/11 x64 | Windows (x64; arm64 tuỳ chọn), Android | Samsung S20 FE (Android, arm64-v8a) qua USB |
| MacBook Pro M1 16 GB | macOS (universal arm64 + x86_64), iOS (arm64 + simulator), Android | iPhone 15 Pro Max, Samsung S20 FE |
| GitHub Actions | Tất cả (xem `ci-plan.md`) | — |

iOS và macOS **chỉ build được trên Mac** (bắt buộc Xcode). Android build được trên cả hai máy.

## 2. Phiên bản đề xuất

Nguyên tắc: **ghim phiên bản** trong repo để mọi máy và CI giống nhau. Bảng dưới là mức đề xuất ban đầu; khi `dev-fe`/`dev-be` tạo `app/` và `engine/` sẽ chốt số cụ thể vào các file ghim.

| Thành phần | Phiên bản đề xuất | Ghim ở đâu |
|---|---|---|
| Flutter SDK (kèm Dart) | kênh **stable** mới nhất tại thời điểm tạo `app/`, sau đó giữ cố định | `.fvmrc` (FVM) hoặc ghi trong file này + CI |
| Visual Studio | VS 2022 (17.x) hoặc VS 2026 (18.x) Community/Build Tools, workload **Desktop development with C++**, Windows 11 SDK (10.0.22621+) | — |
| CMake | ≥ 3.24 (đề xuất 3.28–3.31; CMake 4.x dùng được nhưng có thể vỡ thư viện bên thứ ba cũ) | `cmake_minimum_required` trong `engine/CMakeLists.txt` |
| Ninja | ≥ 1.11 | — |
| Android Studio | bản stable mới nhất (kèm JBR = JDK 21) | — |
| JDK cho Gradle | 17 hoặc 21 | `org.gradle.java.home` (nếu cần) |
| Android SDK | compileSdk/targetSdk 35 (hoặc 36), minSdk **28** (Android 9) | `app/android/app/build.gradle(.kts)` |
| Android NDK | **r27 LTS (27.2.12479018)** — hỗ trợ trang nhớ 16 KB | `ndkVersion` trong Gradle + script build FFmpeg |
| Xcode | bản mới nhất chạy được trên macOS của máy Mac (Apple yêu cầu SDK mới khi upload TestFlight) | ghi trong CI (`xcode-version`) |
| Deployment target | iOS **15.0**, macOS **12.0** | Podfile / Xcode project |
| CocoaPods | ≥ 1.15 (hoặc Swift Package Manager nếu Flutter bật mặc định) | `Podfile.lock` |
| Python | 3.11–3.12 (script build, chuyển đổi model AI) | — |
| FFmpeg | nhánh release 7.x (LGPL, không bật `--enable-gpl`/`--enable-nonfree`) | `scripts/ffmpeg/VERSION` (sẽ tạo) |
| MSYS2 (Windows) | bản mới nhất + gói `make nasm pkgconf diffutils` | — |

Lưu ý LGPL: **không** dùng libx264/libx265 (GPL). Mã hoá H.264/HEVC dùng bộ mã hoá phần cứng của hệ điều hành: Media Foundation (Windows), VideoToolbox (macOS/iOS), MediaCodec (Android). Danh sách codec/filter cụ thể sẽ chốt cùng `dev-be` trong ADR build FFmpeg.

## 3. Dung lượng ổ đĩa cần

| Hạng mục | Windows | Mac |
|---|---|---|
| Visual Studio workload C++ + Windows SDK | 8–10 GB (ổ C:) | — |
| Xcode + 1 iOS Simulator runtime | — | 20–30 GB |
| Flutter SDK + pub cache | 3–4 GB | 3–4 GB |
| Android Studio + SDK + NDK + build-tools | 7–9 GB | 7–9 GB |
| Android Emulator + system image (tuỳ chọn, có thể dùng S20 FE thay thế) | 8–10 GB | 8–10 GB |
| Gradle cache | 3–5 GB | 3–5 GB |
| MSYS2 + công cụ | 1–2 GB | — (Homebrew ~2 GB) |
| Mã nguồn + bản build FFmpeg (đủ các ABI của máy đó) | 3–5 GB | 5–8 GB |
| Thư mục build app/engine, file video mẫu | 5–10 GB | 10–15 GB |
| **Tổng (không emulator)** | **~35–45 GB** | **~55–75 GB** |
| **Tổng (có emulator)** | **~45–55 GB** | **~65–85 GB** |

Khuyến nghị để trống thêm ≥ 20 GB cho file video thử và bộ nhớ tạm khi export. Có thể chuyển cache sang ổ khác bằng biến môi trường `PUB_CACHE`, `GRADLE_USER_HOME`, `ANDROID_AVD_HOME`.

## 4. Cài trên Windows (build Windows + Android)

Script tự động (hỏi xác nhận từng bước, chạy lại được nhiều lần): `scripts/install-dev-windows.ps1`. Nên chạy thử `-DryRun` trước. Các bước thủ công tương đương:

1. **Giải phóng ổ đĩa** theo bảng mục 3 (ổ C: cần nhiều nhất vì VS và Android Studio mặc định cài vào C:).
2. **Bật Developer Mode**: Settings → System → For developers (Flutter cần symlink cho plugin). **Long paths** nên bật (`LongPathsEnabled=1`).
3. **Visual Studio** — mở Visual Studio Installer → Modify bản đang có → tick **Desktop development with C++** (gồm MSVC v14x x64/x86, Windows 11 SDK, C++ CMake tools). Nếu cần build Windows arm64 thì thêm *MSVC ARM64 build tools*. Nếu `flutter doctor` không nhận bản VS 2026 thì cài thêm **VS 2022 Build Tools** cùng workload.
4. **Công cụ nền** (winget): `Git.Git`, `Kitware.CMake`, `Ninja-build.Ninja`, `7zip.7zip`, `GitHub.cli` (tuỳ chọn).
5. **Flutter SDK**: `git clone https://github.com/flutter/flutter.git -b stable C:\dev\flutter` (đường dẫn không dấu cách), thêm `C:\dev\flutter\bin` vào PATH người dùng, mở cửa sổ mới, chạy `flutter doctor -v`. Khi đội chốt phiên bản: `git -C C:\dev\flutter checkout <tag>` hoặc dùng FVM.
6. **Android Studio** (`winget install Google.AndroidStudio`) → mở lần đầu, SDK Manager → SDK Tools: *Command-line Tools*, *Build-Tools*, *Platform-Tools*, *NDK (Side by side) 27.2.12479018*, *CMake 3.22.1+*. Sau đó: `flutter doctor --android-licenses` (anh tự đọc và chấp nhận điều khoản).
7. **Thiết bị Android**: trên S20 FE bật *Tuỳ chọn nhà phát triển* → *Gỡ lỗi USB*; cắm máy, `adb devices` phải thấy thiết bị.
8. **MSYS2** (chỉ cần nếu tự build FFmpeg cho Windows trên máy này): `winget install MSYS2.MSYS2`, rồi trong MSYS2: `pacman -S --needed make nasm pkgconf diffutils`. FFmpeg cho Windows được build bằng MSVC: mở *x64 Native Tools Command Prompt*, chạy `C:\msys64\msys2_shell.cmd -use-full-path`, rồi `./configure --toolchain=msvc ...`. Nếu không tự build, dùng bản FFmpeg dựng sẵn từ CI (xem `ci-plan.md`) — tiết kiệm thời gian và dung lượng.
9. Kiểm tra: `powershell -ExecutionPolicy Bypass -File scripts\check-env.ps1 -FlutterDoctor`.

Ghi chú: FFmpeg cho Android nên build trên Linux/macOS (CI, Mac hoặc WSL Ubuntu) rồi tải về, không build trên Windows thuần.

## 5. Cài trên Mac Apple Silicon (build macOS + iOS + Android)

1. **Kiểm tra macOS**: cập nhật lên bản mà Xcode mới nhất yêu cầu. Kiểm tra ổ trống (`df -h /`) theo mục 3 — với MacBook M1 cần ≥ 80 GB trống.
2. **Xcode** từ App Store, sau đó:
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -license accept      # anh tự đọc điều khoản
   xcodebuild -runFirstLaunch
   xcodebuild -downloadPlatform iOS     # simulator runtime
   ```
3. **Rosetta 2** (một số công cụ x86 cần): `softwareupdate --install-rosetta --agree-to-license`.
4. **Homebrew** (https://brew.sh), rồi: `brew install git cmake ninja pkg-config nasm cocoapods gh sevenzip create-dmg`.
5. **Flutter**: `git clone https://github.com/flutter/flutter.git -b stable ~/dev/flutter`, thêm `export PATH="$HOME/dev/flutter/bin:$PATH"` vào `~/.zshrc`, chạy `flutter doctor -v`. (Hoặc `brew install fvm` rồi dùng FVM để ghim phiên bản.)
6. **Android Studio**: `brew install --cask android-studio` → SDK Manager cài như mục 4.6 (NDK 27.2.12479018). `flutter doctor --android-licenses`.
7. **Thiết bị iOS**: cắm iPhone 15 Pro Max, bật *Developer Mode* trên iPhone (Settings → Privacy & Security → Developer Mode), tin cậy máy Mac. Trong Xcode → Settings → Accounts, đăng nhập Apple ID thuộc team (xem mục 6).
8. Kiểm tra: `bash scripts/check-env.sh --flutter-doctor`.

## 6. Apple Developer — phân phối nội bộ iOS/macOS

App là **nội bộ**, không lên App Store công khai. Các lựa chọn:

| Cách | Chi phí | Dùng cho | Hạn chế |
|---|---|---|---|
| Apple ID miễn phí (Personal Team) | 0 | Chạy thử trên iPhone của dev qua Xcode | Provisioning hết hạn sau **7 ngày**, không TestFlight, không notarize macOS |
| **Apple Developer Program** (cá nhân hoặc tổ chức) — **đề xuất** | 99 USD/năm | TestFlight *internal testing* (tối đa 100 thành viên App Store Connect, không cần duyệt), Ad Hoc (≤ 100 thiết bị/loại/năm), ký **Developer ID** + **notarization** cho DMG macOS | Bản TestFlight hết hạn sau 90 ngày; tài khoản tổ chức cần số D-U-N-S và mất vài ngày đến vài tuần để duyệt |
| Apple Developer Enterprise Program | 299 USD/năm | Phân phối nội bộ không giới hạn thiết bị | Điều kiện rất chặt (tổ chức lớn, xét duyệt), không phù hợp đội nhỏ |

Đề xuất: đăng ký **Apple Developer Program dạng tổ chức** (nếu có pháp nhân) hoặc cá nhân, dùng **TestFlight internal** cho iOS và **Developer ID + notarize** cho macOS. Chủ dự án cần tự đăng ký (thanh toán, xác minh danh tính) — DevOps không làm thay.

Sau khi có tài khoản, cần tạo (chủ dự án hoặc người được giao quyền Admin trong App Store Connect):
- Bundle ID (ví dụ `com.<team>.autocut`) cho iOS và macOS.
- App record trong App Store Connect (để dùng TestFlight).
- **App Store Connect API key** (vai trò App Manager) — dùng cho CI upload TestFlight và notarize.
- Chứng chỉ *Apple Distribution* (iOS) và *Developer ID Application* (macOS). Xuất `.p12` và lưu vào GitHub Secrets (xem `ci-plan.md`), **không** đưa vào repo.

## 7. Windows và Android — ký app nội bộ

- **Windows**: chưa ký thì SmartScreen sẽ cảnh báo khi cài. Lựa chọn: (a) không ký, hướng dẫn team bấm "Run anyway" (tạm chấp nhận được cho nội bộ); (b) Azure Trusted Signing (phí tháng thấp, cần xác minh danh tính tổ chức/cá nhân); (c) chứng chỉ code signing OV mua ngoài. Gói MSIX bắt buộc ký; nếu chưa có chứng chỉ thì đóng gói EXE (Inno Setup) hoặc ZIP.
- **Android**: tạo một **keystore release** (chủ dự án tự tạo bằng `keytool`, giữ bản sao lưu an toàn — mất keystore là không cập nhật được app đã cài). Phân phối APK nội bộ (link tải/Firebase App Distribution) hoặc Google Play *Internal testing* (cần tài khoản Play Console 25 USD).

## 8. Sự cố thường gặp

| Triệu chứng | Cách xử lý |
|---|---|
| `flutter doctor` báo thiếu Visual Studio dù đã cài | Thiếu workload *Desktop development with C++*; hoặc Flutter chưa nhận VS 2026 → cài VS 2022 Build Tools |
| Lỗi symlink khi `flutter pub get` trên Windows | Bật Developer Mode |
| Gradle báo sai JDK | Đặt `JAVA_HOME` về JDK 17/21, hoặc `flutter config --jdk-dir <path>` |
| `adb devices` không thấy S20 FE | Cài Samsung USB driver, đổi chế độ USB sang truyền file, chấp nhận khoá RSA trên điện thoại |
| Xcode báo "No signing certificate" | Đăng nhập Apple ID trong Xcode → Accounts, chọn Team trong Signing & Capabilities |
| Ổ đĩa đầy giữa chừng | Xoá `build/`, `flutter clean`, `~/.gradle/caches`, simulator cũ (`xcrun simctl delete unavailable`) |
