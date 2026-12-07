# ADR-011: Xuất video khi rời app trên điện thoại (gồm xuất hàng loạt highlight)

- Trạng thái: **Đã chốt 2026-12-05** (chủ dự án), bổ sung **Đã chốt 2026-12-07** (mục 0.1) — chưa cài đặt; spike **S7** thu gọn (mục 11)
- Ngày: 2026-12-05 (bản đầu: đề xuất; cùng ngày: sửa theo quyết định chủ dự án) · Người viết: Dev BE
- Liên quan: F-023 (mục 4 huỷ, mục 8 gián đoạn), F-063 mục 15 (xuất hàng loạt `<MMDDYYYY>_HLxx`), F-073 (tác vụ gói chạy nền, ADR-010 §9); overview §3.7 (export theo đoạn), §3.9 (task nền); ADR-002 (encoder, flavor `gpl` trên iOS), ADR-003 (render GPU); `engine-api.md` §16 (API hàng đợi job, ABI 0.4)

## 0.1 Đã chốt 2026-12-07 (chủ dự án) — iPhone bị tắt khi đang tạm dừng

**iPhone bị hệ điều hành tắt app khi job xuất đang tạm dừng → lần mở sau FE hỏi "Tiếp tục / Huỷ".** Engine cung cấp job ở **trạng thái chờ quyết định**: `paused` + `reason:"interrupted"` + `awaitingDecision:true`, **không tự chạy tiếp** (khác `app_background` khi process còn sống — vẫn tự chạy tiếp lúc quay lại foreground). Chi tiết: mục 5.2 bước 12a, `engine-api.md` §16.3 (ABI 0.5). Áp dụng như nhau cho mọi nền tảng khi process chết giữa job (crash, tắt máy, Android bị kill).

Cùng ngày, F-023: encoder phần cứng lỗi → tự chuyển encoder phần mềm (`allowFallback` mặc định `true`) nhưng **phải báo rõ** — trong job: sự kiện `AC_EVENT_EXPORT_ENCODER_FALLBACK` cho từng item, `items[].result.encoder.fallback*`, `encoderFallbackItems`, `ac_job_status.items_fallback` (để thông báo của plugin nói được "đã chuyển sang bộ mã hoá phần mềm"). Lỗi giữa chừng → làm lại item từ đầu (khớp bước 7); các item còn lại của job dùng luôn encoder phần mềm (`engine-api.md` §7.2).

## 0. Quyết định chốt 2026-12-05 (chủ dự án) — đọc trước

**Bỏ xuất chạy ngầm trên iPhone.** Không làm `BGContinuedProcessingTask`, không làm đường render CPU cho nền. Bản đề xuất đầu của ADR này (phương án C: iOS 26+ chạy ngầm bằng `BGContinuedProcessingTask` + renderer CPU) chuyển sang **"đã cân nhắc, không chọn"** (mục 9); phần nghiên cứu ở mục 2 giữ làm lịch sử/tham khảo nếu sau này mở lại.

| Nền tảng | Rời app khi đang xuất |
|---|---|
| **iPhone (mọi iOS 15+)** | `beginBackgroundTask` **chỉ để ghi checkpoint** → job **tạm dừng an toàn** (`paused`, lý do `app_background`) → **thông báo cục bộ** nhắc mở app ("Đã tạm dừng xuất (3/12 xong) — mở app để tiếp tục") → `endBackgroundTask`. Quay lại foreground → **tự chạy tiếp** từ checkpoint (mất ≤ 1 đoạn). Trong lúc xuất: **tắt tự khoá màn hình** (`isIdleTimerDisabled`) |
| **Android 9+** | Vẫn **xuất ngầm** bằng foreground service (mục 3, 5.4) |
| **macOS / Windows** | Như cũ: chạy tiếp, engine giữ máy không ngủ (mục 4) |

Giữ nguyên thiết kế **job / checkpoint theo đoạn / hàng đợi bền vững** (mục 5.2) — vẫn cần cho tạm dừng–tiếp tục, khôi phục sau kill và xuất hàng loạt.

Ảnh hưởng API (`engine-api.md` §12 "0.4 (sửa)"): xoá `ac_engine_set_allowed_resources` + `AC_RESOURCE_*`; capabilities `export.background` còn `{ "mode", "segmentSeconds" }`; bỏ `foregroundOnly`/`renderPaths`. **Giữ** `AC_APP_STATE_BACKGROUND_GRANTED` cho **Android FGS** — vẫn cần một trạng thái "ở nền nhưng được chạy" khác với `BACKGROUND` (tạm dừng job); giữ giá trị enum ổn định nếu sau này iOS mở lại. iOS không bao giờ gọi `BACKGROUND_GRANTED`.

> Các mục 1–12 bên dưới là bản đề xuất đầu, đã **sửa tại chỗ** theo quyết định trên; chỗ nào nói về iOS 26 chạy ngầm/đường CPU được đánh dấu "không chọn".

## 1. Bối cảnh và yêu cầu

Yêu cầu ban đầu của chủ dự án (2026-12-05, **đã thay** bởi mục 0): trên điện thoại, **xuất video — cả xuất hàng loạt nhiều clip highlight — phải chạy ngầm, rời app vẫn tiếp tục**. iOS là chính (tối thiểu iOS 15, thiết bị tham chiếu iPhone 15 Pro Max), Android phụ (9+). iOS giai đoạn 1 ký bằng **tài khoản Apple miễn phí (Personal Team)**.

F-023 mục 8 cho phép "hoặc tiếp tục trong nền, hoặc tạm dừng và tiếp tục khi quay lại; không để lại file hỏng; báo rõ trạng thái". Yêu cầu ban đầu siết lên "ưu tiên tiếp tục trong nền"; sau khi xem chi phí (đường render CPU 10–15 ngày công, mục 7), chủ dự án chốt iPhone dùng **tạm dừng + tự tiếp tục** (mục 0).

