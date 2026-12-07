# Test case — F-056 Tách nhạc khỏi giọng nói (AI offline)
Đặc tả: `docs/01-requirements/features/F-056-tach-nhac-khoi-giong-noi.md` (Ready) · Mốc: M3 (Should, **có điều kiện** — spike → vòng tối ưu → mới quyết lùi v2) · Nền tảng: iOS, macOS, Windows (chính), Android (phụ; mobile có thể chỉ desktop — Q-15b)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: **bộ tổng hợp MA-02** (giọng Việt sạch + nhạc không lời + nhạc có lời + tiếng game, nhạc ở −6/−12/−18 dB so giọng; có stem riêng), **bộ thật Q-16** (≥ 20 clip highlight có nhạc bản quyền — chủ dự án chọn), MS-01 (đồng bộ). Cách đo: `test-plan.md` 7.7, 8.1.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-056-01 | P1 | AC 1 | Clip video có âm, clip audio | Áp cho cả clip; áp cho 2 vùng (kéo chọn, đánh dấu đầu–cuối) | Đều áp được. |
| TC-F-056-02 | P1 | AC 1 | — | Vùng 0,9 s; 1,0 s; 2 vùng chồng/chạm | 0,9 s bị chặn (hoặc nới — ghi lại); 1,0 s nhận; chồng/chạm gộp. |
| TC-F-056-03 | P1 | AC 1 | 3 clip chọn | Áp dụng; undo | Cùng thiết lập; xếp hàng lần lượt; 1 undo. |
| TC-F-056-04 | P1 | AC 1 | Clip 60 s từ nguồn 3 giờ | Áp dụng; đo thời gian + log | Chỉ xử lý ~64 s. |
| TC-F-056-05 | P2 | AC 1 | Ảnh, text, video không tiếng | Tìm thao tác | Không khả dụng. |
| TC-F-056-06 | P1 | AC 2 | — | Kiểm 3 thiết lập sẵn và mặc định; chỉnh mức 0/5/100, 7 | "Bỏ nhạc" 100/0/100 mặc định; "Chỉ giữ giọng" 100/0/0; "Giảm nhạc" 100/20/100; bước 5%. |
| TC-F-056-07 | P1 | AC 2 | Clip đã xử lý, đang phát | Kéo mức Nhạc 0 → 50; bấm giờ; undo | Nghe thay đổi ≤ 300 ms, không xử lý lại; 1 undo khi thả tay. |
| TC-F-056-08 | P2 | AC 2 | — | Đặt 100/100/100, so với âm gốc (đảo pha) | Ghi mức sai khác đo được (không chặt). |
| TC-F-056-09 | P1 | AC 3 | Clip 10 phút | Bắt đầu | Hiện ước tính trước khi chạy, hỏi xác nhận nếu > 2 phút; tiến độ %, còn lại, huỷ. |
| TC-F-056-10 | P1 | AC 3 | Đang xử lý | Huỷ | Dự án không đổi (hiệu ứng không thêm / về trạng thái trước). |
| TC-F-056-11 | P1 | AC 3 | Đang xử lý | Phát preview, thao tác clip khác | Được; clip đang xử lý phát âm gốc + chỉ báo "đang tách nhạc". |
| TC-F-056-12 | P2 | AC 3 | Đang xử lý | Trim/xoá clip đang xử lý | Huỷ/điều chỉnh; không crash, không áp sai vị trí. |
| TC-F-056-13 | P2 | AC 3 | Mobile đang xử lý | Chuyển nền rồi quay lại | Tiếp tục hoặc báo chạy lại. |
| TC-F-056-14 | P2 | AC 3 | Desktop đang xử lý | Đóng app; mở lại dự án | Hiệu ứng "chưa xử lý xong", chạy tiếp được. |
| TC-F-056-15 | P1 | AC 4 | Clip đã xử lý, đang phát | Bật/tắt "so sánh với gốc" nhiều lần (quay màn hình + thu âm loopback) | Chuyển tại đúng vị trí, ≤ 150 ms, không dừng, không lệch. Desktop có phím tắt. |
| TC-F-056-16 | P1 | AC 4 | — | Solo Giọng / Nhạc / Còn lại; export | Nghe riêng được; export không bị ảnh hưởng. |
| TC-F-056-17 | P2 | AC 4 | Vùng 5 s; vùng 20 s | Nghe thử vùng | 2 s trước → 2 s sau; vùng > 10 s như F-055 mục 7. |
| TC-F-056-18 | P1 | AC 5 | Vùng tách trên MA-02 | Export; phân tích mép | Trộn chuyển 200 ms nằm ngoài vùng (trong vùng nhạc đã bỏ đầy đủ); chỉnh 0–1000 bước 50; không bước nhảy > 6 dB giữa 2 mẫu; không click. |
| TC-F-056-19 | P1 | AC 6 | Âm 90 s và 10 phút | Xử lý, bấm giờ trên từng máy | 90 s: ≤ 45 s desktop (i5, M1), ≤ 3 phút mobile (S20 FE, iPhone). 10 phút: ≤ 5 phút desktop, ≤ 20 phút mobile (hoặc mobile báo không hỗ trợ nếu chốt Q-15b). |
| TC-F-056-20 | P2 | AC 6 | 30 phút desktop / 10 phút mobile; vượt 1 phút | Xử lý | Trong giới hạn chạy được; vượt: báo + gợi ý chia nhỏ. |
| TC-F-056-21 | P1 | AC 7 | Bộ tổng hợp, thiết lập "Bỏ nhạc" | Xuất, đo bằng stem | Nhạc còn lại giảm ≥ 20 dB (không lời), ≥ 15 dB (nhạc đệm của nhạc có lời) trong ≥ 90% mẫu; mức giọng lệch ≤ ±1 dB; ghi chỉ số độ sạch giọng (thước đo Dev chọn trong ADR). |
| TC-F-056-22 | P1 | AC 7 | Bộ thật Q-16 (≥ 20 clip) | Chủ dự án + ≥ 2 người nghe đánh giá mù | ≥ 80% clip "giọng rõ, dùng được để đăng"; ≤ 10% clip lỗi rõ (méo, "tiếng nước", khuyết). |
| TC-F-056-23 | P1 | AC 7 | MS-01 (bíp + khung trắng) trộn nhạc | Tách, export; đo lệch bíp so gốc ở đầu/giữa/cuối | Lệch ≤ 5 ms toàn clip. |
| TC-F-056-24 | P1 | AC 8 | Clip có hiệu ứng | Di chuyển, split, trim, 2x, nhân bản, tách audio, xoá/undo | Hiệu ứng/vùng đi theo như F-051 mục 7; đổi tốc độ không xử lý lại. |
| TC-F-056-25 | P1 | AC 8 | Clip đã xử lý | Trim kéo dài ra ngoài phần đã xử lý | Phần mới phát âm gốc, chỉ báo "chưa tách nhạc", có "xử lý phần còn thiếu". |
| TC-F-056-26 | P1 | AC 8 | — | Đóng/mở dự án; xem dung lượng đệm; dọn đệm, mở lại | Không xử lý lại khi còn đệm; dọn đệm: hiệu ứng còn, hiện "cần xử lý lại". |
| TC-F-056-27 | P2 | AC 8 | 2 clip cắt chồng từ cùng nguồn | Áp cho cả hai | Phần trùng không xử lý lại (thời gian clip 2 ngắn hơn rõ). |
| TC-F-056-28 | P1 | AC 9 | — | Mỗi thao tác (áp, đổi mức, thêm/xoá/kéo vùng, gỡ); undo rồi redo áp dụng | Mỗi thao tác 1 undo; redo không phải xử lý lại; gỡ → âm gốc (đảo pha ≤ −60 dB). |
| TC-F-056-29 | P1 | AC 10 | Đã xử lý xong | Export, so preview | Khớp mức thành phần; mép ±5 ms. |
| TC-F-056-30 | P1 | AC 10 | Còn clip chưa xử lý xong | Export | Hỏi: chờ (mặc định) / xuất âm gốc phần chưa xử lý (có cảnh báo nhạc bản quyền) / huỷ. |
| TC-F-056-31 | P1 | AC 11 | Cài mới, chưa từng có mạng; giám sát mạng | Tách | Chạy, không tải mô hình, không gửi dữ liệu. |
| TC-F-056-32 | P2 | AC 11 | Xoá/hỏng tệp mô hình trong thư mục app (desktop); đầy bộ nhớ | Tách | Báo "cần cài lại/cập nhật app"; đầy bộ nhớ báo rõ; không crash. |
| TC-F-056-33 | P2 | AC 11 | Thiết bị dưới cấu hình Dev xác định (nếu có) | Mở tính năng | Hiện nhưng báo không hỗ trợ. |
| TC-F-056-34 | P2 | AC 12 | Dùng lần đầu | Áp dụng | Lưu ý như F-055 + câu "Kết quả tách có thể còn sót nhạc…". |
| TC-F-056-35 | P1 | Liên quan F-051 4b | Có F-056 | Chạy lại TC-F-051-29…34 | "Chỉ giọng" đạt chỉ tiêu F-051 (giọng −20 dB, nhạc ±2 dB). |
