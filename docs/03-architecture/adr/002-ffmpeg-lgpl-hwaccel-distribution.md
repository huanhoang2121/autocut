# ADR-002: FFmpeg — hai cấu hình (LGPL / GPL nội bộ), giải mã/mã hoá phần cứng, cách build và phân phối binary

- Trạng thái: **Đề xuất**
- Ngày: 2026-12-04 · Người viết: Dev BE (có ghi chú từ DevOps)
- Liên quan: ADR-009 (giấy phép), `third-party.md`, spike S1
- Sửa đổi r2 (2026-12-04): chủ dự án **đồng ý dùng x264/x265 (GPL)** làm tuỳ chọn export chất lượng cao vì app chỉ dùng nội bộ (CLAUDE.md, "Quyết định đã chốt") → thêm §1.4 (hai flavor build), sửa §1.2–1.3, rủi ro, spike. Encoder mặc định vẫn là encoder phần cứng/hệ điều hành.

## Bối cảnh
- Engine cần demux/decode MP4/MOV/MKV/FLV (H.264/HEVC, AAC/MP3/PCM), ảnh JPG/PNG/WebP/HEIC, audio MP3/AAC/WAV (F-002); tua nhanh nguồn 4 giờ (F-007); export MP4 H.264 + AAC 48 kHz (F-023); remux/chuyển đổi file tải từ link (F-062).
- Quy tắc dự án: FFmpeg phải cấu hình **LGPL** (không `--enable-gpl`, không `--enable-nonfree`) trừ khi chủ dự án đồng ý. **Chủ dự án đã đồng ý (2026-12-04)** bật `--enable-gpl` **chỉ để thêm libx264/libx265**, với ràng buộc app **chỉ phân phối trong nội bộ tổ chức** (ADR-009 §Ràng buộc). `--enable-nonfree` (libfdk-aac) **vẫn cấm**.
- FFmpegKit (bản dựng sẵn phổ biến cho mobile) đã **ngừng phát triển và gỡ binary** (2025) → phải tự build cho cả 4 nền tảng.
- Máy dev Windows hiện chưa có toolchain C++ → việc build làm trên CI (DevOps).

## 1. Cấu hình LGPL

### 1.1 Nguyên tắc
- `--disable-gpl --disable-nonfree` (mặc định của FFmpeg, ghi rõ trong script để không ai bật nhầm), `--disable-version3` (giữ LGPL-2.1+, tránh LGPL-3 — LGPL-3 có điều khoản "chống tivo hoá" khó tuân thủ trên iOS; chỉ bật nếu cần một thành phần v3 và ghi ADR bổ sung).
- `--disable-everything` rồi **bật từng thành phần cần thiết** (giảm kích thước, giảm bề mặt tấn công, kiểm soát giấy phép).
- `--disable-programs --disable-doc --disable-network --disable-autodetect` (bật thủ công từng hwaccel/thư viện hệ thống cần dùng — tránh tự dò ra thư viện GPL có sẵn trên máy build).
- Thư viện dùng: `libavformat`, `libavcodec`, `libavutil`, `libswresample`, `libswscale` (chỉ dự phòng CPU). **Không** dùng `libavfilter` trong M1 (render bằng GPU của engine); có thể bật một số filter audio sau nếu cần.
- **Liên kết động** (shared) trên mọi nền tảng để thoả LGPL (người dùng thay được thư viện). iOS: dynamic framework trong app bundle (`.xcframework`). Kèm thông báo giấy phép + nơi lấy mã nguồn đúng phiên bản + script build (ADR-009).
- Chạy `ffmpeg -L`/kiểm tra `avcodec_license()` và `avformat_configuration()` trong unit test: test **fail** nếu chuỗi license chứa "GPL" không phải "LGPL" hoặc cấu hình chứa `--enable-gpl`/`--enable-nonfree`.

### 1.2 Danh sách thành phần đề xuất (M1–M3)

