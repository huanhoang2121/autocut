# Kiến trúc tổng thể — Autocut

> Phiên bản: 0.1 (bản nháp thiết kế) · Ngày: 2026-12-04 · Người viết: Dev BE
> Trạng thái: **Đề xuất** — chờ Dev FE, DevOps và PM rà soát. Chưa có dòng code engine nào; mọi con số hiệu năng ở đây là **mục tiêu/ước lượng**, phải kiểm chứng bằng spike (`spikes.md`).
> Tài liệu liên quan: `adr/001`–`adr/009`, `engine-api.md`, `engine/include/autocut_engine.h`, `spikes.md`, `m1-plan.md`, `third-party.md`.
> Sửa đổi r2 (2026-12-04) theo quyết định của chủ dự án: S20 FE là bản **Exynos 990 / Mali-G77 MP11**; mô hình AI **đóng gói sẵn trong app**; export có **tuỳ chọn x264/x265 (GPL, chỉ nội bộ)**; downloader mobile báo **"trình tải lỗi thời"** và sửa bằng bản app mới.

## 1. Nguyên tắc kiến trúc

| # | Nguyên tắc | Hệ quả |
|---|---|---|
| A1 | **Engine là nguồn sự thật của tài liệu dự án** (timeline, vùng, phụ đề, undo/redo, lưu file). FE giữ bản sao chỉ-đọc để vẽ. | Logic khó (dồn clip trên track chính, vùng đi theo clip khi split/trim/đổi tốc độ, phụ đề đi theo clip) viết **một lần** bằng C++, test bằng unit test, chạy giống hệt trên 4 nền tảng → đáp ứng G4/NFR-08 và F-007 mục 6 (preview = export). |
| A2 | **Ranh giới duy nhất FE ↔ BE là API C** (`autocut_engine.h`). Engine không biết Flutter; FE không gọi FFmpeg. | Mọi thứ đi qua FFI: kiểu C thuần, handle mờ, mã lỗi. Phần native nhỏ để gắn texture vào Flutter nằm trong **plugin nền tảng** (thuộc `app/`, FE sở hữu) và chỉ gọi API C. |
| A3 | **Không chặn luồng UI.** Mọi hàm API trả về nhanh (mục tiêu < 2 ms); việc dài là **tác vụ nền** có tiến độ và huỷ được. | Mô hình sự kiện "đánh thức + kéo" (wakeup + poll), xem §6 và `engine-api.md`. |
| A4 | **Engine không truy cập mạng.** | Tải video (F-062), kiểm tra cập nhật làm ở tầng Dart; mô hình AI đóng gói sẵn trong app (không tải). Engine chỉ nhận file cục bộ → không phải kèm TLS/HTTP trong engine, dễ kiểm soát quyền riêng tư (NFR-06). |
| A5 | **Phi phá huỷ** (NFR-07). Engine không bao giờ ghi vào file media gốc; mọi dữ liệu sinh ra nằm trong thư mục dự án hoặc bộ nhớ đệm (cache) tạo lại được. | Cache có thể bị xoá bất kỳ lúc nào mà dự án không hỏng (F-001). |
| A6 | **Zero-copy khi có thể**: giải mã phần cứng → texture GPU → tổng hợp → texture hiển thị Flutter / bộ mã hoá phần cứng, không đi qua CPU. | Lớp "interop" riêng từng nền tảng (ADR-003). CPU chỉ là đường dự phòng. |
| A7 | **Giấy phép kiểm soát được**: FFmpeg hai flavor — `lgpl` và `gpl` (= `lgpl` + x264/x265, chủ dự án đồng ý vì app **chỉ dùng nội bộ**); không nonfree (ADR-002, ADR-009). | Export mặc định dùng bộ mã hoá của hệ điều hành/phần cứng; x264/x265 là tuỳ chọn chất lượng cao. Bản phát hành chứa GPL → **chỉ phân phối trong tổ chức**; phát hành ra ngoài phải xem lại (ADR-009). |
| A8 | **Đo bằng số liệu**: engine có bộ đếm hiệu năng (fps preview, khung rớt, thời gian decode/render/export) đọc được qua API. | Tester và Dev dùng cùng một nguồn số liệu trên thiết bị tham chiếu. |

## 2. Sơ đồ khối tổng thể

```mermaid
flowchart TB
  subgraph APP["Flutter app (Dart) — Dev FE"]
    UI["UI: màn hình, timeline CustomPainter,<br/>panel thuộc tính"]
    ST["State (Riverpod):<br/>bản sao chỉ-đọc của tài liệu,<br/>trạng thái tác vụ"]
    BIND["Dart bindings (ffigen)<br/>+ lớp bọc an toàn bộ nhớ"]
    DL["Downloader (Dart) — F-062<br/>yt-dlp sidecar (desktop) /<br/>youtube_explode_dart"]
    MDL["Mô hình AI đóng gói sẵn (Dart):<br/>định vị file/asset, đăng ký với engine"]
    UI --> ST --> BIND
    DL --> BIND
    MDL --> BIND
  end

  subgraph PLUG["Plugin nền tảng (native, trong app/) — Dev FE"]
    TEX["Đăng ký texture Flutter:<br/>Android SurfaceProducer · Apple FlutterTexture(CVPixelBuffer)<br/>· Windows GPU surface (DXGI shared handle)"]
    RES["Bộ phân giải URI → file descriptor<br/>(content://, security-scoped bookmark)"]
  end

  subgraph ENG["Engine C++17 — Dev BE (engine/)"]
    API["C API (autocut_engine.h)<br/>handle mờ · mã lỗi · hàng đợi sự kiện"]
    DOC["Tài liệu dự án<br/>(model, lệnh, undo/redo,<br/>lưu/đọc JSON, migrate)"]
    TQ["Task queue nền<br/>(ưu tiên, huỷ, tiến độ)"]
    MIO["Media I/O<br/>probe, demux, decode (HW/SW),<br/>chỉ mục keyframe, vân tay file"]
    PB["Playback / preview<br/>đồng hồ audio, lập lịch khung,<br/>tua chính xác"]
    RG["Render graph + GPU<br/>(gfx: Metal / D3D11 / GLES3)<br/>compositor, text, vùng F-064"]
    AG["Audio graph<br/>tách nguồn → âm lượng → vùng tắt tiếng<br/>/âm thay thế → co giãn tốc độ → trộn"]
    EXP["Export<br/>render offscreen → encoder HW → mux MP4"]
    AN["Phân tích tín hiệu<br/>waveform đa mức, biên từ (F-054),<br/>khoảng lặng (F-037)"]
    AI["AI offline<br/>ASR (whisper.cpp/ggml), tách nguồn (ORT),<br/>VAD, speaker (v2)"]
    CACHE["Cache manager<br/>waveform, thumbnail, proxy, index,<br/>ASR, stem — LRU theo hạn mức"]
    API --> DOC
    API --> PB
    API --> TQ
    DOC --> PB
    DOC --> EXP
    TQ --> MIO
    TQ --> AN
    TQ --> AI
    TQ --> EXP
    PB --> MIO
    PB --> RG
    PB --> AG
    EXP --> RG
    EXP --> AG
    AG --> AI
    MIO --> CACHE
    AN --> CACHE
    AI --> CACHE
  end

  FF["FFmpeg (LGPL, dynamic)<br/>libavformat/avcodec/swresample/swscale"]
  OS["API hệ điều hành:<br/>VideoToolbox · MediaCodec · D3D11VA/Media Foundation<br/>Metal · D3D11 · EGL/GLES · CoreAudio/WASAPI/AAudio"]

  BIND <-->|dart:ffi| API
  TEX <-->|API C: gắn output, lấy khung| PB
  RES -.->|callback mở file| MIO
  MIO --> FF
  MIO --> OS
  RG --> OS
  EXP --> FF
  EXP --> OS
  AG --> OS
```