> Lưu ý phạm vi: hàng đợi job dùng chung cho mọi loại xuất (một video, nhiều clip, nhiều dự án). BA đã cập nhật F-023 mục 8a, F-063 mục 19, F-074 theo mục 0 (2026-12-05).

Pipeline export hiện tại (overview §3.7, ADR-003): giải mã phần cứng (VideoToolbox/MediaCodec) → **tổng hợp khung trên GPU** (Metal/GLES) → encoder phần cứng (VideoToolbox/MediaCodec, mặc định) hoặc x264 → mux MP4. Câu hỏi chính: **thành phần nào còn chạy được khi app ở nền**.

## 2. Kết quả nghiên cứu — iOS

> Mục 2 là **kết quả nghiên cứu cho bản đề xuất đầu** — giữ làm tham khảo. Sau quyết định 2026-12-05 chỉ dùng `beginBackgroundTask` (+ thông báo cục bộ).

### 2.1 Các cơ chế hiện có

| Cơ chế | Phiên bản | Bản chất | Dùng cho export? | Nguồn |
|---|---|---|---|---|
| `beginBackgroundTask(withName:expirationHandler:)` | mọi bản | Xin thêm thời gian ngắn để **hoàn tất việc dở** khi vào nền; phải gọi `endBackgroundTask` kịp, không thì bị kill. Thời lượng tối đa đọc từ `backgroundTimeRemaining`; tài liệu không cam kết con số (thực tế quan sát ~30 s — **chưa có nguồn chính thức**) | **Không** đủ cho export; chỉ dùng để **chốt checkpoint** (đóng đoạn đang ghi, ghi trạng thái) | Apple: *Extending your app's background execution time* |
| `BGProcessingTask` (BGTaskScheduler) | iOS 13+ | HĐH **tự chọn thời điểm** chạy (thường khi máy rảnh/cắm sạc, có thể đặt `requiresExternalPower`); cần `UIBackgroundModes: processing` + `BGTaskSchedulerPermittedIdentifiers`; phải đăng ký handler trước khi app khởi động xong | Không đảm bảo khi nào chạy → **không** dùng làm cơ chế chính; chỉ là tuỳ chọn thử nghiệm "chạy tiếp hàng đợi khi cắm sạc qua đêm" (mục 5.4) | WWDC25 *Finish tasks in the background* |
| **`BGContinuedProcessingTask`** | **iOS/iPadOS 26.0+** | Tác vụ **bắt đầu ở foreground do người dùng thao tác** (bấm nút), tiếp tục khi app vào nền; HĐH hiển thị **Live Activity hệ thống** với `title`/`subtitle` + tiến độ, người dùng huỷ được từ đó | Bản đầu: cơ chế chính iOS 26+. **2026-12-05: không chọn** (mục 9) | Apple: `BGContinuedProcessingTask`, `BGContinuedProcessingTaskRequest`, *Performing long-running tasks on iOS and iPadOS*; WWDC25 session 227 |
| Live Activity tự làm (ActivityKit) | iOS 16.1+ | Chỉ **hiển thị**, không giữ app chạy; cập nhật khi app bị treo cần push (tài khoản miễn phí không có Push) và cần widget extension (thêm App ID) | **Không làm**: iOS 26+ đã có Live Activity hệ thống của `BGContinuedProcessingTask`; iOS 15–18 app bị treo nên Live Activity tự làm chỉ hiện số cũ | — |
| Chế độ nền `audio` (phát âm thanh câm để giữ app sống) | mọi bản | Lạm dụng, trái quy định; GPU vẫn bị chặn | **Loại** | — |

> Ghi chú phiên bản: Apple nhảy từ **iOS 18 lên iOS 26** (2025). "iOS 15–25" trong yêu cầu thực tế là **iOS 15, 16, 17, 18**. iPhone 15 Pro Max chạy được iOS 26/27.

### 2.2 `BGContinuedProcessingTask` — đã xác minh

Từ tài liệu Apple (đã đọc 2026-12-05):
- Có từ **iOS 26.0 / iPadOS 26.0**. "Starts in the foreground"; request phải được submit **từ foreground** và "as a result of a person's action, such as tapping a button". Ví dụ Apple nêu đích danh: *"Exporting video in a film-editing app"* — đúng trường hợp của ta.
- Định danh: tiền tố **bundle ID**, khai trong `BGTaskSchedulerPermittedIdentifiers` (Info.plist); hỗ trợ **wildcard** dạng `<bundle-id>.export.*` (hậu tố động lúc đăng ký/submit). Handler **không cần** đăng ký trước khi app khởi động xong (khác `BGProcessingTask`).
- **Tiến độ bắt buộc**: task conform `ProgressReporting`; "tasks that do not report any progress will be expired"; khi tài nguyên căng, HĐH **ưu tiên kết thúc task ít tiến độ**; người dùng thấy gợi ý huỷ nếu task có vẻ treo.
- **Chiến lược submit**: `.queue` (mặc định — xếp hàng nếu chưa chạy ngay được) hoặc `.fail` (từ chối ngay nếu không chạy được, ví dụ vượt số task đồng thời tối đa).
- **Kết thúc**: người dùng huỷ trên Live Activity → gọi `expirationHandler`; HĐH cũng có thể kết thúc đột ngột khi thiếu tài nguyên. Phải gọi `setTaskCompleted(success:)`.
- **Vuốt tắt app trong app switcher** → HĐH huỷ mọi task đang chạy **mà app không nhận được thông báo** → engine phải khôi phục từ checkpoint ở lần mở sau.
- Ở nền task có QoS thấp hơn; quay lại foreground thì HĐH tăng ưu tiên.
- **GPU nền**: chỉ khi `BGTaskScheduler.supportedResources.contains(.gpu)` **và** app có entitlement `com.apple.developer.background-tasks.continued-processing.gpu` (capability "Background GPU Access") rồi đặt `requiredResources = .gpu`. Tài liệu: "Not all devices support background GPU use"; request đòi tài nguyên không có bị từ chối lúc submit.

