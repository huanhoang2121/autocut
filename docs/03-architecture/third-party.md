# Danh mục thư viện, mô hình và tài nguyên bên thứ ba

> Cập nhật: 2026-12-04 · Chủ sở hữu: Dev BE (phần engine/AI/downloader), Dev FE bổ sung phần Flutter/pub · Chính sách: `adr/009-third-party-licenses.md`
> Sửa đổi r2 (2026-12-04): thêm x264/x265 (GPL, đã được chủ dự án đồng ý, **chỉ nội bộ**); FFmpeg hai flavor; mô hình AI đóng gói sẵn (giấy phép trọng số phải cho phép phân phối lại); runtime dự phòng cho GPU Mali.
> Trạng thái cột "TT": **Đề xuất** (chưa dùng, chờ spike) · **Dùng** · **Loại**. Giấy phép ghi theo hiểu biết hiện tại — mục có "(kiểm chứng)" phải xác minh lại từ nguồn gốc trước khi dùng.

## 1. Engine — media, render, audio

| Thư viện | Dùng cho | Giấy phép | Liên kết | TT | Ghi chú |
|---|---|---|---|---|---|
| FFmpeg (libavformat, libavcodec, libavutil, libswresample, libswscale) | Demux/decode/encode/mux | Flavor `lgpl`: LGPL-2.1-or-later · Flavor `gpl`: GPL-2.0-or-later (do bật x264/x265) · không nonfree ở cả hai | Động | **Dùng** flavor `lgpl` 9.1 (BE-2, 2026-12-09, bản DevOps `C:\devfmpeg\9.1\lgpl`, `--extra-version=autocut-lgpl`); `gpl` chờ DevOps | Phiên bản ghim 9.1; cờ build + hai flavor ở ADR-002 §1.2/§1.4; bản phát hành nội bộ dùng `gpl` (iOS tuỳ kênh phân phối) |
| x264 | Encoder H.264 phần mềm chất lượng cao (tuỳ chọn export) | **GPL-2.0-or-later** (có bán giấy phép thương mại) | Động hoặc tĩnh trong `avcodec` (flavor `gpl`) | Đề xuất | Chủ dự án đồng ý 2026-12-04, **ràng buộc chỉ phân phối nội bộ** (ADR-009); kèm mã nguồn đúng commit; không kèm giấy phép bằng sáng chế H.264 |
| x265 | Encoder HEVC phần mềm (tuỳ chọn export, desktop ở MVP) | **GPL-2.0-or-later** (có bán giấy phép thương mại) | Như x264 | Đề xuất | Như x264; không kèm giấy phép bằng sáng chế HEVC |
| dav1d | Decode AV1 (F-062) | BSD-2-Clause | Động/tĩnh | Đề xuất | Chỉ nếu cần AV1 |
| OpenH264 (Cisco) | Encode H.264 dự phòng (chỉ flavor `lgpl`; flavor `gpl` dự phòng bằng x264) | BSD-2-Clause | Động | Đề xuất | Giấy phép bằng sáng chế chỉ áp cho binary do Cisco phát hành (ADR-002) |
| Intel oneVPL / libvpl | `h264_qsv` (tuỳ chọn) | MIT | Động | Đề xuất | |
| nv-codec-headers | `h264_nvenc` (tuỳ chọn) | MIT | Header | Đề xuất | |
| AMF headers | `h264_amf` (tuỳ chọn) | MIT | Header | Đề xuất | |
| sokol_gfx + sokol-shdc | Lớp trừu tượng GPU, biên dịch chéo shader | zlib | Tĩnh (header) | Đề xuất | ADR-003, chốt sau S2 |
| HarfBuzz 10.4.0 | Shaping chữ tiếng Việt (dấu chồng, kerning), đường viền glyph (hb-draw, áp trục font biến thiên `wght`), đọc thông tin font (bảng name, OS/2, fvar, cmap) cho lớp chữ F-015 / mẫu §13 | MIT ("Old MIT") | Tĩnh (link vào DLL engine) | **Dùng** (BE-TEXT, 2026-12-17) | FetchContent `harfbuzz-10.4.0.tar.xz`, SHA-256 `480b6d25…9beaad8` ghim trong `engine/cmake/AutocutDependencies.cmake`; biên dịch bản gộp `src/harfbuzz.cc` với hàm font OpenType riêng của HarfBuzz (không FreeType, không ICU/glib). Kèm tệp `COPYING` của HarfBuzz khi phát hành |
| sherpa-onnx 2.0.4 (C API) | Chạy mô hình nhận dạng F-036 | Apache-2.0 | Động, nạp lúc chạy | **Dùng** (Windows, 2026-12-23) | Header `engine/third_party/sherpa-onnx/c-api.h`; DLL trong `assets/asr` |
| onnxruntime | Kèm sherpa-onnx | MIT | Động | **Dùng** (Windows, 2026-12-23) | |
| VietASR int8 (`dangvansam/viet-asr`) | Mô hình tiếng Việt F-036 | Apache-2.0 | Tệp dữ liệu | **Dùng** (2026-12-23) | ~104 MB cả bộ, kèm app; ghim SHA-256 trong `engine/assets/asr/bundle.json` |
| Silero VAD | Tìm đoạn có tiếng nói | MIT | Tệp dữ liệu | **Dùng** (2026-12-23) | |
| FreeType | Raster glyph | FreeType License (FTL) | — | **Không dùng** (BE-TEXT) | HarfBuzz đã cho đường viền glyph (kể cả font biến thiên); engine tự raster (vùng phủ chính xác + viền bằng trường khoảng cách) nên không cần FreeType. Chỉ thêm lại nếu cần hinting cỡ nhỏ |
| utf8proc | Chuẩn hoá Unicode NFC | MIT | — | **Không dùng** (BE-TEXT) | NFC tự viết trên bảng UCD có sẵn trong HarfBuzz (`hb_unicode_decompose/compose/combining_class`) |
| miniaudio 0.11.22 | Thiết bị ra âm thanh preview + đồng hồ phát (BE-7), micro (F-020) | MIT-0 / Public domain (lựa chọn) | Tĩnh (header, biên dịch trong `src/audio/miniaudio_impl.c`) | **Dùng** (BE-7, 2026-12-10) | FetchContent `0.11.22.tar.gz`, SHA-256 `bcb07bfb…6b7cd492f` ghim trong `engine/cmake/AutocutDependencies.cmake`; chỉ dùng API thiết bị mức thấp (tắt decoding/encoding/generation/resource manager/node graph/engine). macOS/iOS cần framework CoreAudio/AudioToolbox (đã thêm vào CMake) |
| Signalsmith Stretch | Co giãn tốc độ giữ cao độ (F-009) | MIT | Tĩnh | Đề xuất | Thay thế: SoundTouch (LGPL-2.1, liên kết động) |
| nlohmann/json 3.12.0 | JSON tài liệu dự án, lệnh | MIT | Header | **Dùng** (BE-3, 2026-12-07) | FetchContent `json.tar.xz`, SHA-256 `42f6e95c…dfff7aa` ghim trong `engine/cmake/AutocutDependencies.cmake`; có thể đổi yyjson (MIT) nếu cần tốc độ |
| xxHash 0.8.3 | Vân tay media; XXH3-128 toàn vẹn từng mục của gói `.acpkg` (ADR-010) | BSD-2-Clause | Tĩnh (header, biên dịch trong `src/package/hash.cpp`) | **Dùng** (BE-11, 2026-12-09) | FetchContent `v0.8.3.tar.gz`, SHA-256 `aae608df…c7f29a80` ghim trong `engine/cmake/AutocutDependencies.cmake`; không dùng CMake của thượng nguồn. Chưa bật bộ chọn AVX2 lúc chạy (`xxh_x86dispatch`) — xem S6 |
| Direct3D 11 / DXGI / d3dcompiler_47 (Windows SDK, thành phần hệ điều hành) | Compositor preview/export Windows, chia sẻ texture với Flutter, biên dịch shader HLSL lúc chạy | Thành phần Windows (không phân phối lại) | Động (DLL hệ thống) | **Dùng** (BE-6, 2026-12-10) | `d3dcompiler_47.dll` có sẵn từ Windows 10; không cần đóng gói |
| Media Foundation (Windows, thành phần HĐH: `mfplat`, `mfuuid`, MFT H.264/HEVC) | Encoder `system` khi export (qua `h264_mf`/`hevc_mf` của FFmpeg), MFT phần mềm H.264 làm dự phòng | Thành phần Windows (không phân phối lại) | Động (HĐH) | **Dùng** (BE-8, 2026-12-10) | HEVC cần codec HEVC của Windows/driver; bản LGPL không kèm x264/OpenH264 |
| zlib-ng 2.2.4 | CRC-32 tăng tốc phần cứng (PCLMUL / ARMv8 CRC) cho mục ZIP64 của gói `.acpkg` (F-073, ADR-010); có thể dùng làm zlib cho FFmpeg | Zlib | Tĩnh (link vào DLL engine; bản iOS tĩnh thì app phải link thêm) | **Dùng** (BE-11, 2026-12-09) | FetchContent `2.2.4.tar.gz`, SHA-256 `a73343c3…fb90f5a3`; API gốc (`ZLIB_COMPAT=OFF`), dò CPU lúc chạy, tắt test/gzFile/cài đặt. Nếu FFmpeg (DevOps) build kèm zlib thì cân nhắc dùng chung một bản |
| libwebp / libjpeg-turbo / libpng | Ảnh (nếu không qua FFmpeg/HĐH) | BSD-3 / IJG+BSD-3+zlib / libpng | Tĩnh | Đề xuất | Chỉ thêm nếu cần |

