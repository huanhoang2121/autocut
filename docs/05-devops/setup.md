# Thiết lập môi trường dev — Autocut

> Phạm vi: máy dev để build **Windows + Android** (máy Windows) và **macOS + iOS + Android** (MacBook Apple Silicon).
> Cập nhật: 2026-12-24 · Phụ trách: DevOps
> Kiểm tra nhanh máy hiện tại: `scripts/check-env.ps1` (Windows) hoặc `scripts/check-env.sh` (macOS) — chỉ đọc, không cài gì.

## 1. Ma trận máy ↔ nền tảng

| Máy | Build được | Thiết bị test thật |
|---|---|---|
| Windows 10/11 x64 | Windows (x64; arm64 tuỳ chọn), Android | Samsung S20 FE (Android, arm64-v8a) qua USB |
| MacBook Pro M1 16 GB | macOS (universal arm64 + x86_64), iOS (arm64 + simulator), Android | iPhone 15 Pro Max, Samsung S20 FE |
| GitHub Actions | Hiện có: engine (Windows không FFmpeg; macOS đủ FFmpeg, hai chip), kiểm app, build và chạy thử app macOS (xem `ci-plan.md`) | — |

iOS và macOS **chỉ build được trên Mac** (bắt buộc Xcode). Build bản macOS: [`build-macos.md`](build-macos.md). iOS chưa build được; việc còn thiếu ở [`macos-ios-gap.md`](macos-ios-gap.md). Android build được trên cả hai máy.

## 2. Phiên bản đề xuất

Nguyên tắc: **ghim phiên bản** trong repo để mọi máy và CI giống nhau. Flutter và FFmpeg đã ghim; các dòng còn lại là mức đề xuất.

| Thành phần | Phiên bản đề xuất | Ghim ở đâu |
|---|---|---|
| Flutter SDK (kèm Dart 3.14.2) | **3.50.2** (stable) | `environment: flutter` trong `app/pubspec.yaml` và `FLUTTER_VERSION` trong `.github/workflows/ci.yml`; nâng cấp thì sửa cả hai |
| Visual Studio | VS 2022 (17.x) hoặc VS 2026 (18.x) Community/Build Tools, workload **Desktop development with C++**, Windows 11 SDK (10.0.22621+) | — |
| CMake | ≥ **3.26** khi đóng gói mô hình giọng nói (lệnh `copy_directory_if_different`), ≥ 3.25 cho preset. Máy dev dùng 4.4, runner CI dùng 4.5 | `CMakePresets.json` (3.25), `engine/CMakeLists.txt` (3.24) |
| Ninja | ≥ 1.11 | — |
| Android Studio | bản stable mới nhất (kèm JBR = JDK 21) | — |
| JDK cho Gradle | 17 hoặc 21 | `org.gradle.java.home` (nếu cần) |
| Android SDK | compileSdk/targetSdk 35 (hoặc 36), minSdk **28** (Android 9) | `app/android/app/build.gradle(.kts)` |
| Android NDK | **r27 LTS (27.2.12479018)** — hỗ trợ trang nhớ 16 KB | `ndkVersion` trong Gradle + script build FFmpeg |
| Xcode | bản mới nhất chạy được trên macOS của máy Mac. CI dùng Xcode mặc định của runner `macos-15-intel` | runner trong `ci.yml` |
| Deployment target | iOS **15.0**, macOS **12.0** | Xcode project |
| CocoaPods | Hiện không cần: dự án Xcode dùng Swift Package, không có Podfile. Chỉ cài nếu một plugin đòi | — |
| Python | 3.11–3.12 (script build, chuyển đổi model AI) | — |
| FFmpeg | **9.1** (bản ổn định mới nhất khi ghim, 2026-12), hai flavor `lgpl`/`gpl` (ADR-002 §1.4); x264 nhánh stable (ghim commit), x265 4.2, zlib 1.4 | `scripts/ffmpeg/versions.env` |
| MSYS2 (Windows) | bản mới nhất + gói `make nasm pkgconf diffutils` | — |