Về **GPU trên iPhone** (diễn đàn Apple, kỹ sư DTS trả lời, 08–12/2025): *background GPU access is currently only available on iPads* — theo hướng dẫn kỹ thuật là **iPad M3 trở lên, không iPhone nào**; không có danh sách thiết bị chính thức; iPhone 16 Pro báo `supportedResources` không có `.gpu`. Một câu trả lời DTS khác (11/2025) đoán task CPU/ML chạy nền chậm 4–5× trên iPhone là do mất GPU. Với iOS 27 chưa thấy nguồn chính thức nói iPhone đã có GPU nền → **kết luận làm việc: trên iPhone, `BGContinuedProcessingTask` chạy được nhưng KHÔNG có GPU**; vẫn kiểm `supportedResources` lúc chạy để tự tận dụng nếu Apple mở sau này.

### 2.3 GPU, VideoToolbox khi app ở nền

| Thành phần | Ở nền (không có GPU nền) | Độ chắc chắn |
|---|---|---|
| **Metal** (compositor của ta) | **Bị chặn**: command buffer mới sau khi vào nền trả lỗi `MTLCommandBufferError.notPermitted`; có một khoảng ngắn sau thông báo deactivate để hoàn tất khung đang encode | **Chắc** — tài liệu Metal *Preparing your Metal app to run in the background* |
| CPU, Accelerate (vImage), Core Image chạy CPU | **Cho phép** trong `BGContinuedProcessingTask` ("intensive CPU-based operations, for example, image processing with Core Image, Vision, and Accelerate") | **Chắc** — tài liệu Apple |
| **VideoToolbox encoder/decoder phần cứng** (khối media engine, tách khỏi GPU) | **Chưa có nguồn chính thức.** Bằng chứng gián tiếp: bản vá FFmpeg 2018 (`videotoolboxenc: fix invalid session on iOS`) và báo cáo GStreamer/WebRTC: phiên VT bị **vô hiệu (`kVTInvalidSessionErr` −12903) khi app chuyển foreground ↔ background**, cách xử lý là huỷ và tạo lại phiên. Không rõ phiên tạo lại **trong nền** (kể cả dưới `BGContinuedProcessingTask`) có chạy phần cứng không | **Chưa chắc** — sau 2026-12-05 chỉ còn cần biết phiên VT **khi quay lại foreground** (S7 mục 3) |
| `AVAssetExportSession` / `AVAssetWriter` | Không dùng (ta mux bằng libavformat); dùng để đối chứng trong S7 | — |

### 2.4 Tài khoản Apple miễn phí (Personal Team)

| Thứ cần | Dạng | Personal Team dùng được? |
|---|---|---|
| `BGTaskSchedulerPermittedIdentifiers` (cho `BGContinuedProcessingTask`) | Khoá Info.plist, **không phải entitlement** | **Khả năng cao có** — tài liệu Apple chỉ yêu cầu khoá này; một tài liệu QA bên thứ ba (react-native-continued-task) ghi "free personal team is enough for everything except the GPU check". **Kiểm chứng S7 mục 1** |
| `UIBackgroundModes` (`processing`) | Khoá Info.plist; DTS: "background modes aren't gated by an entitlement" | **Khả năng cao có**. Tài liệu Apple **không** nói `BGContinuedProcessingTask` cần Background Modes (một số cấu hình trên diễn đàn có bật "Background processing"). Chỉ thêm nếu S7 cho thấy cần, hoặc nếu dùng `BGProcessingTask` |
| Entitlement Background GPU Access | Entitlement | Không quan trọng: **iPhone không hỗ trợ GPU nền**. Tài liệu bên thứ ba ghi chỉ tài khoản trả phí có — **chưa chắc** |
| Thông báo cục bộ (`UNUserNotificationCenter`) | Không cần entitlement (khác Push) | **Có** (cần người dùng cho phép thông báo) |
| Live Activity tự làm | Widget extension (thêm App ID, tối đa 10 App ID/7 ngày với tài khoản miễn phí) | Không làm (mục 2.1) |

Kết luận: cơ chế chính **không cần capability trả phí**. Sau quyết định 2026-12-05 chỉ còn `beginBackgroundTask` + thông báo cục bộ — cũng không cần khai `BGTaskSchedulerPermittedIdentifiers`/`UIBackgroundModes`. Bảng capability ở `spikes.md` §"Tài khoản Apple miễn phí" đã cập nhật.

## 3. Kết quả nghiên cứu — Android (nền tảng phụ)

| Hạng mục | Nội dung | Nguồn |
|---|---|---|
| Cơ chế | **Foreground service** (FGS) có thông báo tiến độ; khởi động **khi người dùng bấm xuất** (app đang foreground — tránh hạn chế khởi động FGS từ nền của Android 12+) | developer.android.com FGS |
| Loại FGS (bắt buộc khai báo từ Android 14 / API 34) | **API 35+ (Android 15+)**: `mediaProcessing` — "time-consuming operations on media assets, like converting media to different formats"; quyền `FOREGROUND_SERVICE_MEDIA_PROCESSING`; không cần quyền runtime. **API 34**: chưa có `mediaProcessing` → dùng `dataSync` ("Import or export operations", "Local file processing"); quyền `FOREGROUND_SERVICE_DATA_SYNC`. **API 28–33**: FGS thường (khai `dataSync` vẫn hợp lệ từ API 29); API 28 chỉ cần `FOREGROUND_SERVICE` | *Foreground service types* |
| Giới hạn thời gian | App target Android 15+: `dataSync` và `mediaProcessing` mỗi loại **6 giờ / 24 giờ** (cộng dồn mọi service cùng loại, tính riêng từng loại); người dùng mở app lại thì **đặt lại bộ đếm**; hết hạn → `Service.onTimeout(int,int)` → phải `stopSelf()` trong vài giây, nếu không bị lỗi/ANR. Android 14 trở xuống không có `onTimeout` | *Foreground service timeouts* |
| WorkManager | Long-running worker = WorkManager tự chạy FGS (`setForeground`, phải khai loại FGS). **Từ Android 16, worker dài có thể ăn hết job quota** — tài liệu gợi ý chạy FGS trực tiếp | *Support for long-running workers* |
| GPU/MediaCodec ở nền | Android không có lệnh cấm GPU nền kiểu iOS; context EGL offscreen (pbuffer) và MediaCodec vẫn dùng được khi process sống (FGS giữ process ở mức ưu tiên cao). **Kiểm chứng trên S20 FE Exynos (Mali)** — S7 mục 8 | (kiểm chứng) |
| CPU ngủ khi tắt màn hình | FGS **không** tự giữ CPU thức → cần `PARTIAL_WAKE_LOCK` (quyền `WAKE_LOCK`) trong lúc job chạy, có timeout | (kiến thức nền tảng; kiểm S7) |
| Thông báo | Android 13+: quyền `POST_NOTIFICATIONS` (từ chối thì FGS vẫn chạy, thông báo không hiện ở khay) | — |