| Loại | Bật | Ghi chú giấy phép |
|---|---|---|
| Demuxer | `mov` (MP4/MOV/M4A/HEIF), `matroska` (MKV/WebM), `flv`, `mp3`, `aac`, `wav`, `image2`, `image_jpeg_pipe`, `image_png_pipe`, `image_webp_pipe`, `srt` (nhập phụ đề, tuỳ chọn) | LGPL (mã FFmpeg) |
| Muxer | `mp4`, `mov`, `ipod` (m4a), `matroska` (tuỳ chọn cho file tạm), `wav` | LGPL |
| Parser | `h264`, `hevc`, `aac`, `mpegaudio`, `vp9`, `av1`, `mjpeg`, `png`, `webp` | LGPL |
| BSF | `h264_mp4toannexb`, `hevc_mp4toannexb`, `aac_adtstoasc`, `extract_extradata`, `vp9_superframe_split` | LGPL |
| Decoder phần mềm | `h264`, `hevc`, `aac`, `aac_latm`, `mp3`, `mp3float`, `pcm_s16le/s24le/s32le/f32le/s16be/u8`, `mjpeg`, `png`, `webp`, `vp9` (F-062), `flac` (đọc cache stem) | LGPL |
| Decoder ngoài | `libdav1d` (AV1, F-062 nếu nguồn chỉ có AV1) | dav1d: BSD-2 — tương thích |
| Decoder phần cứng (hwaccel) | Windows: `h264_d3d11va`, `hevc_d3d11va`, `vp9_d3d11va`, `av1_d3d11va` (+ `*_dxva2` dự phòng Win10 máy cũ); Apple: `h264_videotoolbox`, `hevc_videotoolbox`, `vp9_videotoolbox` (khi HĐH hỗ trợ); Android: `h264_mediacodec`, `hevc_mediacodec`, `vp9_mediacodec`, `av1_mediacodec` | Dùng API hệ điều hành — LGPL OK |
| Encoder video (phần cứng/HĐH) | Apple: `h264_videotoolbox`, `hevc_videotoolbox`; Android: `h264_mediacodec`, `hevc_mediacodec`; Windows: `h264_mf`, `hevc_mf` (Media Foundation — dùng MFT phần cứng Intel/AMD/NVIDIA nếu có, có MFT phần mềm H.264 của Windows làm dự phòng), tuỳ chọn `h264_qsv` (libvpl, MIT), `h264_nvenc` (nv-codec-headers, MIT), `h264_amf` (AMF headers, MIT) | Không cần `--enable-gpl/nonfree` — **cần kiểm chứng lại với phiên bản FFmpeg chọn** |
| Encoder video phần mềm (dự phòng, flavor `lgpl`) | `libopenh264` (Cisco OpenH264, BSD-2) | Xem §Rủi ro bằng sáng chế |
| Encoder video phần mềm chất lượng cao (**chỉ flavor `gpl`**, §1.4) | `libx264` (H.264), `libx265` (HEVC) | **GPL-2.0-or-later** → cần `--enable-gpl`; chủ dự án đã đồng ý với ràng buộc chỉ nội bộ |
| Encoder audio | `aac` (nội bộ FFmpeg, LGPL); Apple: `aac_at` (AudioToolbox) tuỳ chọn; `pcm_s16le`, `flac` (cache stem) | **Không** `libfdk_aac` (nonfree) |
| Protocol | `file` (+ AVIO tuỳ biến cho `content://`/fd) | Không bật mạng (`--disable-network`) — engine không truy cập mạng |
| Filter | Không bật ở M1 | |

**Flavor `gpl` thêm đúng hai thành phần** (§1.4): encoder `libx264` (H.264) và `libx265` (HEVC), cờ `--enable-gpl --enable-libx264 --enable-libx265`.

**Không bao giờ bật (cả hai flavor)**: `libfdk-aac` và mọi thứ cần `--enable-nonfree`; các thành phần GPL khác (`libxvid`, `libvidstab`, `frei0r`, `librubberband`, `libpostproc`/`postproc`…) — muốn thêm phải có đồng ý riêng của chủ dự án + cập nhật ADR-009. **Flavor `lgpl`**: không bật bất kỳ thành phần nào cần `--enable-gpl`.