## 2. Engine — AI

| Thư viện / mô hình | Dùng cho | Giấy phép mã | Giấy phép trọng số | TT | Ghi chú |
|---|---|---|---|---|---|
| whisper.cpp / ggml | ASR (F-036, F-053) | MIT | — | Đề xuất | ADR-004 |
| OpenAI Whisper (small, large-v3-turbo…) | Mô hình ASR | — | MIT | Đề xuất | |
| PhoWhisper (VinAI) | Mô hình ASR tiếng Việt | — | (kiểm chứng) | Đề xuất | Chỉ dùng nếu giấy phép cho phép |
| sherpa-onnx | ASR transducer / speaker embedding / VAD | Apache-2.0 | — | Đề xuất | |
| Mô hình Zipformer tiếng Việt | ASR (phương án C) | — | (kiểm chứng từng mô hình) | Đề xuất | |
| Silero VAD | Phát hiện lời nói | — | MIT | Đề xuất | |
| ONNX Runtime | Suy luận tách nguồn, VAD, speaker | MIT | — | Đề xuất | ADR-005; trên S20 FE Exynos chỉ CPU (XNNPACK) |
| LiteRT (TensorFlow Lite) + GPU delegate | Dự phòng GPU Mali cho tách nguồn trên Android | Apache-2.0 | — | Dự phòng | Chỉ nếu ORT CPU không đạt trên S20 FE (ADR-005) |
| ncnn (Tencent) | Dự phòng Vulkan trên Mali | BSD-3-Clause | — | Dự phòng | Như trên; chọn một trong hai |
| Demucs (htdemucs) | Tách nguồn | MIT | (kiểm chứng) | Đề xuất | |
| Mô hình cinematic separation (thoại/nhạc/hiệu ứng) | Tách 3 thành phần | (kiểm chứng) | (kiểm chứng) | Đề xuất | |
| Mô hình MDX/RoFormer cộng đồng | Tách giọng | (kiểm chứng) | Thường không rõ | **Loại** nếu không có giấy phép rõ | |
| Open-Unmix UMX-L | Tách nguồn | MIT | Phi thương mại (kiểm chứng) | **Loại** nếu NC | |
| wav2vec2 tiếng Việt (một số bản cộng đồng) | Căn mốc CTC | — | Nhiều bản CC-BY-NC | **Loại** nếu NC | |
| ECAPA-TDNN / WeSpeaker / CAM++ | Speaker embedding (v2) | Apache-2.0 | (kiểm chứng) | Đề xuất v2 | ADR-006 |
| YAMNet / PANNs | Phân loại nói/hát/nhạc (v2) | Apache-2.0 / MIT | (kiểm chứng) | Đề xuất v2 | |
| acestep.cpp (`dea01b4`, kèm ggml, yyjson) | Chạy ACE-Step để tạo nhạc nền (F-081) | MIT | — | **Dùng** (Windows, 2026-12-30) | Tự build bằng `scripts/build-acestep.ps1`, chạy thành tiến trình riêng |
| ACE-Step 1.5 GGUF (turbo Q4_K_M, bộ soạn 0.6B Q8_0, VAE BF16) | Mô hình tạo nhạc F-081 | — | MIT | **Dùng** (2026-12-30) | 2,5 GB; SHA-256 ghim trong script |
| Qwen3-Embedding-0.6B Q8_0 | Đọc mô tả nhạc cho ACE-Step | — | Apache-2.0 | **Dùng** (2026-12-30) | 0,8 GB |
| YuE2-3B | Tạo nhạc F-081 trên Mac | Apache-2.0 | CC BY-NC 4.0 kèm quyền thêm cho người làm nội dung | Đề xuất | **Không đóng gói** trong app; công ty dùng thương mại phải xin phép (Q-F081-1) |