**Chọn:** FGS trực tiếp (không WorkManager), loại `mediaProcessing` (API 35+) / `dataSync` (API 29–34) / không loại (API 28); `ServiceCompat.startForeground` chọn type theo API.

## 4. macOS / Windows

Không có hạn chế kiểu mobile; chỉ cần không bị hạ tốc/ngủ máy (F-023 mục 8 "app ngăn máy ngủ"):
- **macOS**: `ProcessInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason:)` khi hàng đợi có job chạy, `endActivity` khi rảnh → tránh App Nap và ngủ do rảnh (đóng nắp vẫn ngủ — FE báo).
- **Windows**: `SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED)` trên luồng điều phối job; `SetProcessInformation(ProcessPowerThrottling)` với `ControlMask = PROCESS_POWER_THROTTLING_EXECUTION_SPEED, StateMask = 0` (HighQoS) để Windows 11 không xếp tiến trình vào EcoQoS khi cửa sổ thu nhỏ; trả về `ControlMask = 0` (HĐH tự quản) khi xong.
- **Engine tự làm** hai việc trên (nó biết khi nào job chạy) → FE desktop không phải làm gì.

## 5. Quyết định

### 5.1 Kết luận khả thi theo phiên bản

| Nền tảng / phiên bản | Rời app khi đang xuất | Cách làm | Tốc độ ở nền |
|---|---|---|---|
| **iOS mọi bản 15+** (gồm iPhone 15 Pro Max trên iOS 26/27) — **chốt 2026-12-05** | **Tạm dừng** (HĐH treo app sau vài giây) → tự **tiếp tục khi quay lại app**, không mất quá 1 đoạn | `beginBackgroundTask` chỉ để chốt checkpoint; **thông báo cục bộ** "Đã tạm dừng xuất — mở app để tiếp tục (3/12 xong)"; trong lúc xuất ở foreground **tắt tự khoá màn hình** (`isIdleTimerDisabled`) để máy không tự vào nền | Không xuất ở nền |
| ~~iOS 26+ chạy ngầm~~ | ~~Tiếp tục chạy~~ | ~~`BGContinuedProcessingTask` + đường render CPU~~ — **không chọn** (mục 9) | — |
| ~~iOS 15–18 khi cắm sạc (Could)~~ | — | ~~`BGProcessingTask` + đường CPU~~ — **không chọn** (cần đường CPU) | — |
| **Android 9+** | **Tiếp tục chạy** (giới hạn 6 giờ/24 giờ mỗi loại FGS trên Android 15+) | FGS + wake lock; giữ nguyên đường GPU/MediaCodec nếu S7 xác nhận | Như foreground (trừ nhiệt) |
| macOS / Windows | Tiếp tục | Engine giữ activity/execution state | Như foreground |

Trên iPhone **không có cách nào chính thống để chạy Metal ở nền** → "rời app vẫn xuất" trên iOS 26+ **bắt buộc có đường render CPU** (10–15 ngày công, mục 7). Đây là lý do chủ dự án chọn tạm dừng + tự tiếp tục cho iPhone (mục 0).

### 5.2 Engine: hàng đợi job xuất, mỗi clip là một đơn vị khôi phục được

```
Job (một lần bấm "Xuất" / "Xuất hàng loạt")
 ├─ snapshot tài liệu (revision N, lưu đĩa)       ← sửa timeline sau đó không ảnh hưởng
 ├─ settings (§7.2 engine-api) — chung cho job
 └─ items[]  (mỗi item = một file đầu ra; HL: một khoảng timeline)
      ├─ audio pass: trộn + AAC toàn item một lượt (CPU, nhanh) → audio.m4a
      ├─ video segments: seg-0000 … seg-NNNN (GOP đóng, mỗi đoạn bắt đầu bằng IDR)
      └─ finalize: ghép video segments + audio → MP4 faststart → .part → đổi tên
```

