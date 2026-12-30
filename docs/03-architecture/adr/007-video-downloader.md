# ADR-007: Thành phần tải video từ link (F-062)

- Trạng thái: **Đã làm cho Windows (2026-12-30)** — bản đã làm và chỗ khác ADR này: [m3-link-download.md](../m3-link-download.md). Phần điện thoại vẫn là đề xuất
- Ngày: 2026-12-04 · Người viết: Dev BE
- Liên quan: F-062 (Should M3), F-002, NFR-05, NFR-09, PRD 5.3 (ngoài phạm vi), spike S5
- Sửa đổi r2 (2026-12-04): chủ dự án chốt — downloader mobile hỏng khi nền tảng thay đổi thì app **phát hiện lỗi loại "trình tải lỗi thời"**, báo rõ "cần cập nhật app, liên hệ người phụ trách", ghi log cho maintainer; sửa bằng **bản phát hành mới**; **không dựng máy chủ tải hộ** (phương án D bị loại). Thêm §Phát hiện "trình tải lỗi thời".

## Bối cảnh
- Chỉ **video công khai** (không đăng nhập, không cookie trình duyệt, không DRM, không vượt cơ chế bảo vệ); nguồn cam kết: YouTube (video, video ngắn dọc, VOD livestream đã kết thúc).
- Có trên **desktop và mobile**; điện thoại **chỉ tải qua Wi-Fi**; hàng đợi 2 mục song song; tạm dừng/tiếp tục/tiếp tục sau mất mạng/đóng app; huỷ ≤ 2 s.
- File kết quả phải import được bằng F-002 (MP4/MKV, H.264/HEVC, AAC); nếu chất lượng chọn chỉ có ở codec khác (VP9/AV1 cho ≥ 1440p, audio Opus) → chuyển đổi hoặc chọn luồng tương thích gần nhất và báo người dùng.
- **Cơ chế cập nhật khi nền tảng thay đổi** cho từng hệ điều hành là bắt buộc trong ADR.
- Quy tắc kiến trúc A4 (overview): **engine không truy cập mạng** → downloader nằm ở tầng Dart; engine chỉ làm phần media (probe, remux, chuyển đổi).

## Phương án

| Tiêu chí | A. yt-dlp (mọi nền tảng) | B. youtube_explode_dart (mọi nền tảng) | C. Kết hợp: yt-dlp desktop + youtube_explode_dart mobile | D. Máy chủ nội bộ chạy yt-dlp, app tải về từ máy chủ — **bị loại (chủ dự án, 2026-12-04)** |
|---|---|---|---|---|
| Ngôn ngữ / dạng | Python; có binary độc lập (PyInstaller) cho Windows/macOS | Thuần Dart | | Dịch vụ `services/` |
| Chạy trên iOS/Android | Rất khó: phải nhúng Python (+ runtime JS, xem dưới) — kích thước lớn, cập nhật mã lúc chạy trên iOS bị hạn chế | Có | Có | Có (app chỉ tải HTTP) |
| Độ bền khi YouTube đổi | Cao nhất: cộng đồng lớn, sửa nhanh (thường trong vài ngày) | Thấp hơn: ít người duy trì, sửa chậm hơn | Desktop cao, mobile thấp | Cao, sửa một chỗ |
| Yêu cầu phụ | Từ cuối 2025 yt-dlp cần **runtime JavaScript ngoài** (khuyến nghị Deno) để giải thử thách chữ ký YouTube — **cần kiểm chứng tại thời điểm spike**; cần ffmpeg để ghép video+audio (ta tự ghép bằng libavformat) | Không | | Máy chủ, băng thông, bảo trì |
| Chất lượng/codec | Mọi định dạng YouTube cung cấp | Luồng thích ứng (video/audio riêng); luồng H.264 (avc1) thường tới 1080p; ≥1440p chỉ VP9/AV1 | | Như A |
| Tiếp tục tải | Có (`--continue`, HTTP range) | Tự cài đặt bằng HTTP range | | Tự cài đặt |
| Giấy phép | Unlicense (mã); binary đóng gói kèm Python (PSF) và các thư viện khác; Deno MIT | BSD-3-Clause | | |
| Đặc tả F-062 mục 8 (chỉ gửi yêu cầu tới nền tảng nguồn + máy chủ cập nhật) | Đạt | Đạt | Đạt | **Trái** (link đi qua máy chủ nội bộ) → cần chủ dự án đồng ý |
| Cập nhật | Thay binary độc lập, không cần build app (desktop) | Phải phát hành bản app mới | Desktop độc lập; mobile theo kênh phát hành nội bộ | Chỉ cập nhật máy chủ |

## Quyết định đề xuất
**Phương án C (kết hợp)** sau một lớp trừu tượng Dart chung:

