# Test case — F-065 Tự học từ nhạy cảm
Đặc tả: `docs/01-requirements/features/F-065-tu-hoc-tu-nhay-cam.md` (Ready) · Mốc: M3 (Should; Phần B theo phát âm có điều kiện) · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: MR-01 (PewPew) — chuẩn bị 1 từ lóng/tục **không có** trong F-052 (ví dụ "vãi") xuất hiện ≥ 5 lần ở clip cũ và ≥ 5 lần ở clip mới cùng người nói; bộ Q-14 cho Phần B.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-065-01 | P1 | AC 1 | App mới cài | Kiểm cài đặt | "Tự học từ nhạy cảm" mặc định bật. |
| TC-F-065-02 | P1 | AC 1 | Clip đã quét F-053 | Tắt tay (F-054) "vãi" tại chỗ không có chỗ khớp F-053 | Tạo 1 ứng viên; click vẫn ≤ 300 ms; không có hộp thoại. |
| TC-F-065-03 | P1 | AC 1 | — | Tạo: vùng nhạc F-055; vùng F-053; vùng kéo tay 2,1 s; vùng trên đoạn im (không lời) | Không tạo ứng viên cho cả 4. |
| TC-F-065-04 | P1 | AC 1 | Đoạn đã có nhận dạng | Tắt tay | Văn bản = các từ có mốc ≥ 50% trong vùng. |
| TC-F-065-05 | P1 | AC 1 | Đoạn chưa nhận dạng | Tắt tay; bấm giờ đến khi ứng viên có văn bản | Nhận dạng nền vùng ± 2 s: ≤ 5 s desktop (i5, M1), ≤ 15 s mobile (S20 FE, iPhone); không ra chữ thì văn bản trống. |
| TC-F-065-06 | P2 | AC 1 | Clip đã tách giọng F-056 | Tắt tay; nghe mẫu âm | Mẫu âm bỏ đệm, ưu tiên thành phần giọng. |
| TC-F-065-07 | P1 | AC 1 | — | Tạo vùng tay rồi undo sau 5 s; tạo vùng rồi xoá sau 8 s; tạo rồi xoá sau 15 s | 2 trường hợp đầu huỷ ứng viên; sau 15 s ứng viên giữ. |
| TC-F-065-08 | P1 | AC 1 / F-051 quy tắc | Clip ≤ 2 s âm lượng 0,1% chứa từ | Tạo bằng split + âm lượng | Ghi ứng viên như vùng F-054. |
| TC-F-065-09 | P1 | AC 2 | 5 lần tắt tay "Vãi", "vãi", "VÃI" (NFC/NFD) | Xem gợi ý | 1 gợi ý, số lần gặp 5; tối đa 20 mẫu âm (thử 25 lần → còn 20). |
| TC-F-065-10 | P2 | AC 2 | Ứng viên văn bản rỗng | Xem gợi ý | Gợi ý riêng "chưa nhận ra chữ" (hoặc gộp theo âm khi có Phần B). |
| TC-F-065-11 | P1 | AC 2 | Tắt tay "đéo" mà F-053 bỏ sót | Xem gợi ý | Không gợi ý thêm mục; chỉ đề xuất thêm mẫu âm vào mục "đéo". |
| TC-F-065-12 | P1 | AC 3 | Có gợi ý mới | Xem màn danh sách từ cấm và kết quả quét F-053 | Có chỉ báo không chặn (số đếm). |
| TC-F-065-13 | P1 | AC 3 | Gợi ý "vãi" | Xem chi tiết; chạm nguồn | Văn bản sửa được, số lần gặp, nghe từng mẫu, nguồn (dự án, clip, thời điểm) nhảy tới được, ngày gặp gần nhất. |
| TC-F-065-14 | P1 | AC 3 | Gợi ý "vãi"; gợi ý "chưa nhận ra chữ" | Thêm thành mục mới (cờ dễ bắt nhầm, giữ mẫu); thử thêm gợi ý chưa có chữ | Mục mới nguồn "học được", có mẫu âm; gợi ý chưa có chữ bắt buộc nhập chữ hợp lệ (F-052 mục 2). Tuỳ chọn "không giữ mẫu âm" → mục không có mẫu. |
| TC-F-065-15 | P1 | AC 3 | Gợi ý "đeo" | Thêm làm biến thể của "đéo" | Thành biến thể; mẫu âm gắn mục "đéo". |
| TC-F-065-16 | P1 | AC 3 | Gợi ý X | Bỏ qua; tắt tay X lại 3 lần | Gợi ý + mẫu âm xoá; X vào danh sách bỏ qua; không gợi ý lại. |
| TC-F-065-17 | P2 | AC 3 | 10 gợi ý | Chọn nhiều → thêm; chọn nhiều → bỏ qua; "để sau" | Hàng loạt đúng; để sau giữ nguyên. |
| TC-F-065-18 | P1 | AC 3, 4 | Vừa thêm "vãi" | "So khớp lại" F-053 trên clip mới (không khởi động lại app) | Bắt được "vãi" như mục thường. |
| TC-F-065-19 | P1 | AC 3 | — | Rà mọi đường: tự học, nhập gói F-073, đồng bộ… | Không có đường thêm vào F-052 mà không qua duyệt (danh sách F-052 không đổi khi chưa duyệt). |
| TC-F-065-20 | P2 | AC 5 | Mục có ≥ 3 mẫu từ cùng người nói; clip mới cùng người nói mà khớp văn bản bỏ sót (Q-14) | Quét F-053 | Chỗ khớp nhãn "khớp theo phát âm (học được)", trạng thái cần xem; recall ≥ 70% trên chỗ bị bỏ sót, precision ≥ 70%. Không đạt → ghi kết quả, Phần B chuyển v2 (mẫu âm vẫn thu). |
| TC-F-065-21 | P2 | AC 5 | 500 mẫu âm | So thời gian quét có/không Phần B | Tăng ≤ 20%. |
| TC-F-065-22 | P1 | AC 6 | Có dữ liệu học | Mở "dữ liệu đã học" | Đủ: mục học được, số mẫu từng mục, tổng mẫu, tổng dung lượng, gợi ý chưa duyệt, danh sách bỏ qua. |
| TC-F-065-23 | P1 | AC 6 | — | Xoá 1 mẫu; xoá mọi mẫu 1 mục; xoá 1 gợi ý; xoá 1 dòng bỏ qua; xoá toàn bộ (chọn "giữ mục, chỉ xoá mẫu"; lần khác "xoá cả mục") | Mỗi thao tác đúng; có xác nhận. |
| TC-F-065-24 | P1 | AC 6 / NFR-06 | Ghi đường dẫn file mẫu âm trước khi xoá | Xoá; tìm file trên đĩa (desktop) / dung lượng app (mobile) | Không còn file mẫu (kể cả trong bộ đệm). |
| TC-F-065-25 | P1 | AC 6 | Tắt "tự học" | Tắt tay 5 từ; quét | Không ứng viên mới; dữ liệu cũ còn; mục đã thêm vẫn khớp. |
| TC-F-065-26 | P1 | NFR-05/06 | Chế độ máy bay; giám sát mạng | Toàn bộ luồng | Chạy offline; không gửi dữ liệu. |
| TC-F-065-27 | P2 | F-073 | Dự án có ứng viên | Xuất gói | Gói không chứa dữ liệu tự học/mẫu âm. |