### 1.3 Mã hoá H.264/HEVC: encoder hệ điều hành (mặc định) + x264/x265 (tuỳ chọn)
**Mặc định** export dùng bộ mã hoá phần cứng/hệ điều hành (nhanh, mát máy, đạt F-023 ≤ 60 s). Người dùng có thể chọn **x264/x265** (phần mềm, chất lượng cao hơn ở cùng bitrate, chậm hơn) — chỉ có trong flavor `gpl`:

| Nền tảng | Encoder chính | Dự phòng | Ghi chú |
|---|---|---|---|
| Windows 10/11 | Media Foundation (`h264_mf`, `hevc_mf`) — tự chọn MFT phần cứng (Intel Quick Sync trên i5-1135G7) | MFT phần mềm H.264 của Windows; OpenH264 | HEVC qua MF có thể cần "HEVC Video Extensions" — chỉ H.264 là bắt buộc ở MVP (F-023) |
| macOS 12+ / iOS 15+ | VideoToolbox (`h264_videotoolbox`, `hevc_videotoolbox`) | VideoToolbox phần mềm (Apple tự dự phòng) | iOS không cho dùng GPU khi app ở nền (iPhone, kể cả `BGContinuedProcessingTask`); → không xuất ngầm trên iPhone: vào nền thì tạm dừng ở checkpoint, quay lại foreground tạo lại phiên VideoToolbox và chạy tiếp (ADR-011, chốt 2026-12-05; spike S7 kiểm phiên VT sau khi quay lại) |
| Android 9+ | MediaCodec (`h264_mediacodec` encoder có từ FFmpeg 6.x; hoặc gọi NDK `AMediaCodec` trực tiếp với input Surface) | x264 (`gpl`) / OpenH264 (`lgpl`) | Chất lượng/khả năng điều khiển bitrate khác nhau theo hãng chip — đo trên S20 FE (Exynos 990: bộ mã hoá Samsung MFC, tên codec dạng `c2.exynos.*`/`OMX.Exynos.*`; kiểm chế độ VBR/CBR/CQ hỗ trợ và số phiên đồng thời) |

Hệ quả: ở cùng bitrate, chất lượng bộ mã hoá phần cứng thường thấp hơn x264 preset chậm, bù bằng bitrate cao hơn ở mức "Khuyến nghị". Bảng bitrate đề xuất (để BA/chủ dự án duyệt theo F-023) sẽ chốt sau spike S1, không tự đặt số ở đây.

Encoder phần mềm tuỳ chọn (flavor `gpl`):

| Encoder | Nền tảng bật | Điều khiển tốc độ/chất lượng | Ghi chú |
|---|---|---|---|
| `libx264` (H.264) | Cả 4 nền tảng (iOS xem §1.4 — phụ thuộc kênh phân phối) | CRF theo mức `quality` + trần VBV (`maxrate`/`bufsize`) để ước tính dung lượng còn dùng được; `encoderPreset` → preset x264 `veryfast` / `medium` / `slow` | Chạy CPU → cần **đọc ngược khung** GPU → CPU (pass RGB→NV12 trên GPU rồi readback qua staging texture / PBO / `CVPixelBuffer` khoá CPU); chi phí nhỏ so với thời gian mã hoá |
| `libx265` (HEVC) | **Desktop** (Windows/macOS) ở MVP; mobile chỉ bật nếu S1 cho thấy tốc độ chấp nhận được | CRF + VBV; preset `fast` / `medium` / `slow` | Rất chậm trên mobile; trên Exynos 990 chạy dài dễ giảm xung do nhiệt |