### 2.1 Phân công sở hữu

| Thành phần | Thư mục | Chủ sở hữu | Ghi chú |
|---|---|---|---|
| Engine C++ + API C | `engine/` | Dev BE | Hợp đồng: `engine-api.md` |
| Dart bindings + lớp bọc | `app/lib/engine/` (đề xuất) | Dev FE | Sinh bằng `ffigen` từ header; Dev BE rà soát |
| Plugin nền tảng (texture, URI resolver) | `app/packages/autocut_native/` (đề xuất) | Dev FE | Dev BE cung cấp mã mẫu interop trong spike S2 |
| Downloader F-062 (Dart) | `packages/autocut_downloader/` (đề xuất, gốc repo) | Dev BE (đề xuất) | Cần PM chốt vị trí/chủ sở hữu — xem ADR-007 |
| Mô hình AI đóng gói sẵn (định vị, đăng ký) | `app/` (+ đóng gói: DevOps) | Dev FE | Engine cung cấp `ac_model_verify` + manifest; mô hình không tải về (ADR-004 §Đóng gói mô hình) |
| Build FFmpeg, engine, ký app, CI | `.github/`, `docs/05-devops/` | DevOps | Theo ADR-002, ADR-009 |

## 3. Các module engine

Cấu trúc thư mục đề xuất:

```
engine/
  include/autocut_engine.h      API C công khai (duy nhất)
  src/
    api/        Lớp vỏ C: bảng handle, bắt mọi exception, ánh xạ mã lỗi, hàng đợi sự kiện
    core/       Thời gian (flicks), ID, log, thread pool, task queue, cancel token, cấu hình
    model/      Tài liệu dự án: kiểu dữ liệu bất biến, lệnh sửa, giao dịch, undo/redo, JSON, migrate
    media/      Probe, demux, decode (SW + HW), chỉ mục keyframe, vân tay file, file resolver
    analysis/   Waveform đa mức, năng lượng/biên từ, phát hiện khoảng lặng (hàm thuần, test kỹ)
    audio/      Audio graph, trộn, co giãn tốc độ giữ cao độ, âm thay thế, limiter, thiết bị ra
    gfx/        Lớp trừu tượng GPU mỏng + backend Metal / D3D11 / GLES3 (ADR-003)
    render/     Render graph: compositor lớp, transform/crop, vùng F-064, nền, text (HarfBuzz/FreeType)
    platform/   Interop từng nền tảng: import khung HW-decode, output Flutter texture, prevent-copy
    playback/   Bộ điều khiển preview: đồng hồ, lập lịch decode/render, scrub, thống kê
    export/     Pipeline export, encoder (HW/OS), muxer, xuất theo đoạn, ước tính dung lượng
    ai/         ASR, VAD, tách nguồn, (v2) speaker embedding; bọc runtime ggml/ONNX Runtime
    cache/      Cache manager: khoá theo vân tay media, LRU, hạn mức, ghi nguyên tử
  tests/
    unit/       GoogleTest: model, lệnh, undo, thời gian, waveform, biên từ, JSON migrate
    fixtures/   Video/âm thanh mẫu nhỏ (vài giây) — đã có ngoại lệ trong .gitignore
  third_party/  Mã nguồn bên thứ ba vendored (header-only) + script lấy prebuilt
  CMakeLists.txt
```

### 3.1 Core: thời gian, ID, luồng

- **Thời gian**: số nguyên `int64` theo đơn vị **flick** (1/705 600 000 giây). Flick chia hết cho mọi tốc độ khung phổ biến (24, 25, 30, 48, 50, 60, 120 và 23,976/29,97/59,94) và tần số mẫu 44,1/48 kHz → không trôi sai số khi cộng dồn, khớp yêu cầu "chính xác tới khung" (F-005) và mép vùng 10 ms (F-051). Khoảng biểu diễn ±414 năm.
- **Tốc độ clip** lưu dạng phân số `{num, den}` (ví dụ 2x = 20/10, 0,5x = 5/10) để ánh xạ thời gian timeline ↔ nguồn chính xác, làm tròn tới khung theo quy tắc F-009.
- **ID đối tượng**: chuỗi ngắn ổn định (ví dụ `c_7f3a…`), không đổi qua lưu/mở; FE dùng làm khoá.
- **Luồng**:

| Luồng | Việc | Ghi chú |
|---|---|---|
| Luồng gọi API (UI isolate của Dart) | Lệnh sửa tài liệu (trong bộ nhớ, nhanh), đọc trạng thái | Không I/O, không chờ GPU |
| Playback controller (1) | Đồng hồ, lập lịch khung, điều phối decode | |
| Render thread (1 mỗi preview + 1 cho export) | Sở hữu context GPU | Context GPU không chia sẻ giữa luồng |
| Audio callback (thiết bị) | Kéo mẫu từ bộ đệm vòng đã trộn sẵn | Không cấp phát, không khoá |
| Audio mixer (1) | Chạy audio graph, đổ vào bộ đệm vòng | |
| Decoder workers (N) | Demux/decode từng nguồn đang dùng | Giới hạn theo nền tảng |
| Task pool (M) | Probe, waveform, thumbnail, ASR, tách nguồn, export, lưu | Ưu tiên: tương tác > người dùng chờ > nền |
| Autosave (1) | Ghi snapshot bất biến xuống đĩa | |