1. **Bền vững qua kill**: `app_data/jobs/export/<jobId>/` chứa `job.json` (bất biến: settings, items, đích), `snapshot.json` (tài liệu), `state.json` (checkpoint), `items/<itemId>/…`. Ghi `state.json` kiểu nguyên tử: ghi `.tmp` → `fsync` → `rename` → `fsync` thư mục (Windows: `MoveFileEx(REPLACE_EXISTING | WRITE_THROUGH)`). Đoạn video `fsync` **trước** khi checkpoint tham chiếu tới nó.
2. **Đơn vị khôi phục**: **item** (một file đầu ra) là đơn vị người dùng thấy; **đoạn** (mặc định ~10 s video, cắt đúng ranh giới khung `n·den/num`) là đơn vị checkpoint. Mất tối đa **một đoạn** khi bị kill (≈ 10 s video ≈ vài giây mã hoá ở foreground).
3. **Đoạn độ dài thay đổi**: khi phải dừng (iOS vào nền, mất tài nguyên, tạm dừng), engine **đóng đoạn tại khung hiện tại** (flush encoder) nếu kịp, ghi checkpoint; flush lỗi (ví dụ phiên VT bị vô hiệu) → bỏ đoạn dở, làm lại từ đầu đoạn.
4. **Audio tách riêng**: render audio cả item một lượt rồi mới tới video → tránh khe hở/priming AAC giữa các đoạn; audio chỉ dùng CPU. Item cần stem "Chỉ giọng" (F-051/F-056) mà cache stem chưa có → engine tính stem **trước** (ở foreground; iOS vào nền thì tác vụ AI cũng tạm dừng ở checkpoint như job xuất).
5. **Ghép cuối** (`finalize`): biết trước toàn bộ mẫu → tính được kích thước `moov` → ghi `moov` trước rồi chép `mdat` từ các đoạn (xoá đoạn sau khi chép) → **một lượt I/O**, dung lượng trống cần ≈ 1× file + 1 đoạn (không cần lượt faststart thứ hai). Kiểm thời lượng file = thời lượng item ±1 khung (F-063 mục 15).
6. **Một đường render duy nhất** (sửa 2026-12-05): giải mã HW → tổng hợp GPU → mã hoá theo `encoder` của cài đặt — giống `ac_export_start`. Ở nền: Android FGS chạy tiếp đường này; iOS **dừng ở checkpoint**. (Bảng chọn đường GPU/CPU theo tài nguyên của bản đầu — **bỏ**.)

7. **Khoá encoder theo item**: mọi đoạn của một item phải cùng encoder và cùng tham số (SPS/PPS giống hệt — engine so băm `encoderSignature` trong checkpoint) để ghép không mã hoá lại. iOS quay lại foreground: phiên VideoToolbox cũ có thể bị vô hiệu (`kVTInvalidSessionErr`) → tạo lại phiên cùng tham số; nếu SPS/PPS khác → **làm lại item đó từ đầu** (clip HL 30 s–3 phút nên rẻ). S7 mục 3 kiểm.
8. **Phát hiện mất tài nguyên tự động**: Metal `notPermitted`, VT `kVTInvalidSessionErr`, lỗi MediaCodec/EGL → engine coi như tài nguyên bị thu hồi, đóng/bỏ đoạn dở; ở foreground thì tạo lại phiên và chạy tiếp, ở nền (Android) thì `paused(resources_lost)` (không chờ plugin báo).
9. ~~**Item chỉ chạy được ở foreground** (`foregroundOnly`)~~ — **bỏ 2026-12-05** (không còn đường CPU).
10. **Tuần tự**: chạy một item một lúc (giới hạn phiên encoder phần cứng, nhiệt); nhiều job xếp hàng FIFO.
11. **Đích ghi**: desktop ghi thẳng `path` (`.part` → đổi tên, **không ghi đè**: trùng tên → `skipped_exists`, F-063 mục 15). Mobile ghi vào **thư mục staging trong app** (`jobs/export/<jobId>/out/`), plugin **công bố** file (Photos/MediaStore/SAF/Files) khi nhận `ITEM_DONE` → tránh giữ `fd:`/quyền SAF qua lần khởi động lại, engine không đụng thư viện ảnh. Lưu vào Photos lúc app ở nền không chắc chạy → plugin hoãn tới foreground nếu lỗi.
12. **Trạng thái job**: `queued → running → completed | failed | cancelled`; `running → paused` với lý do `user` (bấm tạm dừng), `app_background` (iOS vào nền — **tự tiếp tục** khi foreground), `system_expired` (Android `onTimeout` — cần người dùng bấm "Tiếp tục"), `interrupted` (process chết, kể cả vuốt tắt app trên iPhone khi đang tạm dừng — phát hiện ở lần khởi động sau, cần bấm "Tiếp tục"), `resources_lost`. Lý do cần bấm: Android chỉ khởi động FGS từ foreground.
12a. **Chờ quyết định sau khi bị tắt (Đã chốt 2026-12-07):** lúc `ac_engine_create`, mọi job trong chỉ mục có `state.json` là `running` hoặc `paused` (bất kỳ lý do nào — điển hình iPhone đang `app_background` thì bị HĐH tắt để lấy RAM, hoặc người dùng vuốt tắt) được nạp thành `paused` + `interrupted` + `awaitingDecision:true` (ghi lại vào `state.json` nguyên tử). Engine **không** tự chuyển chúng sang `queued` kể cả khi `set_app_state(FOREGROUND)`; chỉ `ac_export_job_resume` (Tiếp tục) hoặc `ac_export_job_cancel` (Huỷ) mới xoá cờ. Job chờ không chặn job khác trong hàng đợi. Trước khi chạy tiếp, engine kiểm lại checkpoint (đoạn có trong `state.json` phải tồn tại và đúng kích thước, nếu không thì làm lại từ đoạn hỏng) và kiểm snapshot/media còn đủ (thiếu media → item `failed` `MEDIA_OFFLINE`, job chạy tiếp các item khác). FE: hộp thoại "Xuất bị gián đoạn — {label}: 3/12 clip đã xong. Tiếp tục / Huỷ".
13. **Huỷ** (F-023 mục 4): huỷ job → dừng ≤ 2 s, xoá đoạn + `.part` của item đang chạy; **item đã xong giữ nguyên** (file hoàn chỉnh), tổng kết liệt kê. Huỷ một item → bỏ item đó, chạy tiếp.
14. **Dọn rác**: lúc khởi động, engine nạp chỉ mục job (bất đồng bộ), xoá đoạn không có trong checkpoint và `.part` mồ côi; job `completed/cancelled` tự xoá thư mục tạm sau khi FE xác nhận (`ac_export_job_remove`) hoặc sau 7 ngày.
15. **Bảo vệ dữ liệu iOS**: thư mục job, snapshot, media trong container và staging phải dùng lớp bảo vệ mặc định `completeUntilFirstUserAuthentication` (không `complete`) → `beginBackgroundTask` ghi được checkpoint kể cả khi người dùng bấm khoá máy ngay lúc đang xuất.