```mermaid
flowchart LR
  UI["UI F-062<br/>(hàng đợi, trạng thái, Wi-Fi-only)"] --> DM["DownloadManager (Dart)<br/>hàng đợi, retry 5/15/45 s,<br/>lưu trạng thái để tiếp tục"]
  DM --> IF["interface DownloadBackend<br/>analyze(url) · listFormats · download(range) · cancel"]
  IF --> YT["YtDlpBackend (Windows/macOS)<br/>Process: yt-dlp + Deno<br/>--no-cookies, -J, tải từng luồng"]
  IF --> YE["ExplodeBackend (iOS/Android,<br/>và dự phòng desktop)<br/>youtube_explode_dart + HTTP range"]
  DM --> NET["NetworkPolicy<br/>mobile: chỉ Wi-Fi<br/>(connectivity_plus)"]
  DM --> ENG["Engine API: ac_media_remux / ac_media_transcode<br/>ghép video+audio → MP4, kiểm F-002"]
  ENG --> POOL["Kho media dự án (F-002)"]
```

Chi tiết:
1. **Chọn luồng**: ưu tiên video `avc1` (H.264) + audio AAC (`mp4a`) cùng độ phân giải đã chọn → **remux** (không mã hoá lại, nhanh). Nếu chất lượng chọn chỉ có VP9/AV1 (≥ 1440p): tải rồi **chuyển mã** sang H.264 bằng encoder phần cứng (ADR-002) — báo trước thời gian; hoặc người dùng chọn 1080p H.264. Audio Opus → chuyển AAC. Quy tắc này hiện trên UI theo F-062 mục 3.
2. **Không đăng nhập, không cookie**: yt-dlp gọi với cấu hình cô lập (`--ignore-config`, không `--cookies-from-browser`); phân loại lỗi "riêng tư / hội viên / cần đăng nhập / giới hạn tuổi / livestream đang phát / nguồn đã thay đổi" từ mã/thông điệp lỗi của backend → mã lỗi chung của DownloadManager.
3. **Tiếp tục tải**: mỗi luồng tải vào file `.part` theo HTTP range; trạng thái hàng đợi lưu JSON trong `<AppData>/Autocut/downloads/`; mở lại app → "tạm dừng", tiếp tục từ byte đã có (URL luồng có thể hết hạn → phân tích lại link rồi tiếp tục theo byte nếu cùng định dạng/kích thước).
4. **Wi-Fi-only** do **app** kiểm soát (không dựa vào ràng buộc của HĐH vì "unmetered" ≠ Wi-Fi): theo dõi loại kết nối; mất Wi-Fi → tạm dừng ≤ 5 s, trạng thái "chờ Wi-Fi"; Wi-Fi trở lại → tiếp tục ≤ 30 s. Kiểm tra cập nhật cũng chỉ qua Wi-Fi.
5. **Mobile chạy nền**: Android — foreground service có thông báo; iOS — `URLSession` background cho phần tải HTTP thuần nếu dùng được với URL luồng (**cần kiểm chứng**), nếu không thì tạm dừng khi vào nền.
6. **Cập nhật khi nền tảng thay đổi**:

| Nền tảng | Cơ chế | Thời gian tới tay team |
|---|---|---|
| Windows/macOS | App kiểm tra phiên bản yt-dlp (+ Deno) mới **≤ 1 lần/ngày** và khi gặp lỗi "nguồn đã thay đổi"; tải từ **kho phát hành nội bộ** do DevOps dựng (mirror bản chính thức, đã kiểm checksum/chữ ký phát hành của yt-dlp), xác minh SHA-256 + chữ ký nội bộ, thay file nguyên tử, giữ bản cũ để quay lui; ≤ 2 thao tác người dùng | Vài giờ sau khi yt-dlp phát hành bản sửa (DevOps duyệt) |
| iOS | Không cập nhật mã riêng được → **bản app mới** qua kênh nội bộ (TestFlight internal / ad-hoc — DevOps) với youtube_explode_dart bản sửa | Phụ thuộc thư viện có bản sửa + quy trình phát hành nội bộ |
| Android | Như iOS (bản APK nội bộ); cài đè nhanh hơn iOS | Như trên |

   Dự phòng cho mọi trường hợp: tải bằng công cụ khác rồi import file (F-002) — đã ghi trong đặc tả.

   Trên mobile, khi thư viện tải hỏng do nền tảng thay đổi, app **không tự sửa được**: phát hiện và báo theo §Phát hiện "trình tải lỗi thời" bên dưới, maintainer sửa bằng bản app mới.