### 3.2 Model: tài liệu dự án, lệnh, undo/redo

- Cây đối tượng: `Project → Track (main | overlay | audio | text | subtitle) → Item (VideoClip | ImageClip | AudioClip | TextItem | SubtitleSegment)`; `VideoClip/AudioClip → {MuteRegion[], StemRegion[], RegionLayout(F-064), Effects[]}`; `Project → MediaPool → MediaRef`.
- **Bất biến + chia sẻ cấu trúc** (persistent/copy-on-write với `std::shared_ptr<const T>`): mỗi lệnh tạo phiên bản mới của các nút bị sửa, phần còn lại dùng chung. Hệ quả:
  - Undo/redo = giữ danh sách các phiên bản gốc (root) → 100+ bước (F-006) tốn ít RAM.
  - Export và autosave lấy **snapshot** tức thì (một con trỏ), người dùng sửa tiếp không ảnh hưởng (F-006 trường hợp biên, F-023).
  - Preview đọc snapshot mới nhất không cần khoá dài.
- **Lệnh** (command) gửi qua API dưới dạng JSON có schema (xem `engine-api.md` §6). Mỗi lệnh đã xác thực → áp dụng → phát sự kiện `PROJECT_CHANGED` kèm revision và danh sách ID bị đổi.
- **Giao dịch**: `begin/commit` gom nhiều lệnh thành **1 bước undo** (thao tác hàng loạt F-006 mục 6; kéo liên tục F-006 mục 5: trong lúc kéo các lệnh trong giao dịch thay thế lẫn nhau, preview cập nhật theo, thả tay mới commit).
- Quy tắc nghiệp vụ nằm trong model (dễ test): track chính không có khoảng trống, clip tối thiểu 0,1 s, vùng tắt tiếng gắn **thời gian nguồn** và đi theo clip khi split/trim/tốc độ/tách audio, gộp vùng chồng, phụ đề tự động gắn nguồn, phụ đề tay gắn timeline…

### 3.3 Media I/O

- **Probe**: định dạng, luồng, codec, độ phân giải, góc xoay (metadata), fps (phát hiện VFR), kênh/tần số audio, DRM, thời lượng; trả JSON. Lỗi phân loại thành mã: `UNSUPPORTED_FORMAT`, `CORRUPT_FILE`, `DRM_PROTECTED` (F-002 mục 5).
- **Vân tay media** (fingerprint): băm nhanh (xxHash3) của kích thước + 1 MiB đầu + 1 MiB cuối + thời lượng → khoá cache và kiểm tra relink (F-001 mục 6). Không băm cả file (file 4 giờ hàng chục GB).
- **Decode**: FFmpeg + hwaccel (VideoToolbox / MediaCodec / D3D11VA), dự phòng phần mềm (ADR-002). Mỗi clip đang phát có một "phiên giải mã" với hàng đợi khung trước (lookahead); giới hạn số phiên phần cứng đồng thời theo nền tảng (mobile có giới hạn số instance decoder).
- **Chỉ mục keyframe**: với MKV/FLV dài (F-002 nguồn 4 giờ), dựng chỉ mục keyframe ở nền bằng cách quét gói (không decode) và lưu cache → tua "nhảy 05:00 → 03:30:00 ≤ 1 s" (F-007) không phụ thuộc chỉ mục có sẵn trong file (FLV từ phần mềm ghi hình thường thiếu). Trong lúc chưa có chỉ mục, dùng tua của demuxer (chậm hơn).
- **Ảnh**: JPG/PNG/WebP qua FFmpeg; HEIC qua API hệ điều hành khi có (ImageIO, Android ImageDecoder, WIC) — xác minh trong spike S1. Xoay theo EXIF.
- **File resolver**: đường dẫn trong dự án có thể là đường dẫn file hoặc URI nền tảng (`content://` Android, bookmark iOS). Engine gọi callback của plugin để lấy file descriptor; FFmpeg đọc qua `AVIOContext` tuỳ biến (xem `engine-api.md` §4.3).

### 3.4 Playback / preview

- Đồng hồ chủ là **đồng hồ audio** (thiết bị đang phát); hình bám theo audio → lệch hình–tiếng ≤ 40 ms (F-007). Khi không có audio, dùng đồng hồ hệ thống.
- Mỗi tick khung (theo fps dự án): xác định các lớp hiển thị tại thời điểm t (snapshot tài liệu), lấy khung đã decode khớp thời gian nguồn của từng clip, render graph tổng hợp, trình chiếu ra output.
- **Scrub**: khi kéo, hiển thị khung gần nhất có sẵn (keyframe/khung trong cache) ngay, rồi decode chính xác khi dừng kéo (F-007: ≤ 200 ms sau khi ngừng kéo). Có cache khung đã decode (LRU theo bộ nhớ GPU).
- **Tự giảm chất lượng** khi không kịp: giảm độ phân giải render preview (1/2, 1/4) và/hoặc dùng proxy, ưu tiên audio liên tục (F-007 mục 2). Export không bị ảnh hưởng.
- **Proxy** (tuỳ chọn, Q-F007-3): bản nhẹ (ví dụ 540p H.264 GOP ngắn) cho nguồn 1440p60/4K trên mobile — tạo bằng task nền, lưu cache.

### 3.5 Render GPU

Chi tiết ở ADR-003. Tóm tắt: lớp `gfx` mỏng (Metal trên macOS/iOS, D3D11 trên Windows, OpenGL ES 3.0 trên Android), shader viết một lần và biên dịch chéo; module `platform/interop` nhập khung giải mã phần cứng thành texture (zero-copy) và xuất ra texture Flutter. Render graph cùng một mã cho preview và export → kết quả giống nhau (F-007 mục 6, F-013 mục 7 sai lệch ≤ 2 px).

Text/phụ đề do **engine** vẽ (HarfBuzz + FreeType → atlas glyph → GPU), không do Flutter, để preview = export trên mọi nền tảng và đúng dấu tiếng Việt (NFC).

### 3.6 Audio graph

Thứ tự xử lý của **một clip** theo đặc tả (F-014, F-051 "Quy tắc nghiệp vụ"), cụ thể hoá cho miền thời gian:

```mermaid
flowchart LR
  SRC["Decode audio nguồn<br/>→ float32 48 kHz stereo<br/>(miền thời gian NGUỒN)"]
  SEP{"Có kết quả tách nguồn<br/>cho đoạn này?"}
  STEM["3 thành phần: Giọng / Nhạc / Còn lại<br/>(đọc cache stem)"]
  MIXIN["Âm gốc (1 thành phần)"]
  G56["Mức từng thành phần<br/>(F-056: Bỏ nhạc…)"]
  REG["Vùng tắt tiếng / vùng nhạc<br/>(F-051/F-055): đường bao gain<br/>theo phạm vi Chỉ giọng / Toàn bộ,<br/>fade mép 10 ms"]
  VOL["Âm lượng clip (F-014)<br/>+ tắt tiếng clip"]
  STR["Co giãn tốc độ (F-009)<br/>giữ cao độ 0,5x–2x<br/>→ miền thời gian TIMELINE"]
  REP["Chèn âm thay thế 'piu' (F-051 4a)<br/>theo khe âm tiết — không đổi cao độ"]
  FADE["Fade clip (F-021)"]
  BUS["Bus track → Master<br/>limiter chống vỡ tiếng (F-014: 200%)"]
  OUT["Thiết bị ra (preview)<br/>hoặc encoder AAC (export)"]
  SRC --> SEP
  SEP -- có --> STEM --> G56 --> REG
  SEP -- không --> MIXIN --> REG
  REG --> VOL --> STR --> REP --> FADE --> BUS --> OUT
```

- Vùng tắt tiếng xử lý ở **miền thời gian nguồn** (trước co giãn) nên tự đi theo clip khi đổi tốc độ (F-051 mục 7); âm thay thế chèn **sau** co giãn nên không đổi cao độ/tốc độ (F-051 4a).
- Phạm vi "Chỉ giọng" khi chưa có stem: dùng tạm "Toàn bộ âm clip" và phát sự kiện yêu cầu tách nền cho đoạn vùng ± 2 s (F-051 4b).
- Co giãn tốc độ giữ cao độ: Signalsmith Stretch (MIT) hoặc SoundTouch (LGPL) — **không dùng Rubber Band** (GPL/thương mại). Chọn sau spike nghe thử.
- Thiết bị ra: miniaudio (MIT-0/public domain) — WASAPI / CoreAudio / AAudio (OpenSL ES dự phòng).
- Preview và export dùng **cùng một audio graph** (chỉ khác đích ra) → "kết quả nghe trong preview trùng export" (F-051 mục 10).

### 3.7 Export

- Lấy snapshot tài liệu lúc bắt đầu → render offscreen theo fps xuất (khung hằng số, lặp/bỏ khung theo F-023 mục 7) → bộ mã hoá → mux MP4 (`faststart`) bằng libavformat. Audio: AAC-LC 48 kHz stereo (bộ mã hoá `aac` của FFmpeg; trên Apple có thể dùng AudioToolbox).
- **Chọn bộ mã hoá** (tham số `encoder` trong cài đặt export — `engine-api.md` §7.2):
  - `system` (**mặc định**): bộ mã hoá H.264/HEVC **phần cứng/hệ điều hành** (VideoToolbox, MediaCodec, Media Foundation/QSV/NVENC/AMF), zero-copy từ texture GPU, đạt chỉ tiêu F-023.
  - `x264` / `x265`: phần mềm, chất lượng cao hơn ở cùng bitrate, chậm hơn; cần đọc khung GPU → CPU (pass RGB→NV12 trên GPU rồi readback). Chỉ có trong flavor FFmpeg `gpl`; x265 chỉ desktop ở MVP (ADR-002 §1.3–1.4). Có trong build hay không → `ac_engine_get_capabilities`.
  - `encoderPreset` (`fast` / `balanced` / `best`) đánh đổi tốc độ ↔ chất lượng; `quality` (`low` / `recommended` / `high`) chọn bitrate (system) hoặc CRF + trần VBV (x264/x265).
- Dự phòng khi encoder hệ điều hành lỗi: x264 (flavor `gpl`) hoặc OpenH264 (flavor `lgpl`); kết quả export ghi encoder thực dùng.
- Ghi ra file tạm cùng thư mục đích → đổi tên khi xong; huỷ ≤ 2 s và xoá file dở (F-023 mục 4).
- **Xuất theo đoạn + hàng đợi job bền vững** (**ADR-011**, chốt 2026-12-05; số liệu chờ spike S7): mỗi lần xuất là một job (1..N item, mỗi item một file), checkpoint theo đoạn ~10 s GOP đóng rồi ghép (không mã hoá lại); sống qua kill/crash, mất ≤ 1 đoạn. Rời app khi đang xuất (chốt 2026-12-05): **iPhone (mọi iOS 15+) không xuất ngầm** — `beginBackgroundTask` chỉ để chốt checkpoint, tạm dừng, thông báo cục bộ, quay lại tự chạy tiếp, trong lúc xuất tắt tự khoá màn hình; Android chạy tiếp bằng foreground service `mediaProcessing`/`dataSync`; desktop chạy tiếp. Không có đường render CPU. API: `engine-api.md` §16.
- Ước tính dung lượng: bitrate mục tiêu × thời lượng + audio (F-023 sai số ±30%); khả năng thiết bị (độ phân giải/fps tối đa) lấy từ `ac_engine_get_capabilities`.

### 3.8 AI offline

| Năng lực | Công nghệ đề xuất | ADR |
|---|---|---|
| Nhận dạng tiếng Việt có mốc từng từ | whisper.cpp (ggml) + VAD; phương án song song: sherpa-onnx transducer | ADR-004 |
| Tách nguồn (giọng / nhạc / còn lại) | Mô hình kiểu Demucs/band-split qua ONNX Runtime; xử lý theo vùng | ADR-005 |
| Hồ sơ giọng, nói/hát (v2) | Speaker embedding (ECAPA/ResNet) + bộ phân loại âm thanh, qua ONNX Runtime | ADR-006 |
| Biên từ theo năng lượng, khoảng lặng | DSP thuần, không mô hình | ADR-008 |