### 5.3 Plugin native iOS — tạm dừng an toàn + tự tiếp tục (chốt 2026-12-05)

```mermaid
sequenceDiagram
  participant U as Người dùng
  participant FE as Flutter (Dart)
  participant P as Plugin iOS (Swift)
  participant E as Engine
  participant OS as iOS
  U->>FE: Bấm "Xuất 12 clip"
  FE->>E: ac_export_job_submit(project, job_json) → jobId
  FE->>P: exportStarted() → isIdleTimerDisabled = true
  FE-->>U: "Giữ app mở trong lúc xuất; rời app sẽ tạm dừng"
  U->>OS: Vuốt về màn hình chính
  OS->>P: sceneWillResignActive / didEnterBackground
  P->>OS: beginBackgroundTask("export-checkpoint")
  P->>E: ac_engine_set_app_state(BACKGROUND)
  E->>E: dừng ở ranh giới khung, đóng/bỏ đoạn dở, ghi state.json
  E-->>P: observer: paused(app_background), 3/12 xong
  P->>OS: hẹn thông báo cục bộ "Đã tạm dừng xuất (3/12 xong) — mở app để tiếp tục"
  P->>OS: endBackgroundTask
  U->>OS: Mở lại app
  OS->>P: sceneDidBecomeActive
  P->>OS: huỷ thông báo đã hẹn (nếu chưa hiện)
  P->>E: ac_engine_set_app_state(FOREGROUND)
  E->>E: tạo lại phiên VT nếu cần, chạy tiếp từ checkpoint
```

- `beginBackgroundTask` **chỉ** để chốt checkpoint (≤ 2 s); `expirationHandler` (hiếm khi tới) → `endBackgroundTask` ngay — checkpoint ghi nguyên tử nên dừng giữa chừng vẫn an toàn (lần sau làm lại đoạn dở).
- Plugin nhận trạng thái **trực tiếp từ engine** qua `ac_job_observer_fn` (không qua Dart) — Dart isolate có thể không được lập lịch khi app vào nền.
- `isIdleTimerDisabled = true` khi có job `running` ở foreground (mọi phiên bản iOS), trả `false` khi hàng đợi rỗng/tạm dừng — FE/Designer cho phép người dùng tắt.
- Xin quyền thông báo ở lần xuất đầu tiên; bị từ chối → vẫn tạm dừng/tiếp tục, chỉ không có nhắc nhở (FE hiện banner khi mở lại).
- Công bố file từ staging (Photos/Files) khi nhận `ITEM_DONE` — luôn ở foreground.

<details><summary>Luồng iOS 26+ <code>BGContinuedProcessingTask</code> của bản đề xuất đầu — <b>không chọn</b> (giữ làm lịch sử)</summary>

Một `BGContinuedProcessingTask` cho cả hàng đợi, submit `.fail` khi bấm xuất; khi vào nền plugin gọi `set_allowed_resources(không GPU)` + `set_app_state(BACKGROUND_GRANTED)`, engine chuyển sang compositor CPU ở đoạn kế; tiến độ đẩy lên Live Activity hệ thống qua `task.progress`/`updateTitle`; `expirationHandler` → `ac_export_job_pause(…,1)` → `setTaskCompleted(false)`.

</details>

### 5.4 Plugin Android

- Bấm xuất → `ac_export_job_submit` → `startForegroundService` (`ExportService`) → `ServiceCompat.startForeground(id, notif, type)` với type `mediaProcessing` (API 35+) / `dataSync` (29–34) / 0 (28) → `PARTIAL_WAKE_LOCK` có timeout (gia hạn theo tiến độ) → `ac_engine_set_app_state(BACKGROUND_GRANTED)` khi activity vào nền (tài nguyên đủ, trừ khi S7 cho thấy Mali/EGL nền có vấn đề).
- Thông báo tiến độ (≤ 1 lần/giây) có nút **Tạm dừng / Huỷ**; xong → thông báo kết quả, `stopForeground` + `stopSelf`, nhả wake lock.
- `onTimeout(int,int)` (Android 15+) → `ac_export_job_pause` (reason `system_expired`) → `stopSelf()` trong vài giây.
- Không dùng WorkManager (quota Android 16; engine sống trong process app nên WorkManager không thêm giá trị).

## 6. API engine (ABI 0.4 — chi tiết `engine-api.md` §16; sửa 2026-12-05)

| Mục | Trạng thái | Mục đích |
|---|---|---|
| `AC_APP_STATE_BACKGROUND_GRANTED = 2` cho `ac_engine_set_app_state` | **Giữ — chỉ Android FGS** | App ở nền nhưng **có quyền chạy** → job xuất tiếp tục; preview/AI vẫn dừng. `BACKGROUND` (=1) giữ nghĩa cũ + **tạm dừng job xuất ở checkpoint** (iOS luôn dùng khi rời app). Giữ vì Android cần phân biệt hai trạng thái, và giá trị enum ổn định nếu sau này iOS mở lại |
| ~~`ac_engine_set_allowed_resources` + `AC_RESOURCE_GPU/HW_DECODE/HW_ENCODE`~~ | **Xoá** | Chỉ phục vụ chọn đường CPU trên iOS nền; engine tự phát hiện mất tài nguyên (§5.2 bước 8) |
| `ac_export_job_submit / list / get / pause / resume / cancel / cancel_item / remove` | Giữ | Hàng đợi job bền vững |
| `ac_export_job_set_observer(engine, fn, user)` + `ac_job_status` | Giữ | Plugin native: thông báo FGS Android; nội dung thông báo "đã tạm dừng" iOS |
| Sự kiện `AC_EVENT_EXPORT_JOB_STATE = 50`, `…_PROGRESS = 51`, `…_ITEM_DONE = 52` | Giữ | Cho Dart (UI) |
| Capabilities `export.background` | **Đổi** → `{ "mode": "continue" \| "pause_resume", "segmentSeconds": 10 }` | FE biết rời app thì xuất tiếp hay tạm dừng (bỏ `cpuCompositor`, `cpuEncoders`) |