- Chỉ tiêu F-023 "60 s video ≤ 60 s" áp cho **encoder mặc định**. Với x264/x265 UI hiện thời gian ước tính trước khi xuất; **BA cần xác nhận** chỉ tiêu riêng (hoặc không có chỉ tiêu) cho tuỳ chọn chất lượng cao.
- Dự phòng khi encoder hệ điều hành lỗi khởi tạo/giữa chừng: flavor `gpl` → `libx264`; flavor `lgpl` → OpenH264. Kết quả export ghi rõ encoder thực dùng (`engine-api.md` §7.2).
- Bằng sáng chế H.264/HEVC: x264/x265 **không** kèm giấy phép bằng sáng chế (khác encoder phần cứng thường đã được nhà sản xuất cấp phép) — app nội bộ, rủi ro thấp nhưng chủ dự án cần biết (§Rủi ro).

### 1.4 Hai flavor build: `lgpl` và `gpl`

| Phương án | Mô tả | Ưu | Nhược |
|---|---|---|---|
| **A. Hai flavor từ cùng một script** (đề xuất) | `FLAVOR=lgpl` (như §1.2) và `FLAVOR=gpl` (= `lgpl` + `--enable-gpl --enable-libx264 --enable-libx265`). CI build cả hai; bản phát hành nội bộ dùng `gpl`. Engine biên dịch **một mã nguồn**, phát hiện encoder có sẵn lúc chạy (`avcodec_find_encoder_by_name`) và báo qua `ac_engine_get_capabilities` | Luôn có đường lui sạch giấy phép nếu sau này phát hành ra ngoài hoặc nếu một kênh phân phối (ví dụ TestFlight/App Store cho iOS) không hợp với GPL: đổi flavor, tuỳ chọn x264/x265 tự ẩn; test giấy phép rõ ràng cho từng flavor | CI build gấp đôi FFmpeg (cache theo hash script giảm chi phí); phải test engine trên cả hai flavor |
| B. Chỉ một bản GPL | Bỏ flavor LGPL | Đơn giản nhất cho CI | Mất đường lui; muốn phát hành ra ngoài phải làm lại build + kiểm lại toàn bộ; không linh hoạt theo kênh phân phối iOS |
| C. FFmpeg giữ LGPL; engine gọi trực tiếp API x264/x265 trong một thư viện riêng `autocut_swenc` nạp động | Tách phần GPL ra một module | FFmpeg luôn LGPL | Phải tự viết lớp bọc x264/x265 (FFmpeg đã có sẵn); về giấy phép, nạp động một module GPL vào cùng tiến trình nhìn chung **không** tránh được nghĩa vụ GPL cho tổng thể app → không lợi gì thực chất |

**Đề xuất: A.** Chi tiết:
- Tên artifact: `ffmpeg-<ver>-<platform>-<arch>-<lgpl|gpl>-<buildhash>.zip`; x264/x265 build từ mã nguồn ghim theo commit/tag + checksum, kèm `LICENSE` và mã nguồn tương ứng (nghĩa vụ GPL: người nhận binary phải lấy được mã nguồn đầy đủ — ADR-009).
- Test giấy phép theo flavor: `lgpl` → `avcodec_license()` phải là LGPL, cấu hình không có `--enable-gpl`/`--enable-nonfree`; `gpl` → chỉ được phép `--enable-gpl` + đúng `libx264`, `libx265`, **không** `--enable-nonfree`, không thành phần GPL nào khác.
- Giữ `--disable-version3` ở cả hai flavor (x264/x265 là GPL-2.0-or-later → FFmpeg flavor `gpl` là GPL-2.0-or-later).
- Liên kết: vẫn **động** ở cả hai flavor (cùng một cách đóng gói §4); x264/x265 build thành thư viện động riêng (`libx264`, `libx265`) hoặc tĩnh vào `avcodec` — DevOps chọn theo độ dễ build từng nền tảng.
- Bản phát hành nội bộ: Windows, macOS, Android dùng `gpl`. **iOS**: dùng `gpl` nếu phân phối ad-hoc / Apple Developer Enterprise; nếu phân phối qua **TestFlight** (thuộc điều khoản App Store, xung đột đã biết với GPL) → đề xuất dùng `lgpl` cho iOS (iOS không có tuỳ chọn x264/x265) — **DevOps/PM chốt kênh phân phối iOS**.
- Kích thước tăng thêm của flavor `gpl` (x264 + x265, mỗi kiến trúc) đo trong S1.