> **Mô hình đóng gói sẵn trong app** (ADR-004 §Đóng gói mô hình): mọi trọng số ở bảng trên phải có giấy phép cho phép **phân phối lại** trong gói cài đặt; bản sao giấy phép trọng số đóng gói cùng app và hiện ở màn "Giấy phép". Ghi thêm phiên bản + SHA-256 trọng số khi chuyển TT sang "Dùng".

## 3. Downloader (F-062, tầng Dart)

| Thành phần | Giấy phép | TT | Ghi chú |
|---|---|---|---|
| yt-dlp (binary độc lập) | Unlicense; binary kèm Python (PSF) và phụ thuộc khác (kiểm chứng danh sách) | Đề xuất (desktop) | ADR-007 |
| Deno (runtime JS cho yt-dlp) | MIT | Đề xuất (desktop) | Cần kiểm chứng yêu cầu tại thời điểm S5 |
| youtube_explode_dart | BSD-3-Clause | Đề xuất (mobile) | Có thể cần fork vá nội bộ khi thượng nguồn chậm (ADR-007) — giữ BSD-3, ghi commit |
| connectivity_plus | BSD-3-Clause | Đề xuất | Dev FE xác nhận |
| Play Asset Delivery (Play Core) | Điều khoản Play Core SDK của Google (không phải mã nguồn mở) | Chỉ nếu Android phân phối qua Google Play | Overview §3.8; phương án đề xuất (APK nội bộ) không cần |