`ac_export_start` (một file, không bền vững) **giữ nguyên** cho desktop/tương thích; trên mobile FE nên dùng job. Không thêm mã lỗi mới.

## 7. Đường render CPU — **không làm** (chốt 2026-12-05; giữ làm lịch sử)

> Đây là lý do chính để không chọn xuất ngầm iOS 26+: **10–15 ngày công** Dev BE + test, thêm một renderer phải bảo trì song song. Nếu sau này cần renderer tham chiếu cho test pixel trong CI, xét lại riêng.

- Một backend renderer thứ tư sau ADR-003 (`CpuRenderer`), cùng render graph/thông số với GPU; dùng **vImage (Accelerate)** trên Apple, NEON/SSE tự viết cho phần thiếu (và để chạy test trên mọi nền tảng).
- Phạm vi M-đầu tiên = bộ tính năng của preset highlight: chuyển màu YUV→RGB (BT.709), crop/scale/xoay/lật (F-013), **nhiều vùng + bo góc + viền** (F-064), **nền mờ** (F-004 — blur trên ảnh 1/4), overlay PiP (F-031), text/phụ đề (F-015/F-036 — glyph đã raster bằng CPU sẵn), opacity/fade, RGB→NV12 cho encoder. Hiệu ứng/transition/LUT chưa có bản CPU → item `foregroundOnly` (mục 5.2 bước 9).
- **Nhất quán**: so với GPU trên bộ khung mẫu: PSNR ≥ 45 dB và không thấy khác bằng mắt ở ranh giới đổi compositor (đề xuất — Tester/BA duyệt; NFR-08 đã chấp nhận khác biệt nhỏ giữa nền tảng).
- **Lợi ích phụ**: là "renderer tham chiếu" cho unit test pixel trong CI không có GPU.
- **Chi phí ước tính**: 10–15 ngày công (Dev BE) + test; làm sau S2 (preview GPU) và S7.

## 8. Hệ quả (theo quyết định 2026-12-05)

**Tốt**
- Bỏ được đường render CPU (10–15 ngày công) và phần `BGContinuedProcessingTask`/Live Activity của plugin iOS; S7 rút từ 5–7 xuống 2–3 ngày.
- Một đường render duy nhất → preview khớp export, không có rủi ro khác pixel GPU↔CPU ở ranh giới đoạn.
- Không cần Xcode 26 SDK bắt buộc, không cần khai `BGTaskSchedulerPermittedIdentifiers`/`UIBackgroundModes`; không phụ thuộc x264 làm encoder nền trên iOS (bớt rủi ro GPL khi lên TestFlight).
- Mọi nền tảng được **khôi phục sau crash/kill** (mất ≤ 1 đoạn), xuất hàng loạt không phải làm lại clip đã xong. iPhone thoả F-023 mục 8 (tạm dừng, tự tiếp tục, không file hỏng, có thông báo).

**Chưa tốt / rủi ro**

| Rủi ro | Ảnh hưởng | Giảm thiểu |
|---|---|---|
| iPhone phải **giữ app mở** suốt thời gian xuất (hàng loạt 12 clip có thể vài chục phút) | Bất tiện; người dùng quên → hàng đợi đứng | Tắt tự khoá màn hình; thông báo cục bộ nhắc; banner "Tiếp tục xuất (3/12 xong)" khi mở lại; gợi ý cắm sạc; tiến độ + ETA rõ |
| Phiên VideoToolbox tạo lại sau khi về foreground có SPS/PPS khác | Phải làm lại item đang dở | S7 mục 3; clip HL ngắn nên làm lại rẻ |
| Người dùng vuốt tắt app / iOS tắt app khi đang tạm dừng | Không có thông báo, job `interrupted` | Checkpoint + **hộp thoại "Tiếp tục / Huỷ"** ở lần mở sau (job chờ quyết định — chốt 2026-12-07, bước 12a) |
| GPU/EGL nền trên Mali (S20 FE) có thể lỗi | Android không xuất ngầm được trên máy đó | `paused(resources_lost)` + thông báo; S7 mục 8. Không có đường CPU dự phòng |
| Dung lượng: đoạn tạm + file cuối | ≈ 1× file + 1 đoạn | Ước tính dung lượng cả job lúc submit (F-023 ×1,5) |

## 9. Các phương án đã cân nhắc

| Phương án | Kết luận |
|---|---|
| **A. Chỉ tạm dừng/tiếp tục khi quay lại app (mọi iOS) + job checkpoint theo đoạn (CHỌN — chốt 2026-12-05)** | Chi phí thấp, một đường render; đổi lại iPhone phải giữ app mở khi xuất |
| B. `BGContinuedProcessingTask` + giữ nguyên đường GPU | **Không chạy trên iPhone** (không có GPU nền) |
| C. `BGContinuedProcessingTask` + đường CPU khi ở nền + job checkpoint theo đoạn (chọn ở bản đề xuất đầu) | **Đã cân nhắc, không chọn (2026-12-05)**: khả thi kỹ thuật trên iOS 26+ với tài khoản miễn phí, nhưng iPhone không có GPU nền nên **bắt buộc đường render CPU — 10–15 ngày công** + test, thêm một renderer bảo trì song song, rủi ro khác pixel GPU↔CPU, xuất nền chậm (ước 4–5× theo DTS), chỉ có trên iOS 26+; VideoToolbox ở nền chưa chắc → có thể phải dựa x264 (GPL). Chủ dự án chọn A |
| D. `AVAssetExportSession`/AVFoundation compositor thay engine khi ở nền | Hai pipeline khác nhau → preview ≠ export (trái ADR-001/NFR-08); AVFoundation compositor cũng dùng GPU |
| E. Giữ app sống bằng audio nền câm | Lạm dụng, GPU vẫn bị chặn; loại |
| F. Đẩy xuất sang máy tính/máy chủ | Trái "không máy chủ" + offline; loại |

## 10. Việc cần FE / DevOps / BA (ngoài phạm vi Dev BE) — sửa 2026-12-05