- Chỉ chạy **một tác vụ AI nặng** tại một thời điểm (RAM mobile); tác vụ AI ưu tiên thấp hơn preview.
- Mô hình là file riêng (không biên dịch vào binary) nhưng **đóng gói sẵn trong gói cài đặt app** (quyết định chủ dự án) — không máy chủ tải mô hình, không tải lần đầu. Có **manifest** sinh lúc build (tên, phiên bản, kích thước, SHA-256, yêu cầu RAM, nền tảng). Dart/plugin định vị file (Android: asset không nén → fd + offset) và gọi `ac_model_verify`; engine kiểm nhanh, nạp bằng mmap (ADR-004 §Đóng gói mô hình).
- **Cập nhật mô hình = phát hành bản app mới.**
- **Bộ mô hình theo nền tảng** (sửa 2026-12-07 theo ưu tiên nền tảng Đã chốt 2026-12-05 và phạm vi Android Đã chốt 2026-12-07): **desktop** (chất lượng ưu tiên) và **iOS** — mô hình mobile **chọn theo iPhone 15 Pro Max** (A17 Pro, Core ML/ANE + Metal): lấy mô hình chất lượng tốt nhất đạt chỉ tiêu mobile và ngân sách RAM trên máy này (ví dụ large-v3-turbo Q5 + encoder Core ML nếu đạt, nếu không thì small/transducer; tách nguồn 2 stem, 3 stem chỉ khi đạt chỉ tiêu mobile). **S20 FE Exynos 990 là thiết bị phụ**: chỉ đo ghi nhận, không quyết định mô hình. **Android bản đầu** (M1 + M2 + gói F-073) **không đóng gói mô hình ASR** và không có F-056; khi mở AI cho Android sẽ chọn bộ riêng nhỏ nhất đạt trên S20 FE chạy CPU (GPU Mali kém hỗ trợ trong ggml/ORT, NNAPI kém ổn định và bị khai tử) — ADR-004/005 (r3).

#### Ước tính dung lượng cài đặt (thô, chốt sau S1/S3/S4/S5)

| Thành phần | Windows | macOS | iOS | Android (arm64-v8a) |
|---|---|---|---|---|
| App Flutter + engine + FFmpeg `gpl` (x264/x265) + ONNX Runtime + whisper.cpp | ~100–180 MB | ~120–220 MB (universal arm64+x86_64 nhân đôi phần native) | ~60–120 MB | ~50–100 MB |
| Downloader | yt-dlp + Deno ~100–150 MB | yt-dlp + Deno ~100–150 MB | (Dart, không đáng kể) | (Dart, không đáng kể) |
| Mô hình ASR + VAD | ~0,2–0,6 GB (+ encoder OpenVINO nếu S3 chọn) | ~0,2–0,6 GB (+ encoder CoreML nếu chọn) | ~0,1–0,8 GB (turbo + encoder Core ML nếu iPhone 15 Pro Max đạt; small ~0,1–0,3 GB) | **0 ở bản đầu** (chưa có ASR); sau này ~0,1–0,2 GB |
| Mô hình tách nguồn | ~0,1–0,25 GB | ~0,1–0,25 GB | ~0,02–0,15 GB | 0–0,08 GB (chỉ khi "Chỉ giọng" thuộc phạm vi Android) |
| **Tổng ước tính** | **~0,5–1,2 GB** | **~0,5–1,3 GB** | **~0,2–1,1 GB** | **~0,05–0,2 GB** (bản đầu) |

Ghi chú: số mô hình lấy từ kích thước công bố xấp xỉ (README whisper.cpp, kích thước Demucs) — chưa đo; mô hình lượng tử hầu như không nén thêm được nên dung lượng tải ≈ dung lượng cài. Mỗi bản app mới tải lại cả mô hình (trừ khi kênh phân phối hỗ trợ cập nhật vi sai).

#### Đóng gói Android (phân phối nội bộ)

| Cách | Khi nào dùng | Ghi chú |
|---|---|---|
| **APK đơn, chỉ `arm64-v8a`, mô hình trong `assets/` không nén** (đề xuất) | Cài trực tiếp/MDM/Firebase App Distribution dạng APK — phân phối nội bộ ngoài Google Play | Không có giới hạn kích thước base 200 MB của Play; engine mmap asset qua fd + offset, **không sao chép** ra bộ nhớ trong; APK ~0,2–0,4 GB. Kiểm giới hạn dung lượng của kênh phân phối cụ thể (DevOps) |
| AAB + **Play Asset Delivery, install-time asset pack** | Nếu phân phối qua Google Play (internal testing / internal app sharing) | Base module ≤ 200 MB (giới hạn Play) → mô hình vào install-time asset pack, vẫn cài cùng app (đúng "đóng gói sẵn"); truy cập qua `AssetManager` như cách trên → engine không đổi. Thêm phụ thuộc Play Core/Play Asset Delivery (điều khoản Google, không phải mã nguồn mở) |
| OBB (APK expansion) | **Không đề xuất** | Cơ chế cũ, chỉ cho APK trên Play, không dùng với AAB; ngoài Play không cần |
| ABI split | Luôn | Bản phát hành chỉ `arm64-v8a` (S20 FE, máy Android 9+ của team); `x86_64` chỉ cho emulator trong bản dev |

iOS: mô hình trong app bundle (`.mlmodelc` biên dịch sẵn nếu dùng CoreML); kênh phân phối (ad-hoc/Enterprise/TestFlight) do DevOps/PM chốt — TestFlight ảnh hưởng lựa chọn flavor FFmpeg (ADR-002 §1.4). Windows/macOS: mô hình trong thư mục cài/`Resources`.
- Kết quả AI lưu cache theo khoá `(vân tay media, đoạn nguồn, mô hình + phiên bản, tham số)` → không chạy lại (F-036 mục 1, F-053 mục 2).

### 3.9 Task queue chạy nền

- Mỗi tác vụ có `task_id` (uint64), loại, mức ưu tiên, `CancelToken`, tiến độ (0–1, ETA), kết quả JSON hoặc mã lỗi.
- Ba mức ưu tiên: **tương tác** (thumbnail/waveform vùng đang nhìn, biên từ F-054 ≤ 300 ms) > **người dùng chờ** (import, export, ASR, tách nguồn do người dùng bấm) > **nền** (chỉ mục keyframe, waveform phần còn lại, proxy, tách tự động cho vùng).
- Huỷ hợp tác: mọi vòng lặp dài kiểm tra token tối thiểu mỗi ~100 ms; export/ASR huỷ ≤ 2 s (F-023, F-062). Huỷ xong dọn file tạm, không để rò rỉ (RAII).
- Tạm dừng/tiếp tục (mobile chuyển nền): FE báo `ac_engine_set_app_state(BACKGROUND)` → engine dừng render/encode GPU, tạm dừng tác vụ AI và job xuất ở điểm kiểm tra. Có grant của HĐH (chỉ Android FGS) → `BACKGROUND_GRANTED`: job xuất chạy tiếp trên đường GPU/MediaCodec bình thường (ADR-011). iOS luôn `BACKGROUND` khi rời app.
- Tiến độ gửi qua hàng đợi sự kiện, gộp (throttle) tối đa ~10 lần/giây mỗi tác vụ.