## 2. Giải mã phần cứng từng nền tảng

| Nền tảng | Cơ chế | Đầu ra (cho zero-copy, ADR-003) | Ghi chú/rủi ro |
|---|---|---|---|
| Windows | `hwaccel d3d11va` (Win8+), `dxva2` dự phòng | `ID3D11Texture2D` NV12/P010 (texture array) | Dùng chung `ID3D11Device` với renderer (truyền vào `AVD3D11VADeviceContext`); i5-1135G7 (Iris Xe, Gen12) hỗ trợ H.264, HEVC 8/10-bit, VP9, AV1 decode |
| macOS / iOS | `hwaccel videotoolbox` | `CVPixelBuffer` (IOSurface) → `CVMetalTextureCache` | HEVC 10-bit/HDR → Q-F002-2 |
| Android | `h264_mediacodec`/`hevc_mediacodec` (FFmpeg, cần `av_jni_set_java_vm`; bản FFmpeg mới có tuỳ chọn dùng NDK MediaCodec — **cần kiểm chứng**) hoặc tự viết bọc NDK `AMediaCodec` | Output vào `Surface` của `SurfaceTexture`/`ImageReader` → `AHardwareBuffer` → `EGLImage` → `GL_TEXTURE_EXTERNAL_OES` | Số instance decoder đồng thời có giới hạn theo máy (F-064 3 lớp từ **cùng** 1 clip dùng 1 decoder — tốt); hành vi khác nhau theo hãng; seek chậm hơn desktop |
| Mọi nền tảng | Dự phòng phần mềm (decoder FFmpeg, đa luồng) | `AVFrame` YUV trên CPU → upload texture | Dùng khi HW lỗi hoặc codec không hỗ trợ (F-007: "vẫn hiển thị, có thể chậm, không crash") |

Chính sách: thử HW trước; lỗi khởi tạo/giữa chừng → tự chuyển SW cho phiên đó và ghi log; thống kê đường decode đang dùng trong `ac_preview_get_stats`.

## 3. Cách build: script tự viết vs vcpkg vs khác

| Tiêu chí | A. Script tự viết (shell/PowerShell gọi `configure`) | B. vcpkg (port `ffmpeg` + features, overlay port) | C. Conan | D. Dùng bản dựng sẵn bên ngoài (BtbN, các bản "ffmpeg-kit fork") |
|---|---|---|---|---|
| Kiểm soát cờ `configure` (danh sách §1.2) | Toàn quyền | Qua features + overlay port (sửa `portfile.cmake`) — được nhưng phải duy trì overlay | Tương tự B | Không — bản dựng sẵn thường GPL hoặc thiếu hwaccel |
| 4 nền tảng (gồm iOS, Android nhiều ABI) | Phải tự viết từng toolchain (NDK, xcrun, MSVC/clang-cl) | Có triplet sẵn (`x64-windows`, `arm64-osx`, `arm64-ios`, `arm64-android`) — iOS/Android là "community triplet", **cần kiểm chứng** với ffmpeg + hwaccel | Có, ít dùng cho iOS | Không đủ |
| Đóng gói xcframework/AAR | Tự làm | Tự làm thêm | Tự làm thêm | — |
| Tái lập (reproducible), cache CI | Tự cache theo hash script | Binary cache có sẵn | Có | — |
| Phụ thuộc kèm (dav1d, openh264, libvpl) | Tự build từng cái | vcpkg build luôn | Có | — |
| Công sức ban đầu | Cao | Trung bình | Trung bình | Thấp nhưng không đạt LGPL/hwaccel |

