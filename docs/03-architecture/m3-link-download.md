# M3 — Tải video từ link (F-062)

> 2026-12-30. Mô tả phần đã làm. Quyết định chọn thành phần tải: [ADR-007](adr/007-video-downloader.md).

## 1. Phạm vi
- Windows. macOS dùng chung mã nguồn, trình tải nằm trong app nhưng chưa tải thử video nào trên Mac. Điện thoại: chỉ có câu báo, không có ô dán link.
- Chỉ video công khai trên YouTube, từng link một (tối đa 20 link/lần); không danh sách phát, không cả kênh.
- Chỉ lấy H.264 + AAC, tối đa 1080p: ghép lại, không mã hoá lại. Video có bản cao hơn mà app không mở được thì nói rõ trong hộp thoại.
- Không đăng nhập, không cookie trình duyệt, không máy chủ trung gian.

## 2. Các phần
| Phần | Ở đâu | Việc |
|---|---|---|
| Quy tắc | `app/lib/features/downloads/domain/` | nhận link, đọc câu trả lời của trình tải, phân loại lỗi, đặt tên tệp, trạng thái |
| Trình tải | `data/downloader.dart` | chạy `yt-dlp.exe`; giao diện `Downloader` để test thay bằng bản giả |
| Hàng đợi | `application/downloads_controller.dart` | chạy 1–3 video cùng lúc, tạm dừng, thử lại, ghép, việc sau khi tải |
| Màn hình | `presentation/` | hộp thoại link, cột "Đang tải", lịch sử, cài đặt, thanh dưới cùng |
| Ghép | engine `ac_media_remux_start` (ABI 0.16) | hình + tiếng → MP4; chỉ tiếng → M4A |

Trình tải tìm ở: biến môi trường `AUTOCUT_YTDLP`, `<app>/tools/yt-dlp/yt-dlp.exe`, `<app>/tools/yt-dlp.exe`, macOS `Resources/tools/yt-dlp_macos`. Không thấy thì app vẫn chạy, phần link báo "chưa kèm trình tải".

## 3. Một lượt tải
1. **Phân tích**: `-J`, có cấu hình cô lập (`--ignore-config`, không cookie). Câu trả lời được lưu để lượt tải không phải đọc lại.
2. **Tải** từng luồng vào `<thư mục tải>/.autocut-tai/<id>/`, có `.part` nên đi tiếp đúng byte đã dừng. Địa chỉ luồng hết hạn thì đọc lại một lần; kích thước luồng đã đổi thì bỏ phần dở, tải lại từ đầu.
3. **Ghép** bằng engine, rồi kiểm tra có tiếng và đủ thời lượng.
4. **Đặt tên**: `MMDDYYYY` theo ngày live giờ Việt Nam (trùng thì thêm giờ), hoặc theo tiêu đề. Không ghi đè.
5. **Sau khi tải**: thêm vào dự án đang mở và tự dựng talkshow chạy tự động; tạo dự án mới và làm thumbnail chờ người dùng bấm.

Mỗi lượt chạy có thư mục tạm riêng, xoá khi xong: tắt ngang trình tải để lại tệp tạm. App bị tắt thì trình tải tự dừng, mục đang tải thành "Tạm dừng" ở lần mở sau.

## 4. Lỗi
- **Mất mạng**: thử lại sau 5/15/45 giây, rồi chờ có mạng và tự đi tiếp.
- **Hết chỗ, không ghi được**: tạm dừng, giữ phần đã tải.
- **Video không tải được** (riêng tư, hội viên, giới hạn tuổi, đã xoá, đang phát, khu vực): mỗi loại một câu; không thử lại.
- **Trình tải lỗi thời**: chỉ báo khi lỗi thuộc loại không đọc được trang **và** một video công khai cố định cũng không đọc được **và** máy có mạng. Báo một lần, mọi mục chờ; app kèm trình tải phiên bản khác thì mở lại.
- Nhật ký cho người bảo trì: `<AppData>/logs/downloader.jsonl` (500 dòng cuối), không có địa chỉ luồng.

## 5. Dữ liệu
- `<AppData>/downloads/downloads.json` (+ `.prev`): hàng đợi và lịch sử, gồm thông tin truy vết của mục 6 F-062 (link, kênh, ngày đăng, lúc tải, xác nhận quyền hay kênh của team).
- Kênh của team, thư mục, chất lượng, số lượt cùng lúc, cách đặt tên: cài đặt của app trên máy đó.

## 6. Cập nhật trình tải
Sửa phiên bản và SHA-256 trong `scripts/fetch-ytdlp.ps1`, chạy nó, build lại app. App không tự tải bản mới.

## 7. Khác ADR-007 và chưa làm
- Mã nằm trong app, không tách gói `autocut_downloader`.
- Chưa kèm Deno. Bản yt-dlp hiện tại vẫn lấy được 1080p60 H.264 khi không có, nhưng báo cách này sẽ bị bỏ.
- Bản `yt-dlp.exe` một tệp mất 4–5 giây mỗi lần khởi động, nên phân tích mất 6–8 giây, lần đầu trong app đo được khoảng 15 giây (yêu cầu ≤ 5 giây). Bản giải nén sẵn khởi động nhanh hơn, chưa dùng.
- Chưa có: điện thoại, chuyển đổi VP9/AV1, kéo để đổi thứ tự (có "Tải trước"), job kiểm tra trình tải hằng ngày.
