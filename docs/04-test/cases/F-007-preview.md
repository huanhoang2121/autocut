# Test case — F-007 Preview & tua
Đặc tả: `docs/01-requirements/features/F-007-preview.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Đo khung rớt bằng bộ đếm hiệu năng của engine (overview A8).

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-007-01 | P1 | AC 1 | Dự án MS-01 + nhạc + 1 track audio bị tắt tiếng + 1 overlay bị ẩn (nếu có tính năng ẩn) | Bấm phát tại 3 vị trí, bấm giờ | Bắt đầu phát ≤ 500 ms; có hình + tiếng mọi track trừ track/clip tắt tiếng/ẩn. |
| TC-F-007-02 | P1 | AC 1 | Đang phát | Bấm dừng (quay màn hình 240 fps để đo) | Dừng ≤ 100 ms; playhead đứng tại khung đang hiển thị (số khung trên hình = số khung playhead). |
| TC-F-007-03 | P1 | AC 1 | Playhead 2 s trước cuối | Phát | Tự dừng ở cuối, không lặp lại từ đầu. |
| TC-F-007-04 | P1 | AC 1 | Desktop | Space | Phát/dừng (kể cả khi focus đang ở timeline; ghi lại khi focus ở ô nhập chữ). |
| TC-F-007-05 | P1 | AC 2 / NFR-02 | Dự án 1080p30: track chính MR-10 (4K60 H.264) hoặc MS-01 + 2 overlay + 5 text | Phát liên tục 60 s, đọc bộ đếm khung rớt | Rớt ≤ 5% (≤ 90/1800 khung) trên **từng** thiết bị; âm thanh không ngắt (nghe + log underrun nếu có). |
| TC-F-007-06 | P1 | AC 2 | MS-01 | Phát 60 s, quay màn hình + thu âm (hoặc engine log), đo lệch tại khung trắng/bíp | Lệch hình–tiếng ≤ 40 ms suốt quá trình. |
| TC-F-007-07 | P2 | AC 2 | Dự án nặng: 3 lớp 4K60 HEVC (MR-08/MR-10) | Phát trên S20 FE và i5 | Nếu không mượt: âm thanh vẫn liên tục, đồng bộ; preview có thể giảm độ phân giải; export sau đó không bị giảm chất lượng (ffprobe đúng độ phân giải). |
| TC-F-007-08 | P1 | AC 3 | MS-01 | Kéo playhead qua lại, dừng kéo, bấm giờ | Trong lúc kéo hình cập nhật liên tục; khung đúng hiện ≤ 200 ms sau khi ngừng kéo. Ghi chú (PM chốt 2026-12-10): đánh giá trên **giải mã phần cứng** (mặc định); đường dự phòng giải mã phần mềm được chấp nhận chậm hơn (đo 2026-12-10: max 328 ms) — chỉ ghi số, không tính fail. |
| TC-F-007-09 | P1 | AC 3 | MR-03 (1080p 4 giờ; cả MP4 và MKV, FLV MR-04) | Nhảy playhead 00:05:00 → 03:30:00 (nhập thời gian hoặc kéo), bấm giờ | Khung chính xác (đúng timecode in trên hình nếu có, hoặc so với khung trích bằng ffmpeg) ≤ 1 s. |
| TC-F-007-10 | P1 | AC 4 | MS-01 30fps, dự án 30fps; rồi dự án 25fps | Bấm tiến/lùi 1 khung 10 lần (desktop: mũi tên phải/trái) | Mỗi lần dịch đúng 1 khung theo fps dự án; số khung trên hình khớp. |
| TC-F-007-11 | P1 | AC 5 | Dự án 9:16, playhead 00:10 | Bật toàn màn hình; phát/dừng/tua; thoát | Đúng tỉ lệ 9:16 (không méo, có viền nếu màn hình ngang); thao tác được; thoát về đúng vị trí playhead hiện tại. |
| TC-F-007-12 | P1 | AC 6 | Dự án có crop, xoay, scale, text, 2 overlay | Chụp preview tại 5 mốc; export 1080p; trích khung cùng mốc | Bố cục, text, màu trùng khớp (lệch ≤ 2 px, SSIM tham khảo ≥ 0,95). |
| TC-F-007-13 | P1 | Quy tắc | Dự án 59:59 và 1:00:01 | Xem hiển thị thời gian | `mm:ss:ff` khi < 1 giờ; `h:mm:ss:ff` khi ≥ 1 giờ. |
| TC-F-007-14 | P1 | Quy tắc | Đang dừng | Đổi âm lượng, scale, text | Preview áp dụng ngay, không cần render. |
| TC-F-007-15 | P2 | Biên | Dự án có clip thiếu file ở giữa | Phát qua đoạn thiếu | Khung báo thiếu file, âm im lặng, không dừng phát. |
| TC-F-007-16 | P2 | Biên | Mobile đang phát | Có cuộc gọi đến; rút tai nghe; Desktop: rút tai nghe/đổi thiết bị âm thanh | Tự dừng phát. Desktop: ghi hành vi (không crash, không mất tiếng vĩnh viễn). |
| TC-F-007-17 | P2 | Biên | Mobile đang phát | Chuyển app sang nền rồi quay lại | Dừng phát; quay lại vẫn ở vị trí đúng. |
| TC-F-007-18 | P2 | Biên | MR-09 HEVC 10-bit / MR-12 trên máy không giải mã phần cứng | Phát, tua | Vẫn hiển thị (có thể chậm), không crash. |
| TC-F-007-19 | P3 | Độ bền | Dự án 4 giờ | Phát liên tục 2 giờ, theo dõi RAM | Không crash; RAM không tăng liên tục (rò rỉ) — tăng < 10% sau giờ đầu. |

Tự động hoá đề xuất: integration_test đọc bộ đếm khung rớt sau 60 s phát (TC-05) trên mỗi máy; ghi CSV vào báo cáo.
