# Kết quả kiểm tra môi trường — máy Windows của chủ dự án

> Ngày kiểm tra: 2026-12-04 · Cách kiểm tra: chỉ lệnh đọc (`--version`, `vswhere`, registry, đường dẫn) và `scripts/check-env.ps1`. Không cài đặt gì.
> Chạy lại: `powershell -ExecutionPolicy Bypass -File scripts\check-env.ps1 -FlutterDoctor`

## 1. Phần cứng / hệ điều hành

| Mục | Giá trị | Đánh giá |
|---|---|---|
| Hệ điều hành | Windows 11 Home Single Language 10.0.26300, 64-bit | OK |
| CPU | Intel Core i5-1135G7 (4 nhân / 8 luồng) | Đủ dùng; build FFmpeg + C++ sẽ chậm (ước tính 10–20 phút mỗi cấu hình FFmpeg) |
| RAM | 15.7 GB | Đạt (yêu cầu ≥ 8 GB, đề xuất 16 GB). Nên dùng S20 FE thật thay emulator để tiết kiệm RAM |
| GPU | Intel Iris Xe (driver 32.0.101.7088) | OK — hỗ trợ D3D12, Vulkan 1.3, OpenGL 4.6 |
| Ổ C: | trống **16.5 GB** / 408 GB | **Thiếu** — cần ~40–50 GB trống |
| Ổ D: | trống **7.7 GB** / 50 GB | **Thiếu** — gần đầy, không nên đặt toolchain ở D: |
| Long paths | `LongPathsEnabled=1` | OK |
| Developer Mode | chưa bật | Cần bật (Flutter dùng symlink) |
| WSL | có, Ubuntu, WSL 2 | Tuỳ chọn — dùng được để build FFmpeg cho Android |

## 2. Công cụ phần mềm

| Công cụ | Trạng thái | Phiên bản / đường dẫn | Ghi chú |
|---|---|---|---|
| winget | Có | v1.29.380 | Dùng để cài các công cụ còn thiếu |
| Git | Có | 2.54.0.windows.1 | OK |
| Python | Có | 3.11.0 (`...\Python311\python.exe`) | OK |
| Ninja | Có | 1.11.1 (cài qua pip, trong `Python311\Scripts`) | Dùng được; workload C++ của VS cũng kèm Ninja |
| 7-Zip | Có | 22.01 (`C:\Program Files\7-Zip`) | OK (không có trong PATH, script tự tìm) |
| Java JDK | Có | Oracle JDK 21.0.5, `JAVA_HOME=C:\Program Files\Java\jdk-21` | OK cho Gradle |
| Visual Studio Community 2026 | Có | 18.11.3 | **Chỉ có** workload .NET desktop + ASP.NET; **không có C++** |
| Visual Studio Community 2019 | Có | 16.11.62 | Chỉ có .NET; không có `cl.exe` |
| Workload "Desktop development with C++" (MSVC + Windows SDK) | **Thiếu** | — | Bắt buộc cho engine C++ và `flutter build windows` |
| Windows 10/11 SDK | **Thiếu** | thư mục `Windows Kits\10\Lib` trống | Đi kèm workload C++ |
| CMake | **Thiếu** | — | Có thể dùng CMake đi kèm VS sau khi cài workload C++, nhưng nên cài bản độc lập |
| Flutter SDK / Dart | **Thiếu** | — | `flutter doctor` chưa chạy được |
| Android Studio | **Thiếu** | — | |
| Android SDK / NDK / adb | **Thiếu** | `ANDROID_HOME` chưa đặt | |
| MSYS2 (+ make, nasm, pkgconf) | **Thiếu** | — | Chỉ cần nếu tự build FFmpeg cho Windows trên máy này |
| NASM | **Thiếu** | — | Cần cho FFmpeg x86 (cài trong MSYS2) |
| GitHub CLI (`gh`) | Thiếu (tuỳ chọn) | — | Tiện để tải artifact CI |
| PowerShell 7 | Không có | chỉ có Windows PowerShell 5.1 | Không bắt buộc; các script viết tương thích 5.1 |