7. **Vị trí mã nguồn và chủ sở hữu**: downloader là logic "backend" viết bằng Dart. Đề xuất package riêng `packages/autocut_downloader/` ở gốc repo, **Dev BE sở hữu**, app dùng qua path dependency; UI F-062 do Dev FE. **Cần PM chốt** (vì không nằm trong `engine/` hay `app/`).

## Phát hiện "trình tải lỗi thời" (mọi nền tảng, trọng tâm mobile)

### Mã lỗi riêng
`DownloadErrorKind` (Dart, trong `packages/autocut_downloader/`) thêm loại **`extractorOutdated`** (mã hiển thị `DL-OUTDATED`), tách biệt với các loại hiện có:

| Loại | Ý nghĩa | Người dùng làm gì |
|---|---|---|
| `network` | Mất mạng, timeout, DNS | Tự thử lại (5/15/45 s) / chờ Wi-Fi |
| `private`, `membersOnly`, `loginRequired`, `ageRestricted`, `liveNotEnded`, `unavailable` | Video không thuộc phạm vi tải công khai | Chọn video khác |
| `sourceChanged` | Lỗi phân tích **chỉ ở video này**, các video khác vẫn tải được | Thử lại sau / tải bằng công cụ khác rồi import |
| **`extractorOutdated`** | Trình tải của **phiên bản app này** không còn hiểu được nền tảng (lỗi lặp lại trên cả video đối chứng) | **Cập nhật app** — liên hệ người phụ trách |

Không có mã lỗi engine mới: phần này nằm hoàn toàn ở tầng Dart (engine không truy cập mạng — A4).

### Cơ chế phát hiện
1. **Tín hiệu nghi ngờ** (từ backend): lỗi phân tích phản hồi (không tìm thấy dữ liệu player/manifest, thay đổi cấu trúc JSON/HTML), lỗi giải mã chữ ký/tham số `n`, lỗi "không có luồng phát được" với video công khai, hoặc **HTTP 403 lặp lại** trên URL luồng ngay sau khi phân tích thành công; trên desktop: mã lỗi/thông điệp "extractor"/"Unsupported"/"Sign in to confirm" từ yt-dlp. Bảng ánh xạ ngoại lệ → tín hiệu ghi trong mã, có unit test với phản hồi mẫu.
2. **Loại trừ lỗi mạng**: chỉ xét khi đang có kết nối và yêu cầu tới nền tảng trả về HTTP (không phải lỗi socket/timeout).
3. **Thử lại** theo lịch hiện có (5/15/45 s); vẫn lỗi cùng tín hiệu →
4. **Kiểm tra video đối chứng (canary)**: app gọi `analyze` trên 1–2 video công khai cố định của kênh team (ID cấu hình trong app, cập nhật theo bản phát hành). Canary cũng lỗi cùng tín hiệu → `extractorOutdated`; canary OK → `sourceChanged` (lỗi riêng video đó).
5. Khi đã xác định `extractorOutdated`: đánh dấu trạng thái downloader **"lỗi thời"** cho phiên bản app hiện tại (lưu cục bộ); các mục trong hàng đợi chuyển "tạm dừng — cần cập nhật app" (giữ phần đã tải để tiếp tục sau khi cập nhật); người dùng vẫn có nút "Thử lại" (đề phòng lỗi tạm thời phía nền tảng) — thử lại thành công thì xoá trạng thái lỗi thời. Trạng thái lỗi thời tự xoá khi phiên bản app thay đổi.
6. Desktop: trước khi báo `extractorOutdated`, app thử **cập nhật yt-dlp/Deno** từ kho phát hành nội bộ (mục 6 ở trên); chỉ báo "cần cập nhật app" nếu bản yt-dlp mới nhất vẫn lỗi.

### Báo cho người dùng
- Thông điệp (Designer quyết câu chữ cuối): **"Trình tải video của phiên bản app này đã lỗi thời do nền tảng thay đổi. Cần cập nhật app — vui lòng liên hệ người phụ trách."** + phiên bản app, phiên bản thư viện tải, mã `DL-OUTDATED`.
- Nút **"Sao chép thông tin lỗi"** và **"Gửi cho người phụ trách"** (mở bảng chia sẻ của HĐH / email với gói chẩn đoán đính kèm — không cần máy chủ).
- Gợi ý dự phòng: tải bằng công cụ khác rồi import file (F-002).