## 4. Luồng dữ liệu

### 4.1 Preview (phát)

```mermaid
sequenceDiagram
  autonumber
  participant FE as Flutter UI (Dart)
  participant API as Engine C API
  participant PB as Playback controller
  participant DEC as Decoder workers (HW)
  participant RG as Render thread (GPU)
  participant AU as Audio mixer + device
  participant PL as Plugin texture (native)
  participant FL as Flutter compositor

  FE->>API: ac_preview_play(preview)
  API->>PB: start (snapshot rev N)
  PB->>DEC: mở/tìm phiên giải mã cho clip tại t
  PB->>AU: bắt đầu trộn từ t
  loop mỗi khung (fps dự án)
    AU-->>PB: đồng hồ audio = t
    DEC-->>PB: khung HW (CVPixelBuffer / D3D11 tex / AHardwareBuffer)
    PB->>RG: render(t, layers)
    RG->>RG: import zero-copy → compositor → text
    RG->>PL: khung sẵn sàng (callback native)
    PL->>FL: markFrameAvailable / textureFrameAvailable
    FL->>PL: lấy khung (pull) hoặc đã có trên Surface (Android)
  end
  FE->>API: ac_preview_get_position() (mỗi vsync, gọi leaf)
  FE->>API: ac_preview_pause()
```

Điểm chính: **khung hình không đi qua Dart**. Dart chỉ đọc vị trí playhead (hàm leaf rẻ) và nhận sự kiện trạng thái.

### 4.2 Sửa timeline

```mermaid
sequenceDiagram
  participant FE as Flutter (Riverpod)
  participant API as Engine C API
  participant DOC as Document model
  participant PB as Preview
  participant AS as Autosave
  FE->>API: ac_project_begin_transaction("Kéo clip")
  loop trong lúc kéo
    FE->>API: ac_project_execute({"cmd":"clip.move",...})
    API->>DOC: áp dụng tạm (thay lệnh trước trong giao dịch)
    DOC-->>PB: snapshot mới → render lại khung tại playhead
  end
  FE->>API: ac_project_commit_transaction()
  DOC-->>API: sự kiện PROJECT_CHANGED {rev, changed_ids}
  API-->>FE: wakeup → poll → đọc đối tượng đổi (JSON)
  DOC-->>AS: đánh dấu bẩn → ghi sau ≤ 1–2 s (≤ 5 s theo F-001)
```

### 4.3 Export

```mermaid
flowchart LR
  SNAP["Snapshot tài liệu<br/>(bất biến)"] --> VT["Video timeline<br/>khung hằng số theo fps xuất"]
  VT --> DEC2["Decode nguồn<br/>(HW, phiên riêng)"] --> RG2["Render graph offscreen<br/>(cùng mã preview)"]
  RG2 --> ENC["Encoder: system (HW/OS, zero-copy)<br/>hoặc x264/x265 (readback NV12 → CPU)"]
  SNAP --> AT["Audio graph<br/>(cùng mã preview)"] --> AAC["Encoder AAC 48 kHz"]
  ENC --> MUX["Mux MP4 (libavformat)<br/>file tạm → đổi tên"]
  AAC --> MUX
  MUX --> DONE["Sự kiện TASK_COMPLETED<br/>{path, size, duration}"]
```

- Export chạy không đồng bộ với thời gian thực (nhanh nhất có thể), có backpressure giữa decode ↔ render ↔ encode.
- Chỉ một export tại một thời điểm (F-023).

### 4.4 Tác vụ AI (ví dụ quét từ cấm F-053)

```mermaid
sequenceDiagram
  participant FE as Flutter
  participant API as Engine
  participant TQ as Task queue
  participant C as Cache
  participant ASR as ASR runtime
  FE->>API: ac_asr_start(project, scope)
  API->>TQ: tạo task (ưu tiên "người dùng chờ")
  TQ->>C: tra cache (vân tay, đoạn, mô hình)
  alt đã có
    C-->>TQ: transcript có mốc từ
  else chưa có
    TQ->>ASR: VAD → nhận dạng từng đoạn → mốc từ → tinh chỉnh biên (ADR-008)
    ASR-->>TQ: tiến độ
    TQ->>C: ghi transcript
  end
  TQ-->>API: TASK_COMPLETED {transcript_ref}
  FE->>API: ac_profanity_match(transcript, wordlist) → chỗ khớp
  FE->>API: execute region.add_batch (1 bước undo)
```

## 5. Định dạng file dự án

### 5.1 Bố cục trên đĩa

```
<AppData>/Autocut/projects/<project-uuid>/
  project.acproj          Tài liệu chính (JSON UTF-8) — ghi nguyên tử
  project.acproj.prev     Bản hợp lệ trước đó (khôi phục khi file chính hỏng)
  summary.json            Tóm tắt nhỏ cho màn danh sách (tên, thời lượng, tỉ lệ, sửa cuối)
  thumbnail.jpg           Ảnh đại diện (khung đầu timeline)
  .lock                   Khoá mở dự án (chặn mở 2 cửa sổ trên desktop — F-001)
  history/                (tuỳ chọn, sau MVP) bản lưu theo thời gian
```

- `<AppData>`: Windows `%LOCALAPPDATA%\Autocut`, macOS `~/Library/Application Support/Autocut`, iOS `Application Support/` trong container, Android `filesDir` của app. FE truyền đường dẫn gốc khi tạo engine.
- **Ghi nguyên tử**: ghi `project.acproj.tmp` → `fsync` → đổi tên `project.acproj` → `project.acproj.prev` → đổi tên `.tmp` → `project.acproj`. File hỏng (ghi dở/mất điện) → mở `.prev` (F-001 trường hợp biên). Đĩa đầy → giữ nguyên bản cũ, báo `AC_ERR_DISK_FULL`, thử lại ở thay đổi sau.
- Màn danh sách 200 dự án (≤ 2 s) chỉ đọc `summary.json` + `thumbnail.jpg`, không mở tài liệu chính.