## 4. Kiểm thử / công cụ build (không phân phối trong app)

| Công cụ | Giấy phép | Ghi chú |
|---|---|---|
| GoogleTest 1.17.0 | BSD-3-Clause | Unit test engine; tải bằng CMake FetchContent (SHA-256 ghim trong `engine/tests/CMakeLists.txt`), không đóng gói vào app |
| CMake | BSD-3-Clause | |
| ffigen (Dart) | BSD-3-Clause | Sinh bindings |

### Chương trình đi kèm app

| Công cụ | Giấy phép | Ghi chú |
|---|---|---|
| yt-dlp 2026.12.12 (`yt-dlp.exe`, bản đóng gói sẵn) | Mã nguồn Unlicense; bản `.exe` kèm thành phần GPLv3+ nên cả tệp theo GPLv3+ | Tải video từ link (F-062). Chạy như chương trình riêng, không liên kết vào app; chỉ phân phối nội bộ. Không nằm trong git: `scripts/fetch-ytdlp.ps1` tải đúng phiên bản và kiểm SHA-256 |

## 5. Tài nguyên

| Tài nguyên | Giấy phép | TT | Ghi chú |
|---|---|---|---|
| Font chữ trên video đóng gói cùng engine (17 họ, `engine/assets/fonts/<họ>/`, mỗi thư mục kèm `OFL.txt`; nguồn: kho google/fonts thư mục `ofl/`): Anton, **Baloo 2** (mặc định `hl_yellow_v1`, biến thiên wght 400–800, dùng 800), **Be Vietnam Pro** (Regular/Bold/ExtraBold), Dancing Script, **Francois One** (tiêu đề thumbnail, 2026-12-24), Lexend, Lobster, Lora, Merriweather, Montserrat, Nunito, Oswald, Patrick Hand, Paytone One, Playfair Display, Roboto, **Texturina** (biến thiên opsz+wght, mặc định phụ đề `hl_sub_karaoke_v1`: wght 700, opsz 72) | SIL OFL 1.1 | **Dùng** (BE-TEXT, 2026-12-17) | Đủ chữ tiếng Việt (engine kiểm cmap, test `TextFonts.BundledFamiliesAllSupportVietnamese`). Phát hành: thư mục `resources/fonts` cạnh DLL engine (CMake target `ac_resources`, `install(DIRECTORY …)`), giữ nguyên `OFL.txt`; không đổi tên font (điều khoản Reserved Font Name). SHA-256 Baloo2[wght].ttf `d47a6852…abb025c2` |
| Font Be Vietnam Pro (giao diện app) | SIL OFL 1.1 | Đề xuất (Designer DQ-05) | Bản trong engine dùng cho chữ trên video; UI Flutter đóng gói riêng (Dev FE) |
| Font JetBrains Mono | SIL OFL 1.1 | Đề xuất | Timecode |
| Bộ âm thay thế "piu" + ≥ 4 âm khác (F-051 4a) | Tự tạo hoặc CC0 | Chưa có | Ghi nguồn từng file |

## 6. Đã loại (không được dùng)

| Thư viện | Lý do |
|---|---|
| libfdk-aac | nonfree trong FFmpeg |
| Rubber Band | GPL / thương mại |
| FFmpegKit | Ngừng phát triển, binary đã gỡ |
| Bản dựng FFmpeg "full/GPL" có sẵn của bên thứ ba | Không kiểm soát được cờ build (có thể kèm thành phần ngoài danh sách được duyệt); tự build flavor `gpl` thay thế |

> Ghi chú: libx264/libx265 đã chuyển từ "Đã loại" sang mục 1 sau khi chủ dự án đồng ý (2026-12-04) — chỉ hợp lệ khi app **chỉ phân phối nội bộ**; phát hành ra ngoài tổ chức phải xem lại (ADR-009).