**Đề xuất**: **A — script tự viết, chạy trên CI**, lý do: (1) cờ `configure` là chỗ quyết định giấy phép, cần nhìn thấy trực tiếp trong một file review được; (2) đầu ra cần định dạng riêng (xcframework cho iOS/macOS, `.so` theo ABI cho Android, DLL + import lib cho Windows); (3) ít phụ thuộc vào trạng thái port của bên thứ ba. vcpkg được thử trong spike S1 như **phương án dự phòng** cho Windows/macOS nếu script tốn quá nhiều công.

Cụ thể (DevOps sở hữu, Dev BE review cờ):
- `engine/third_party/build/ffmpeg/` (hoặc `tools/` do DevOps chọn): `common-flags.txt` (danh sách §1.2 — một nguồn duy nhất), `build-windows.ps1` (MSVC qua `--toolchain=msvc`, hoặc clang-cl), `build-apple.sh` (macOS arm64+x86_64, iOS arm64, iOS simulator arm64+x86_64 → `xcframework`), `build-android.sh` (NDK r2x, `arm64-v8a` bắt buộc; `x86_64` cho emulator; `armeabi-v7a` chỉ nếu team có máy 32-bit — S20 FE là arm64).
- Phiên bản: ghim một bản phát hành ổn định của FFmpeg (nhánh LTS 7.1 hoặc 8.x mới nhất tại thời điểm spike — Dev BE + DevOps chốt trong S1) theo tag + checksum tarball.
- Đầu ra: artifact có tên `ffmpeg-<ver>-<platform>-<arch>-lgpl-<buildhash>.zip`, kèm `LICENSE`, `CONFIGURE_FLAGS.txt`, `SOURCE_URL.txt`; lưu ở GitHub Releases nội bộ/package registry. CMake của engine tải artifact theo phiên bản ghim và kiểm SHA-256 (không build FFmpeg trên máy dev).
- Bản debug: build có symbol tách riêng để đọc crash.

## 4. Phân phối binary trong app

| Nền tảng | Dạng | Vị trí |
|---|---|---|
| Windows | `avcodec-XX.dll`, `avformat-XX.dll`, `avutil-XX.dll`, `swresample-X.dll`, `swscale-X.dll` (+ `dav1d.dll`, `openh264` nếu dùng) | Cạnh `autocut_engine.dll` trong thư mục app |
| macOS | `.framework` động trong `Contents/Frameworks`, ký cùng app (hardened runtime, notarize) | |
| iOS | `.xcframework` → embed & sign | Dynamic framework (được Apple cho phép) |
| Android | `.so` trong `jniLibs/<abi>/` của plugin | `extractNativeLibs`/nén theo cấu hình DevOps |

Thông báo giấy phép (màn "Giới thiệu / Giấy phép" trong app) liệt kê FFmpeg LGPL-2.1+ kèm liên kết mã nguồn đúng phiên bản và cờ build (ADR-009).

## Quyết định đề xuất (tóm tắt)
FFmpeg tự build, **liên kết động**, `--disable-everything` + bật đúng danh sách §1.2, **hai flavor** từ cùng script: `lgpl` (LGPL-2.1+) và `gpl` (= `lgpl` + libx264/libx265, GPL-2.0+) — bản phát hành nội bộ dùng `gpl` (iOS tuỳ kênh phân phối, §1.4); decode ưu tiên phần cứng (D3D11VA / VideoToolbox / MediaCodec) với dự phòng phần mềm; **encode mặc định bằng encoder của hệ điều hành/phần cứng** (Media Foundation / VideoToolbox / MediaCodec), **tuỳ chọn x264/x265** cho chất lượng cao; dự phòng phần mềm x264 (`gpl`) hoặc OpenH264 (`lgpl`); AAC bằng encoder nội bộ FFmpeg; build bằng **script tự viết trên CI**, vcpkg là phương án dự phòng.