### 5.2 Nội dung (rút gọn)

```json
{
  "format": "autocut.project",
  "formatVersion": 1,
  "minReaderVersion": 1,
  "writer": { "app": "0.1.0", "engine": "0.1.0" },
  "id": "p_6c1e…",
  "name": "Dự án 04-12-2026 10:30",
  "settings": { "aspect": "9:16", "canvas": [1080, 1920], "fps": { "num": 30, "den": 1 }, "background": { "type": "color", "color": "#000000", "rgba": "#000000FF" } },
  "timebase": "flicks",
  "media": [
    {
      "id": "m_01",
      "kind": "video",
      "locator": {
        "relative": "../../Videos/stream-2026-12-01.mkv",
        "absolute": "D:/Videos/stream-2026-12-01.mkv",
        "platformRef": null
      },
      "fingerprint": "xxh3:9f2c…",
      "probe": { "durationFl": 0, "width": 1920, "height": 1080, "rotation": 0, "fps": { "num": 60, "den": 1 }, "vfr": false, "audio": { "channels": 2, "rate": 48000 } }
    }
  ],
  "tracks": [
    { "id": "t_main", "type": "main", "items": [
      { "id": "c_01", "type": "video", "mediaId": "m_01", "startFl": 0, "srcInFl": 0, "srcOutFl": 0,
        "speed": { "num": 10, "den": 10, "keepPitch": true },
        "transform": { "fit": "fit", "x": 0.0, "y": 0.0, "scale": 1.0, "rotationDeg": 0, "flipH": false, "flipV": false, "crop": null },
        "audio": { "volume": 1.0, "muted": false, "detached": false },
        "muteRegions": [], "layout": null }
    ] }
  ],
  "ui": { "playheadFl": 0, "timelineZoom": 1.0 }
}
```

Quy ước:
- Mọi thời gian là `int64` flick, tên trường có hậu tố `Fl`. (JSON số nguyên tới 2^53 an toàn trong Dart/JS = ~148 tiếng — đủ; engine đọc/ghi int64 đầy đủ.)
- Vị trí/kích thước biến đổi lưu **tương đối theo canvas** (F-013 "vị trí lưu dạng tương đối", F-003 đổi tỉ lệ giữa chừng); vùng F-064 lưu theo % khung nguồn.
- `ui` (playhead, zoom) lưu cùng dự án nhưng **không** vào lịch sử undo (F-006).
- Lịch sử undo **không** lưu vào file (đề xuất MVP Q-F001-1).

### 5.3 Định vị media (relink)

Thứ tự phân giải khi mở dự án:
1. `platformRef` — tham chiếu nền tảng: Android URI `content://` có quyền lâu dài (persistable permission); iOS bookmark/định danh PHAsset hoặc bản sao trong container của app; macOS/Windows để trống.
2. `relative` — tương đối so với thư mục **chứa file dự án** (giúp khi di chuyển cả thư mục dự án + media, và gói dự án Q-F001-2 sau này).
3. `absolute`.
4. Không thấy → trạng thái **thiếu file**; người dùng chỉ định file mới → engine kiểm vân tay/thời lượng (sai lệch ≤ 0,1 s theo F-001) → khôi phục giữ điểm cắt.

> Lưu ý mobile: trên iOS file chọn từ thư viện ảnh thường là bản tạm. Đề xuất: lưu định danh PHAsset + khi cần thì xuất bản sao vào `Application Support/Autocut/media/` (chiếm dung lượng). Chốt trong spike S2 cùng Dev FE.

### 5.4 Phiên bản & migrate

- `formatVersion` tăng khi đổi cấu trúc. Engine có chuỗi hàm migrate `v1→v2→…` thuần (JSON → JSON), có unit test với file mẫu của mọi phiên bản cũ (`engine/tests/fixtures/projects/v1/…`).
- Mở file có `minReaderVersion` > phiên bản engine hỗ trợ → `AC_ERR_VERSION_TOO_NEW`, không mở (F-001: "thông báo cần cập nhật app").
- Trường không biết (do bản mới thêm, nhưng `minReaderVersion` vẫn cho đọc) được **giữ nguyên** khi ghi lại (round-trip), tránh mất dữ liệu.
- Migrate lần đầu giữ bản gốc `project.acproj.v<N>.bak`.

## 6. Mô hình sự kiện & tác vụ qua FFI (tóm tắt)

- Engine giữ **hàng đợi sự kiện** nội bộ. Khi có sự kiện mới, engine gọi **wakeup callback** (một lần cho mỗi lô, từ luồng bất kỳ). Phía Dart đăng ký callback này bằng `NativeCallable.listener` → callback chạy bất đồng bộ trên isolate UI → Dart gọi `ac_engine_poll_event` lặp tới khi rỗng.
- Lý do: không có con trỏ treo (dữ liệu sự kiện do engine cấp phát và chỉ giải phóng khi Dart gọi `ac_event_dispose`), không gọi ngược vào Dart từ luồng lạ, Dart tự gộp/giảm tần suất cập nhật UI.
- Khung hình preview **không** đi theo kênh này (đi thẳng native → texture Flutter). Vị trí playhead đọc bằng hàm leaf `ac_preview_get_position`.

Chi tiết: `engine-api.md`.

## 7. Thư mục cache

```
<CacheRoot>/Autocut/            (Windows %LOCALAPPDATA%\Autocut\Cache, macOS ~/Library/Caches/Autocut,
                                 iOS Library/Caches, Android cacheDir — HĐH có thể dọn)
  media/<fingerprint>/
    index.bin            Chỉ mục keyframe (MKV/FLV dài)
    waveform.acwf        Waveform đa mức, chia ô (tile) — ADR-008
    thumbs/<w>x<h>_<rgba|bgra>/{k|a}<flicks>.thz   Ảnh thu nhỏ (deflate; BE-5)
    proxy/<preset>.mp4   Proxy (tuỳ chọn)
  asr/<fingerprint>/<model-id>/<range-hash>.json      Transcript có mốc từ (F-036/F-053/F-065)
  stems/<fingerprint>/<model-id>/<range-hash>.flac    Thành phần đã tách (F-056, F-051 4b)
  tmp/                   File tạm của tác vụ (dọn khi khởi động)
  cache-index.db         (tuỳ chọn) chỉ mục LRU: kích thước, lần dùng cuối
```