**Dev FE (plugin `autocut_native` + Flutter)**
1. iOS: theo vòng đời scene — `beginBackgroundTask` → `ac_engine_set_app_state(BACKGROUND)` → chờ observer `paused(app_background)` → hẹn thông báo cục bộ → `endBackgroundTask`; quay lại → huỷ thông báo, `set_app_state(FOREGROUND)`. `isIdleTimerDisabled` khi có job chạy. Xin quyền thông báo ở lần xuất đầu. Công bố file từ staging (Photos/Files). **Không** làm `BGTaskScheduler`/Live Activity.
2. Android: `ExportService` FGS (type theo API), notification channel + nút Tạm dừng/Huỷ, wake lock, `onTimeout`, `set_app_state(BACKGROUND_GRANTED)`, công bố file (MediaStore/SAF), xin `POST_NOTIFICATIONS`.
3. UI (cùng Designer): danh sách hàng đợi (trạng thái từng item, tiến độ tổng), **iPhone: thông điệp "Giữ app mở trong lúc xuất — rời app sẽ tạm dừng"** (đọc `capabilities.export.background.mode`), banner "Tiếp tục xuất (3/12 xong)" khi mở app có job `paused`, **hộp thoại "Tiếp tục / Huỷ" cho job `awaitingDecision:true`** (chốt 2026-12-07), **thông báo rõ khi đã chuyển sang encoder phần mềm** (sự kiện `AC_EVENT_EXPORT_ENCODER_FALLBACK` + dòng trong tổng kết — F-023, chốt 2026-12-07), gợi ý cắm sạc, tổng kết (xong/bỏ qua vì trùng tên/lỗi).
4. Dart: `ac_export_job_list` lúc khởi động để khôi phục UI.

**DevOps**
1. iOS: **không** cần Xcode 26 SDK cho tính năng này; **không** khai `BGTaskSchedulerPermittedIdentifiers`/`UIBackgroundModes` cho xuất. **Không** bật Data Protection mức `complete`.
2. AndroidManifest: quyền `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PROCESSING`, `FOREGROUND_SERVICE_DATA_SYNC`, `WAKE_LOCK`, `POST_NOTIFICATIONS`; `<service android:foregroundServiceType="mediaProcessing|dataSync">` (compileSdk ≥ 35).

**BA / PM** — đã làm 2026-12-05: F-023 mục 8a, F-063 mục 19, F-074, PRD rủi ro, Q-F074-5 (chấp nhận tạm dừng + tự tiếp tục trên iPhone). Chỉ tiêu tốc độ F-023 mục 6 áp cho foreground.

## 11. Spike S7 — Tạm dừng/tiếp tục xuất trên mobile (thu gọn 2026-12-05: ~2–3 ngày, trước 5–7)

Chi tiết bảng ở `spikes.md` §S7: chỉ còn kiểm pause/resume + checkpoint trên iPhone, phiên VideoToolbox khi quay lại foreground, Android FGS. Ứng dụng thử ký **Personal Team** trên iPhone 15 Pro Max, S20 FE.

## 12. Nguồn tham khảo (đọc 2026-12-05)

Apple (chính thức):
- BGContinuedProcessingTask — https://developer.apple.com/documentation/backgroundtasks/bgcontinuedprocessingtask
- BGContinuedProcessingTaskRequest — https://developer.apple.com/documentation/backgroundtasks/bgcontinuedprocessingtaskrequest
- Resources.gpu — https://developer.apple.com/documentation/backgroundtasks/bgcontinuedprocessingtaskrequest/resources/gpu
- Performing long-running tasks on iOS and iPadOS — https://developer.apple.com/documentation/backgroundtasks/performing-long-running-tasks-on-ios-and-ipados
- Entitlement Background GPU Access — https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.background-tasks.continued-processing.gpu
- WWDC25 "Finish tasks in the background" — https://developer.apple.com/videos/play/wwdc2025/227/
- Extending your app's background execution time — https://developer.apple.com/documentation/uikit/extending-your-app-s-background-execution-time
- Preparing your Metal app to run in the background — https://developer.apple.com/documentation/metal/preparing-your-metal-app-to-run-in-the-background
- ProcessInfo.beginActivity — https://developer.apple.com/documentation/foundation/processinfo/beginactivity(options:reason:)
- Supported capabilities (iOS) — https://developer.apple.com/help/account/reference/supported-capabilities-ios/ (không đọc được cột dấu tích qua công cụ — **cần mở trực tiếp để xác nhận**)

Apple Developer Forums (kỹ sư DTS, không phải tài liệu chính thức):
- GPU nền chỉ iPad (M3+) — https://developer.apple.com/forums/thread/797538 , https://developer.apple.com/forums/thread/802789
- Task nền chậm 4–5× trên iPhone — https://developer.apple.com/forums/thread/807957
- Background Modes là khoá Info.plist, không phải entitlement (trích từ kết quả tìm kiếm các thread về lỗi "provisioning profile doesn't include the UIBackgroundModes entitlement", ví dụ https://developer.apple.com/forums/thread/791736 — chưa đối chiếu từng câu)

Android (chính thức):
- Foreground service types — https://developer.android.com/develop/background-work/services/fgs/service-types
- Foreground service timeouts — https://developer.android.com/develop/background-work/services/fgs/timeout
- Long-running workers — https://developer.android.com/develop/background-work/background-tasks/persistent/how-to/long-running

Microsoft: SetProcessInformation (ProcessPowerThrottling) — https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-setprocessinformation

Bên thứ ba (bằng chứng gián tiếp, độ tin thấp):
- FFmpeg `videotoolboxenc: fix invalid session on iOS` (2018) — https://ffmpeg.org/pipermail/ffmpeg-cvslog/2018-June/114241.html
- react-native-continued-task DEVICE-QA (Personal Team dùng được, trừ GPU) — https://raw.githubusercontent.com/mahdidavoodi7/react-native-continued-task/master/docs/DEVICE-QA.md