Giấy phép: flavor `lgpl` không có thành phần GPL; flavor `gpl` chỉ thêm libx264/libx265 (chủ dự án đồng ý 2026-12-04, **chỉ phân phối nội bộ**). Không flavor nào bật `--enable-nonfree`. Mã hoá mặc định vẫn là bộ mã hoá của hệ điều hành (Media Foundation / VideoToolbox / MediaCodec). Chi tiết build: mục 9.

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
5. **Flutter SDK**: `git clone https://github.com/flutter/flutter.git -b stable C:\dev\flutter` (đường dẫn không dấu cách), thêm `C:\dev\flutter\bin` vào PATH người dùng, mở cửa sổ mới, chạy `flutter doctor -v`. Chuyển đúng phiên bản đã ghim: `git -C C:\dev\flutter checkout 3.50.2` hoặc dùng FVM.
6. **Android Studio** (`winget install Google.AndroidStudio`) → mở lần đầu, SDK Manager → SDK Tools: *Command-line Tools*, *Build-Tools*, *Platform-Tools*, *NDK (Side by side) 27.2.12479018*, *CMake 3.22.1+*. Sau đó: `flutter doctor --android-licenses` (anh tự đọc và chấp nhận điều khoản).
7. **Thiết bị Android**: trên S20 FE bật *Tuỳ chọn nhà phát triển* → *Gỡ lỗi USB*; cắm máy, `adb devices` phải thấy thiết bị.
8. **MSYS2** (chỉ cần nếu tự build FFmpeg cho Windows trên máy này): `winget install MSYS2.MSYS2`, rồi trong MSYS2: `pacman -S --needed make nasm pkgconf diffutils`. FFmpeg cho Windows được build bằng MSVC: mở *x64 Native Tools Command Prompt*, chạy `C:\msys64\msys2_shell.cmd -use-full-path`, rồi `./configure --toolchain=msvc ...` — script `scripts/ffmpeg/build-windows.ps1` làm sẵn toàn bộ (xem mục 9).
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
4. **Homebrew** (https://brew.sh), rồi: `brew install git cmake ninja pkg-config nasm gh sevenzip create-dmg`.
5. **Flutter**: `git clone https://github.com/flutter/flutter.git -b stable ~/dev/flutter`, thêm `export PATH="$HOME/dev/flutter/bin:$PATH"` vào `~/.zshrc`, chuyển đúng phiên bản đã ghim bằng `git -C ~/dev/flutter checkout 3.50.2`, chạy `flutter doctor -v`. (Hoặc dùng FVM.)
6. **Android Studio**: `brew install --cask android-studio` → SDK Manager cài như mục 4.6 (NDK 27.2.12479018). `flutter doctor --android-licenses`.
7. **Thiết bị iOS**: cắm iPhone 15 Pro Max, bật *Developer Mode* trên iPhone (Settings → Privacy & Security → Developer Mode), tin cậy máy Mac. Trong Xcode → Settings → Accounts, đăng nhập Apple ID thuộc team (xem mục 6).
8. Kiểm tra: `bash scripts/check-env.sh --flutter-doctor`.
9. **Build thử engine** (giống CI, không FFmpeg, chỉ Apple Silicon):
   ```bash
   cd engine
   cmake --preset macos-debug -DCMAKE_OSX_ARCHITECTURES=arm64
   cmake --build --preset macos-debug
   ctest --preset macos-debug
   ```
   Phải có `-DCMAKE_OSX_ARCHITECTURES=arm64` vì build universal chưa chạy được. Test `TextRender.GoldenHashes` có thể lỗi trên arm64 (`macos-ios-gap.md` mục B1, B5).

## 6. Apple Developer — phân phối nội bộ iOS/macOS

> Đã chốt 2026-12-05: trước mắt dùng **Apple ID miễn phí**, cài từ Xcode. Phần "đề xuất" bên dưới áp dụng khi cả team cần dùng.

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

## 9. Build FFmpeg (Windows x64)

Script: `scripts/ffmpeg/build-windows.ps1` (vỏ PowerShell: tìm VS qua `vswhere`, gọi `vcvars64.bat`, mở MSYS2 với PATH của MSVC) → `scripts/ffmpeg/build-windows.sh` (tải nguồn, kiểm checksum, build zlib/x264/x265/FFmpeg, kiểm giấy phép, đóng gói).

| File | Nội dung |
|---|---|
| `scripts/ffmpeg/versions.env` | Phiên bản + URL + SHA-256 nguồn đã ghim (FFmpeg 9.1, zlib 1.4, x265 4.2; x264 ghim theo commit git). SHA-256 FFmpeg đã đối chiếu chữ ký GPG của ffmpeg.org (khoá `FCF986EA15E6E293A5644F10B4322F04D67658D8`), zlib đối chiếu hash công bố trên zlib.net |
| `scripts/ffmpeg/flags/common.txt` | Danh sách cờ `configure` dùng chung mọi nền tảng (nguồn duy nhất cho ADR-002 §1.2) |
| `scripts/ffmpeg/flags/windows.txt` | Thêm cho Windows: MSVC, D3D11VA/DXVA2 (H.264/HEVC/VP9/AV1), Media Foundation (`h264_mf`, `hevc_mf`) |
| `scripts/ffmpeg/flags/gpl.txt` | Flavor `gpl` thêm đúng `--enable-gpl --enable-libx264 --enable-libx265` |

Yêu cầu: Visual Studio (workload C++), MSYS2 tại `C:\msys64` với `make nasm pkgconf diffutils`, mạng để tải nguồn lần đầu. CMake/Ninja lấy từ bản đi kèm Visual Studio.

```powershell
# cả hai flavor (lgpl rồi gpl)
powershell -ExecutionPolicy Bypass -File scripts\ffmpeg\build-windows.ps1
# chỉ một flavor, build lại dù đã có
powershell -ExecutionPolicy Bypass -File scripts\ffmpeg\build-windows.ps1 -Flavor lgpl -Force
# tham số khác: -OutRoot D:\ffmpeg  -Jobs 8  -Msys2Root C:\msys64  -VcVars <đường dẫn vcvars64.bat>
```

Đầu ra (ngoài repo, **không commit binary**):

```
C:\dev\ffmpeg\
  _src\                     tarball nguồn (đã kiểm SHA-256, dùng lại)
  _deps\<hash>\             zlib/x264/x265 tĩnh (cache theo versions.env)
  _work\                    thư mục build tạm
  9.1\lgpl\  9.1\gpl\       bin\ (DLL + ffmpeg.exe/ffprobe.exe), include\, lib\ (import .lib), licenses\,
                            BUILDINFO.txt, CONFIGURE_FLAGS.txt, LICENSE-REPORT.txt, SHA256SUMS.txt, BUILD_HASH
  9.1\ffmpeg-9.1-windows-x64-<flavor>-<hash>.zip (+ .sha256)
```

- Chạy lại được nhiều lần: flavor đã có `BUILD_HASH` trùng (cùng `versions.env`, danh sách cờ, `RECIPE_VERSION` trong script, phiên bản MSVC) thì bỏ qua; `-Force` để build lại. Sửa script mà làm đổi binary/bố cục đầu ra thì tăng `RECIPE_VERSION`.
- Khi chạy trên máy đang bận (Windows Update, quét virus), bước `configure` của MSYS2 có thể chậm hơn nhiều lần (mỗi phép thử tạo một `.exe` mới bị phần mềm diệt virus quét). Nếu được, thêm `C:\dev\ffmpeg\_work` vào danh sách loại trừ của phần mềm diệt virus (anh tự quyết, em không đổi cài đặt bảo mật).
- Script **dừng với lỗi** nếu: checksum nguồn sai; có tên thành phần trong danh sách cờ không tồn tại; flavor `lgpl` có `--enable-gpl` hoặc `ffmpeg -L` không phải LGPL; flavor `gpl` có thư viện ngoài khác x264/x265; bất kỳ flavor nào có `--enable-nonfree`/`--enable-version3`.
- `ffmpeg.exe`, `ffprobe.exe` và `avfilter-*.dll` chỉ để kiểm tra bản build; app chỉ đóng gói `avformat`, `avcodec`, `avutil`, `swresample`, `swscale` (ADR-002 §4).
- x264/x265 được liên kết **tĩnh vào `avcodec-*.dll`** của flavor `gpl` (không có DLL riêng). x265 build 8-bit.
- AV1: chỉ giải mã qua phần cứng (D3D11VA/DXVA2); chưa có `libdav1d` cho giải mã AV1 phần mềm.
- Media Foundation (kiểm trên i5-1135G7, Iris Xe): mặc định `h264_mf` chọn MFT **phần mềm** của Windows ("H264 Encoder MFT"); muốn dùng Quick Sync phải đặt `hw_encoding=1` và đưa khung **NV12** (khi đó chọn "Intel Hardware H264/H265 Encoder MFT"). `hevc_mf` không có `hw_encoding` sẽ rơi vào MFT phần mềm của "HEVC Video Extensions" và lỗi `0x80004005` → engine nên luôn bật `hw_encoding=1` + NV12 cho HEVC.
- Import library (`avcodec.lib`…) được script chuyển từ `bin\` sang `lib\` (bản cài MSVC của FFmpeg đặt chúng cạnh DLL) để khớp `engine/cmake/AutocutFFmpeg.cmake`.

Kiểm tra nhanh:

```powershell
$ff = 'C:\dev\ffmpeg\9.1\lgpl\bin\ffmpeg.exe'
& $ff -version; & $ff -hide_banner -L | Select-Object -First 3
& $ff -hide_banner -hwaccels                       # d3d11va, dxva2
& $ff -hide_banner -encoders | Select-String '_mf|aac|libx26'
```

Dùng với engine (chỉ configure):

```powershell
cmake -S engine -B build\engine-ff -G Ninja -DAC_WITH_FFMPEG=ON `
  -DAC_FFMPEG_ROOT=C:/dev/ffmpeg/9.1/gpl -DAC_FFMPEG_FLAVOR=gpl
```

Khi chạy engine/app cần các DLL trong `C:\dev\ffmpeg\9.1\<flavor>\bin` nằm cạnh `autocut_engine.dll` hoặc trong PATH (DevOps-3 sẽ tự chép khi đóng gói app).

Cập nhật phiên bản: sửa `versions.env` (URL + SHA-256 mới, kiểm chữ ký `.asc` của ffmpeg.org trước khi ghim), chạy lại script; xem `configure.out` không còn cảnh báo, rồi kiểm lại các lệnh trên.