### Ghi log và kênh báo cho maintainer
- **Log cục bộ có cấu trúc**: `<AppData>/Autocut/logs/downloader.jsonl` (xoay vòng, giới hạn ~5 MB): thời điểm, phiên bản app + build, nền tảng/HĐH, backend + phiên bản (`youtube_explode_dart`/yt-dlp/Deno), loại lỗi, kiểu ngoại lệ, thông điệp đã **lọc** (bỏ query string của URL luồng vì chứa token/IP; không ghi cookie — vốn không dùng), mã HTTP, ID video (công khai của kênh team), kết quả canary.
- **Gói chẩn đoán**: nút "Gửi cho người phụ trách" đóng gói log 7 ngày gần nhất + thông tin phiên bản thành một file `.zip` để gửi qua kênh chat/email nội bộ — **kênh bắt buộc**, không phụ thuộc hạ tầng.
- **Tuỳ chọn** (cần DevOps/PM chốt, tuân NFR-06): nếu team đã có dịch vụ ghi lỗi nội bộ (crash reporting), gửi sự kiện không chứa dữ liệu cá nhân `downloader_outdated {appVersion, backend, backendVersion, platform, errorSignature}` để maintainer biết ngay mà không chờ người dùng báo.
- **Phát hiện chủ động** (đề xuất cho DevOps, thuộc `.github/`): job CI chạy hằng ngày bài test tích hợp `analyze` + tải vài giây trên video canary bằng đúng phiên bản `youtube_explode_dart` và yt-dlp đang phát hành → hỏng thì mở issue/cảnh báo cho maintainer, thường **trước** khi người dùng gặp.

### Sửa lỗi
- Maintainer (Dev BE sở hữu `autocut_downloader`): nâng phiên bản `youtube_explode_dart` có bản sửa; nếu thượng nguồn chậm → vá trong bản fork nội bộ (ghim commit, ghi `third-party.md`); phát hành bản app mới qua kênh nội bộ (DevOps).
- Bản app mới đổi phiên bản → trạng thái "lỗi thời" tự xoá, hàng đợi tiếp tục.
- Mục tiêu thời gian sửa: phụ thuộc thượng nguồn + chu kỳ phát hành nội bộ; ghi nhận trong S5 và vận hành.

## Hệ quả
- Engine chỉ thêm `ac_media_remux_start` và `ac_media_transcode_start` (xem engine-api.md §9).
- DevOps: đóng gói yt-dlp + Deno cho Windows/macOS (ký, notarize trên macOS — binary bên ngoài trong app bundle phải được ký), kho phát hành nội bộ có chữ ký.
- Kích thước app desktop tăng (yt-dlp độc lập + Deno: vài chục MB — đo trong S5).

## Rủi ro
| Rủi ro | Mức | Giảm thiểu |
|---|---|---|
| YouTube tăng cường chống tải (PO token, thay đổi giao thức phát) làm youtube_explode_dart hỏng lâu dài trên mobile | **Cao** | Theo dõi repo + CI canary hằng ngày; phát hiện `extractorOutdated` và báo rõ; fork vá nội bộ khi cần; dự phòng import file. **Không** dựng máy chủ tải hộ (chủ dự án đã quyết) — nếu hỏng kéo dài, mobile chấp nhận chỉ dùng dự phòng import |
| Phân loại nhầm: lỗi riêng video bị báo "lỗi thời" hoặc ngược lại | Trung bình | Bước canary; nút "Thử lại"; log để hiệu chỉnh bảng ánh xạ |
| Video canary bị gỡ/đổi trạng thái → báo nhầm | Thấp | 2 video canary, cần cả hai lỗi; cập nhật ID theo bản phát hành |
| Điều khoản nền tảng | Trung bình | Chỉ video công khai của kênh team có quyền; câu xác nhận trên UI (F-062); app nội bộ |
| Binary yt-dlp/Deno bị phần mềm diệt virus/Gatekeeper chặn | Trung bình | Ký số, notarize; whitelist nội bộ |
| Luồng chỉ có VP9/AV1 → chuyển mã lâu trên mobile | Thấp–TB | Mặc định chọn 1080p H.264; báo thời gian |

## Việc cần spike (S5)
1. yt-dlp + Deno (desktop): phân tích link ≤ 5 s, tải 1080p H.264+AAC, tiếp tục sau ngắt, phân loại lỗi video không công khai.
2. youtube_explode_dart (Android/iOS): cùng các bước; tỉ lệ thành công trên 20 link mẫu (video, short, VOD livestream) của kênh team.
3. Remux bằng engine → import F-002 thành công; đo thời gian so với công cụ tải phổ biến (F-062 ≤ 1,5×).
4. Kiểm tra hành vi Wi-Fi-only và chạy nền trên S20 FE, iPhone.
5. Phát hiện `extractorOutdated`: dựng bộ phản hồi mẫu "nền tảng đổi cấu trúc" (giả lập) + một phiên bản `youtube_explode_dart` cũ đã biết hỏng → app phải báo đúng `DL-OUTDATED`, không nhầm với lỗi mạng/video riêng tư; kiểm gói chẩn đoán không chứa token URL.
