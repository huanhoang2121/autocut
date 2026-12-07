# Test case — F-002 Import video/ảnh/nhạc
Đặc tả: `docs/01-requirements/features/F-002-import-media.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Media mẫu xem `test-plan.md` mục 6. Trạng thái mọi case: **Chưa chạy**.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-002-01 | P1 | AC 1 | Mobile | Mở import | Mở được thư viện ảnh/video của hệ điều hành. |
| TC-F-002-02 | P1 | AC 1 | Desktop | 1) Import bằng hộp thoại chọn file. 2) Kéo thả 3 file vào cửa sổ. | Cả hai cách đều thêm file. |
| TC-F-002-03 | P2 | AC 1 (biên) | 201 file nhỏ (MS-07 sao chép) | Chọn 200 file; rồi chọn 201 file | 200: import được. 201: bị chặn hoặc báo giới hạn rõ ràng (AC không nói hành vi khi vượt — xem báo cáo BA). |
| TC-F-002-04 | P1 | AC 2 | Playhead ở giữa clip thứ 2 của track chính có 3 clip | "Thêm vào timeline" 3 file theo thứ tự chọn C, A, B | Kho media có 3 mục; trên track chính 3 clip chèn tại playhead theo đúng thứ tự C, A, B. (Ghi lại: playhead giữa clip thì clip có bị tách không — AC chưa nói.) |
| TC-F-002-05 | P1 | AC 2 | Ảnh JPG | Thêm ảnh vào timeline | Clip ảnh dài đúng 3,0 s (90 khung ở 30fps). |
| TC-F-002-06 | P1 | AC 2 | MA-01 (MP3) | Thêm file nhạc vào timeline | Clip nằm trên track audio, không nằm trên track chính. |
| TC-F-002-07 | P1 | AC 3 | MS-01 10 phút 1080p | Import, bấm giờ đến khi clip hiện trên timeline và bấm phát được | ≤ 3 s trên cả 4 thiết bị (ghi riêng). Ảnh thu nhỏ/sóng âm được phép tải dần. |
| TC-F-002-08 | P1 | AC 3 | MR-03 (3 giờ MP4; 4 giờ MKV) | 1) Import, bấm giờ. 2) Trong lúc import, bấm liên tục các nút giao diện. 3) Tua tới 02:59:00 và 03:59:00. | Clip hiện ≤ 10 s; giao diện phản hồi ≤ 200 ms suốt quá trình; tua tới mọi vị trí hiển thị đúng khung. |
| TC-F-002-09 | P1 | AC 3 | 50 file video | 1) Import 50 file. 2) Huỷ khi tiến độ ~20/50. | Hiển thị tiến độ "x/50"; sau huỷ, các file đã import xong được giữ lại, file đang dở không xuất hiện ở trạng thái hỏng. |
| TC-F-002-10 | P1 | AC 4 | MP4 H.264 1080p30, MP4 HEVC 4K30, MOV HEVC, 24/25/50/60fps (MS-03) | Import từng file, phát 10 s | Import thành công; màu đúng (so khung trích bằng ffmpeg), có tiếng, fps đúng. |
| TC-F-002-11 | P1 | AC 4 | MR-07 quay dọc rotation 90°, 180°, 270° | Import, xem preview, export | Hiển thị đúng hướng (dọc), tỉ lệ dọc được dùng cho fit/fill; export đúng hướng. |
| TC-F-002-12 | P1 | AC 4 | MS-04 và MR-11 (VFR 60 phút) | Đặt clip lên timeline, phát liên tục 60 phút (hoặc export rồi đo) | Lệch hình–tiếng ≤ 40 ms ở phút 0, 30, 60 (cách đo test-plan 7.4). |
| TC-F-002-13 | P1 | AC 4 | MS-08: JPG EXIF orientation 6, PNG trong suốt, HEIC, WebP, JPG 8000×8000 | Import từng ảnh | Thành công; ảnh EXIF xoay đúng; PNG giữ trong suốt (thấy nền canvas). |
| TC-F-002-14 | P1 | AC 4 | MA-01: MP3 mono 44,1 kHz, M4A stereo 48 kHz, WAV 48 kHz 24-bit | Import, phát | Thành công, tốc độ/cao độ đúng (không bị nhanh/chậm do sai sample rate). |
| TC-F-002-15 | P1 | AC 4 | MR-03 MKV 4 giờ 1080p60; MR-04 FLV 2 giờ không chỉ mục keyframe; MR-05 MKV 1440p30 HEVC; FLV audio MP3; MKV audio PCM | Import, tua tới 5 vị trí ngẫu nhiên, bấm giờ | Import thành công, đạt chỉ tiêu tốc độ như TC-07/08; tua tới mọi vị trí đúng khung. |
| TC-F-002-16 | P1 | AC 4 | File tải bằng F-062 (khi có) | Import | Luôn import được. (Chạy lại ở M3.) |
| TC-F-002-17 | P1 | AC 5 | Chọn cùng lúc: 2 file hợp lệ + ME-01 (thiếu moov) + ME-02 (0 byte, txt đổi đuôi) + ME-03 (DRM) + GIF động | Import | 2 file hợp lệ vào kho; danh sách lỗi hiện từng file với lý do: "file hỏng", "định dạng không hỗ trợ", "file được bảo vệ". Không crash. |
| TC-F-002-18 | P2 | AC 5 | MR-14 (8K, 120/240 fps) | Import trên từng thiết bị | Import được, hoặc báo lỗi rõ ràng; không crash/treo. Ghi kết quả từng máy. |
| TC-F-002-19 | P2 | AC 5 (biên) | MR-12 (VP9 WebM, AV1) | Import | Import được, hoặc báo "định dạng không hỗ trợ" rõ ràng. |
| TC-F-002-20 | P1 | AC 6 | Dự án có video, ảnh, audio | Mở kho media; kéo 1 video vào timeline 3 lần | Danh sách có ảnh thu nhỏ, loại, thời lượng; kéo nhiều lần tạo 3 clip. |
| TC-F-002-21 | P1 | AC 6 | File đã có trong kho | Import lại cùng file (cùng đường dẫn); import bản sao cùng nội dung ở đường dẫn khác | Cùng file: không tạo mục trùng. Bản sao khác đường dẫn: ghi hành vi (AC chưa định nghĩa "cùng file" — xem báo cáo BA). |
| TC-F-002-22 | P2 | Biên | MR-13 video không audio | Import, xem timeline | Import bình thường, không có sóng âm. |
| TC-F-002-23 | P2 | Biên | MR-06 MKV 2 luồng audio | Import, phát | Dùng luồng đầu tiên; có thông báo/ghi chú nhiều luồng (engine trả cảnh báo `multiple_audio_streams_using_first`). |
| TC-F-002-24 | P2 | Biên | Ảnh 50×50 | Import, đặt lên khung 9:16 | Import được, hiển thị theo fit của F-003. |
| TC-F-002-25 | P2 | Biên: quyền mobile | iOS: cấp quyền "Ảnh đã chọn"; Android 14: quyền một phần; từ chối hẳn | Mở import | Từ chối: hướng dẫn cấp quyền. Một phần: chỉ hiện file được phép. |
| TC-F-002-26 | P2 | Biên: bộ nhớ | Bộ nhớ gần đầy (ME-06) | Import video 10 phút | Vẫn import được; có cảnh báo không tạo được dữ liệu tạm. |
| TC-F-002-27 | P1 | Biên: tên file | ME-04 tên tiếng Việt + emoji; đường dẫn > 260 ký tự (Windows) | Import, phát, đóng/mở lại dự án | Import và phát được; tên hiển thị đúng dấu. |
| TC-F-002-28 | P2 | Quy tắc | MR-13 audio 5.1 | Import, export | Trộn xuống stereo, đủ các kênh (kênh giữa có mặt trong bản stereo). |
| TC-F-002-29 | P2 | Quy tắc | Desktop | Import file rồi kiểm thư mục dữ liệu app | Không sao chép file vào app (dung lượng thư mục app không tăng bằng kích thước file). |
| TC-F-002-30 | P2 | Mở (Q-F002-2) | MR-08 HDR 10-bit, MR-09 HEVC Main10 SDR | Import, preview, export | Ghi kết quả thực tế (màu có bị bạc/tối không). Chưa có AC — dùng để cung cấp dữ liệu cho BA. |
| TC-F-002-31 | P3 | Độ bền | Desktop | Đang import file 4 giờ thì rút USB chứa file | Không crash; file báo lỗi; file khác không bị ảnh hưởng. |

Tự động hoá đề xuất: ctest gọi `ac_media_probe_start` trên toàn bộ media mẫu, so với `manifest.json` (codec, kích thước, rotation, vfr, lỗi `UNSUPPORTED_FORMAT`/`CORRUPT_FILE`/`DRM_PROTECTED`).