## Hệ quả
- Không phụ thuộc bản dựng của bên thứ ba; tuân thủ giấy phép rõ ràng cho từng flavor.
- Flavor `gpl` làm **toàn bộ app phát hành** chịu điều kiện GPL (ADR-009): hợp lệ với điều kiện "chỉ nội bộ"; **nếu sau này phát hành ra ngoài tổ chức phải xem lại** (chuyển `lgpl` hoặc tuân thủ GPL đầy đủ).
- Chất lượng export phụ thuộc phần cứng → cần kiểm định riêng từng máy tham chiếu (G4: "khác biệt không nhận thấy bằng mắt").
- DevOps phải duy trì 3 script build + cập nhật bảo mật FFmpeg định kỳ.

## Rủi ro
| Rủi ro | Giảm thiểu |
|---|---|
| Bằng sáng chế H.264/HEVC/AAC (khác với giấy phép mã nguồn) | Encoder phần cứng/HĐH thường đã được nhà sản xuất cấp phép; OpenH264: chỉ binary do Cisco phát hành mới kèm giấy phép bằng sáng chế — nếu tự build từ mã nguồn thì không. App nội bộ, không phân phối công khai → rủi ro thấp, nhưng **chủ dự án cần biết**; không phải ý kiến pháp lý |
| MediaCodec encoder kém ổn định/thiếu điều khiển bitrate trên một số máy (S20 FE dùng bộ mã hoá Exynos MFC của Exynos 990) | Đo trên S20 FE Exynos; dự phòng x264 (`gpl`) / OpenH264 (`lgpl`) |
| x264/x265 chậm trên mobile, nóng máy, Exynos 990 giảm xung khi tải CPU kéo dài | x265 chỉ desktop ở MVP; hiện thời gian ước tính; số luồng mã hoá theo cụm nhân lớn; đo nhiệt/giảm xung trong S1 |
| App phát hành chứa GPL: nếu bị phân phối ra ngoài tổ chức thì phát sinh nghĩa vụ GPL (cung cấp mã nguồn toàn bộ app) | Ràng buộc "chỉ nội bộ" ghi ở ADR-009; giữ flavor `lgpl` luôn build/test được để đổi nhanh |
| CRF làm ước tính dung lượng kém chính xác (F-023 ±30%) | Trần VBV + bảng hệ số thực nghiệm từ S1; ước tính trả `confidence` |
| Media Foundation H.264 encoder phần mềm chậm trên máy không có QSV | i5-1135G7 có QSV; máy khác: thử `h264_qsv`/`nvenc`/`amf` trực tiếp |
| FLV/MKV thiếu chỉ mục → tua chậm | Chỉ mục keyframe riêng (overview §3.3) |
| `--disable-autodetect` làm thiếu hwaccel | Bật tường minh `--enable-d3d11va --enable-dxva2 --enable-videotoolbox --enable-mediacodec --enable-jni` (Android) và kiểm tra trong test |

## Việc cần spike (S1)
1. Build 4 nền tảng với danh sách §1.2, đo kích thước binary.
2. Kiểm tra chuỗi giấy phép trong test tự động.
3. Decode HW 1080p30/1080p60/1440p60 H.264+HEVC; đo fps decode, thời gian seek chính xác trong file 4 giờ MKV và FLV (có/không chỉ mục).
4. Encode H.264 1080p30 60 s trên 4 máy tham chiếu: thời gian, bitrate thực, chất lượng (VMAF/PSNR với nguồn — chỉ để so sánh các mức), phát được trên trình phát mặc định 4 nền tảng.
5. So sánh nhanh vcpkg cho Windows/macOS (≤ 1 ngày).
6. Build flavor `gpl` (x264 + x265) cho 4 nền tảng; test giấy phép theo flavor; đo kích thước tăng thêm.
7. Encode H.264 1080p30 60 s bằng x264 (`veryfast`/`medium`/`slow`) và HEVC bằng x265 (desktop): thời gian, VMAF so với encoder hệ điều hành ở cùng bitrate; trên S20 FE ghi nhiệt độ/trạng thái nhiệt (`PowerManager` thermal status) và tốc độ ở lần chạy thứ hai liên tiếp.