Tóm tắt từ script: **12 mục THIẾU, 1 mục CẢNH BÁO** (Developer Mode).

## 3. Việc cần làm theo thứ tự ưu tiên cho M1

M1 cần: chạy app Flutter trên Windows và S20 FE, build engine C++ gọi qua FFI, có FFmpeg.

| # | Việc | Lý do | Dung lượng | Cách cài |
|---|---|---|---|---|
| 0 | **Giải phóng ổ C: lên ≥ 50 GB trống** (hoặc dùng SSD rời cho mã nguồn/cache) | Không đủ chỗ cho bước 1–4 | — | Anh tự dọn; cân nhắc gỡ VS 2019 nếu không còn dùng |
| 1 | Bật **Developer Mode** | Flutter plugin cần symlink | 0 | Settings → For developers |
| 2 | Thêm workload **Desktop development with C++** vào VS 2026 (MSVC x64, Windows 11 SDK, C++ CMake tools) | Build engine C++ và app Windows | 8–10 GB | VS Installer → Modify, hoặc script bước 2 |
| 3 | **CMake** bản độc lập | Build engine ngoài VS, đồng bộ với CI | ~0.1 GB | `winget install Kitware.CMake` |
| 4 | **Flutter SDK** (stable) vào `C:\dev\flutter` + PATH, chạy `flutter doctor` | Toàn bộ app | 3–4 GB | `git clone` (script bước 3) |
| 5 | **Android Studio** + SDK Platform 35, Build-Tools, Platform-Tools, **NDK 27.2.12479018**, CMake | Build Android, chạy trên S20 FE | 7–9 GB | `winget install Google.AndroidStudio` + SDK Manager |
| 6 | `flutter doctor --android-licenses`, bật USB debugging trên S20 FE | Chạy app trên máy thật | 0 | Anh tự chấp nhận điều khoản |
| 7 | **MSYS2** + `make nasm pkgconf diffutils` | Chỉ khi tự build FFmpeg Windows trên máy này (nếu dùng bản dựng sẵn từ CI thì bỏ qua được) | 1–2 GB | `winget install MSYS2.MSYS2` |
| 8 | GitHub CLI (tuỳ chọn) | Tải artifact FFmpeg/app từ CI | ~0.1 GB | `winget install GitHub.cli` |
| — | Android Emulator (không khuyến nghị trên máy này) | Dùng S20 FE thật thay thế | 8–10 GB | — |

Tổng dung lượng cần thêm cho bước 1–8: **khoảng 35–45 GB** (chưa kể emulator).

Tất cả bước 1–8 có trong `scripts/install-dev-windows.ps1` (hỏi xác nhận từng bước, có `-DryRun`). Chạy với quyền Administrator sau khi anh duyệt.

## 4. Lưu ý riêng cho máy này

- VS 2026 là bản rất mới; nếu sau khi cài workload C++ mà `flutter doctor` vẫn báo thiếu Visual Studio, cài thêm **VS 2022 Build Tools** (workload C++), Flutter sẽ nhận.
- Ổ D: chỉ 50 GB, không nên đặt Flutter/Android SDK ở đây. Nếu muốn giữ mã nguồn ở `D:\HuanHV\Autocut`, các thư mục build (`app/build`, `engine/build*`) cũng nằm ở D: → cần dọn D: thêm ~10 GB hoặc chuyển repo sang ổ C:.
- Ninja hiện tại đến từ gói pip của Python; nếu sau này gỡ Python thì Ninja mất theo — nên cài `Ninja-build.Ninja` qua winget cho ổn định.
- Có WSL Ubuntu: có thể build FFmpeg cho Android trong WSL nếu không muốn chờ CI.