- **Khoá theo vân tay media** (không theo dự án) → 5 dự án highlight cắt từ cùng một nguồn 3 giờ dùng chung waveform/chỉ mục/proxy/transcript (kịch bản P2 "highlight hàng loạt").
- **Stem**: lưu K−1 thành phần dạng FLAC 16-bit, thành phần cuối = âm gốc − tổng các thành phần đã lưu (tiết kiệm ~1/3 dung lượng, ghép lại khớp tuyệt đối). Chỉ lưu đoạn đã xử lý (phần đang dùng ± 2 s), không lưu cả nguồn.
- **Hạn mức** (đề xuất, chỉnh được trong cài đặt): desktop 20 GB, mobile 4 GB; vượt → xoá LRU, nhưng **không xoá** mục đang được dự án mở dùng. Hiển thị dung lượng và nút dọn (F-056 mục 8).
- Xoá cache không làm hỏng dự án: thiếu waveform/thumbnail → tạo lại; thiếu stem → vùng hiện "cần tách lại" và tự tách khi mở (F-051 mục 11); thiếu transcript → phụ đề/vùng đã áp dụng **vẫn còn** vì nằm trong file dự án.
- **Quyền riêng tư**: transcript là dữ liệu nhạy cảm (NFR-06). Cache nằm trong vùng riêng của app, không đồng bộ lên đâu. Cần BA xác nhận việc lưu transcript ở cache mức ứng dụng (dùng chung giữa các dự án) không trái F-036 "không lưu ra ngoài dự án" — nếu trái, chuyển `asr/` vào thư mục từng dự án (mất lợi ích dùng chung).
- **Dữ liệu tự học / hồ sơ giọng** (F-065, F-060) **không** phải cache — lưu ở `<AppData>/Autocut/userdata/` (xoá được theo đặc tả), không bị dọn tự động.

## 8. Mục tiêu hiệu năng & cách đo

Engine phơi bày `ac_preview_get_stats` (fps thực, khung rớt, thời gian decode/render/present p50/p95) và mọi tác vụ trả thời gian chạy. Bảng mục tiêu lấy từ đặc tả (PRD 6.1, thiết bị tham chiếu yếu nhất: i5-1135G7 và Galaxy S20 FE):

| Chỉ tiêu | Mục tiêu (đặc tả) | Thành phần chịu trách nhiệm | Spike |
|---|---|---|---|
| Preview 1080p30, 3 lớp + 5 text, rớt ≤ 5% | F-007, NFR-02, F-064 | HW decode + gfx + interop | S1, S2 |
| Tua nhảy trong nguồn 4 giờ ≤ 1 s | F-007 | Chỉ mục keyframe + HW decode | S1 |
| Import 10 phút ≤ 3 s phát được; 4 giờ ≤ 10 s | F-002 | Probe nhanh, việc nặng ở nền | S1 |
| Waveform 10 phút ≤ 10 s desktop / ≤ 20 s mobile | F-005 | Decode chỉ audio + ADR-008 | S1 |
| Export 60 s 1080p30 ≤ 60 s | F-023 | HW encoder + render offscreen | S1 |
| ASR 10 phút ≤ 3 phút desktop / ≤ 6 phút mobile | F-036, F-053 | ADR-004 | S3 |
| Tách vùng ≤ 1,5 s trong ≤ 3 s desktop / ≤ 10 s mobile | F-051 4b | ADR-005 | S4 |
| Biên từ sau click ≤ 300 ms | F-054 | ADR-008 | (unit + đo M2) |

Chưa có số đo nào; kết quả spike ghi vào `spikes.md` mục "Kết quả".

## 9. Rủi ro kiến trúc chính

| Rủi ro | Mức | Giảm thiểu |
|---|---|---|
| Nhận dạng tiếng Việt offline không đạt cùng lúc WER + tốc độ + mốc từ trên S20 FE / i5 (F-036 là Must M3) | **Cao** | Spike S3 sớm (từ M1), hai hướng song song (whisper.cpp vs transducer), tăng tốc GPU/NPU, cho phép mô hình khác nhau desktop/mobile |
| Gắn texture GPU vào Flutter zero-copy khác nhau trên 4 nền tảng; Impeller/embedder thay đổi API | **Cao** | Spike S2 đầu M1; đường dự phòng sao chép CPU; ghim phiên bản Flutter |
| Tự build FFmpeg + HW decode/encode 4 nền tảng (FFmpegKit đã ngừng) | Trung bình–Cao | Spike S1, DevOps dựng CI build sớm, ghim phiên bản |
| Chất lượng/tốc độ export phụ thuộc bộ mã hoá phần cứng từng máy (mặc định) | Trung bình | Bảng bitrate theo mức chất lượng, kiểm tra trên 4 máy tham chiếu; tuỳ chọn x264/x265 cho chất lượng cao; dự phòng x264/OpenH264 |
| Bản phát hành chứa GPL (x264/x265) — nếu sau này phát hành ra ngoài tổ chức phát sinh nghĩa vụ GPL | Thấp (hiện chỉ nội bộ) — **ràng buộc** | Giữ flavor `lgpl` build/test được; checklist phát hành của DevOps có mục "chỉ nội bộ" (ADR-009) |
| S20 FE Exynos 990: AI chỉ chạy CPU (không GPU/NPU ổn định), giảm xung nhiệt khi tải dài | **Cao** (ảnh hưởng ASR/tách nguồn mobile) | Bộ mô hình mobile nhỏ, 4 luồng nhân lớn, đo lần chạy liên tiếp; transducer cho ASR; LiteRT/ncnn GPU chỉ dự phòng (ADR-004/005) |
| Tách nguồn trên mobile chậm/tốn RAM | Trung bình (F-056 là Should có điều kiện) | Xử lý theo vùng ngắn, mô hình nhỏ cho mobile, Q-15b |
| Downloader hỏng khi YouTube đổi; mobile chỉ sửa được bằng bản app mới (không có máy chủ tải hộ) | Trung bình | ADR-007: phát hiện `extractorOutdated` + canary, báo "cần cập nhật app, liên hệ người phụ trách", log + gói chẩn đoán cho maintainer, CI canary hằng ngày (đề xuất DevOps), bản app mới |
| Kích thước app do mô hình đóng gói sẵn (desktop ~0,5–1,2 GB, mobile ~0,2–0,7 GB — ước tính) | Trung bình | Bộ mô hình mobile nhỏ, Android chỉ `arm64-v8a`, mô hình asset không nén mmap (không sao chép), FFmpeg cấu hình tối giản; cập nhật mô hình gộp vào bản app có chủ đích |
