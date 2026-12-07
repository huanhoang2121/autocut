# Test case — F-055 Tắt/giảm/thay nhạc theo vùng
Đặc tả: `docs/01-requirements/features/F-055-tat-tieng-nhac-theo-vung.md` (Ready) · Mốc: M2 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: MR-02 (livestream game có nhạc), MS-06, MA-01, MA-05. Đo âm: `test-plan.md` 7.7.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-055-01 | P1 | AC 1 | Clip MR-02 | Kéo chọn khoảng trên sóng âm, chọn mục đích "nhạc" | Tạo vùng nhạc trên clip. |
| TC-F-055-02 | P1 | AC 1 | — | Đánh dấu điểm đầu 00:12:10, điểm cuối 00:31:00 (desktop: phím tắt); lặp lại theo thứ tự ngược | Vùng 12,10–31,00 s; thứ tự ngược được đổi chỗ, cùng kết quả. |
| TC-F-055-03 | P1 | AC 1 | 2 clip liền nhau | Chọn khoảng trải qua 2 clip; undo | Mỗi clip 1 vùng cùng thiết lập; 1 undo xoá cả 2. |
| TC-F-055-04 | P1 | AC 1 | Video không tiếng, ảnh, text | Thử tạo | Không tạo được. |
| TC-F-055-05 | P1 | AC 1 | — | Kéo chọn 0,3 s mục đích nhạc; chọn 0,3 s sát mép clip | Nới thành 0,5 s quanh khoảng chọn, có thông báo; sát mép thì cắt theo mép (ghi lại: khi đó < 0,5 s hay dịch vào trong — AC chưa rõ). |
| TC-F-055-06 | P1 | AC 1 | Vùng "từ cấm" kiểu piu, Chỉ giọng | Đổi mục đích sang "nhạc"; undo | Giữ vị trí; kiểu đổi sang kiểu hợp lệ (ghi lại piu → gì; AC chưa nêu kiểu đích), phạm vi thành toàn bộ, fade theo quy tắc nhạc; 1 bước undo. |
| TC-F-055-07 | P1 | AC 2 | Vùng nhạc | Xem kiểu xử lý | Chỉ có Tắt hẳn (mặc định) và Giảm; không có "piu", không có Chỉ giọng. |
| TC-F-055-08 | P1 | AC 2 | Vùng nhạc Tắt hẳn trên MR-02 | Export, `astats` trong vùng (trừ fade) | ≤ −90 dBFS. |
| TC-F-055-09 | P1 | AC 2 | Kiểu Giảm 10%; 0%; 50%; 55% | Export, so mức trong/ngoài | 10% ≈ −20 dB (±0,5); bước 5%; 55% chặn; hiện lưu ý "nhạc giảm nhỏ vẫn có thể bị nhận diện". |
| TC-F-055-10 | P1 | AC 2 | 4 vùng nhạc | Đổi kiểu/mức; undo | Áp cả 4; 1 undo. |
| TC-F-055-11 | P1 | AC 3 | Sine −6 dBFS, vùng 10,00–20,00 s, fade 300 ms, Tắt hẳn | Export WAV; đo mức tại 9,70; 10,00; 20,00; 20,30 s; kiểm bước nhảy mẫu | 9,70 = mức gốc; 10,00 và 20,00 ≤ −90 dBFS; 20,30 về mức gốc; không bước nhảy > 6 dB giữa 2 mẫu. |
| TC-F-055-12 | P1 | AC 3 | — | Fade 0, 50, 2000, 2050, 75 ms; đổi mặc định ứng dụng | 0–2000 bước 50 nhận; ngoài/khác bước chặn; vùng mới theo mặc định mới. |
| TC-F-055-13 | P2 | AC 3 | Vùng cách mép clip 100 ms, fade 300 ms | Export | Fade cắt tại mép clip; clip kề không bị ảnh hưởng. |
| TC-F-055-14 | P2 | AC 3 | 2 vùng nhạc cách 400 ms, fade 300 ms | Export | Không có bước nhảy mức âm. |
| TC-F-055-15 | P1 | AC 4 | 2 vùng nhạc chồng | Tạo/kéo chồng | Gộp 1; fade theo vùng vừa tạo/kéo. |
| TC-F-055-16 | P1 | AC 4 | Vùng nhạc Giảm 20% chồng vùng từ cấm Tắt hẳn; vùng nhạc Tắt hẳn chồng vùng từ cấm "piu"; vùng nhạc Giảm 20% chồng vùng từ cấm Giảm 10% | Export, đo phần chồng | Không gộp. (a) Tắt hẳn. (b) Tắt hẳn + "piu" vẫn phát. (c) 10%. |
| TC-F-055-17 | P1 | AC 5 | Vùng nhạc vừa tạo; clip đã tách nhạc F-056 (M3) | Tìm "thay nhạc" | Có ngay tại vùng / tại khoảng đã tách. |
| TC-F-055-18 | P1 | AC 5 | Đã dùng nguồn "Trích từ clip" lần trước | Bấm "thay nhạc" | Bộ chọn có: Nhạc của tôi, Trích từ clip, Thư viện online (chưa có F-059/mất mạng: chỉ nhạc đã tải hoặc ẩn), Import file; mở ở nguồn dùng gần nhất. |
| TC-F-055-19 | P1 | AC 5 | Vùng 10,00–30,00 s, fade 300 ms; track audio 1 bận tại thời điểm đó | Chọn bài 60 s; undo | Clip audio trên track trống gần nhất (hoặc track mới), bắt đầu đúng mép đầu (0 khung lệch), dài 20 s, fade vào/ra 300 ms, âm lượng 100%; 1 undo xoá cả vùng (nếu vừa tạo) và clip. |
| TC-F-055-20 | P1 | AC 5 | Vùng 20 s; nhạc 8 s | Chèn; rồi bật "lặp lại" | Mặc định: phát 8 s rồi fade ra tại cuối file. Lặp: lấp đủ 20 s, điểm nối crossfade 100 ms (không click). |
| TC-F-055-21 | P2 | AC 5 | Vùng kiểu Giảm | Thay nhạc | Cho phép, có lưu ý; export có cả nhạc gốc nhỏ + nhạc thay thế. |
| TC-F-055-22 | P1 | AC 5 | Đã chèn nhạc thay thế | Trim/di chuyển/âm lượng/xoá clip nhạc; dịch clip nguồn 2 khung | Thao tác như clip audio thường; dịch clip nguồn: clip nhạc không theo; danh sách vùng hiện "nhạc thay thế lệch vùng" khi lệch > 1 khung (lệch 1 khung: không cảnh báo). |
| TC-F-055-23 | P2 | AC 5 | Clip nhạc thay thế có lời chửi (file tự chuẩn bị) | Quét F-053 (M3) | Clip nhạc thay thế bị bỏ qua mặc định. *(Chạy ở M3.)* |
| TC-F-055-24 | P2 | AC 5 | Cài đặt mặc định | Import trực tiếp file trong "thay nhạc"; tắt cài đặt rồi import lại | Mặc định file vào "Nhạc của tôi"; tắt thì không. |
| TC-F-055-25 | P1 | AC 6 | Danh sách nhạc cấm có bài X (do thành viên khác cấm, đã nhập file F-058) | Mở bộ chọn; import trực tiếp file X | X không hiện; import X: cảnh báo, mặc định không chèn. |
| TC-F-055-26 | P1 | AC 7 | Vùng nhạc + vùng từ cấm | Xem timeline; lọc danh sách vùng | Phân biệt được; lọc tất cả/từ cấm/nhạc; vùng nhạc có cột thời điểm, độ dài, kiểu, có nhạc thay thế, cảnh báo lệch, nguồn tạo. |
| TC-F-055-27 | P1 | AC 7 | Vùng 5 s; vùng 20 s (có nhạc thay thế) | Nghe thử; bấm giờ; "nghe bản gốc" | 5 s: phát 2 s trước → 2 s sau. 20 s: 2 s trước → 3 s đầu, nhảy 3 s cuối → 2 s sau. Bắt đầu ≤ 500 ms. Có nghe bản gốc. |
| TC-F-055-28 | P2 | AC 8 | App mới cài | Tạo vùng nhạc lần đầu; chọn "không hiện lại"; tạo lần 2; mở màn hình trợ giúp | Lần đầu hiện lưu ý đúng câu chữ; lần 2 không hiện; trợ giúp vẫn xem được. |
| TC-F-055-29 | P1 | AC 9 | — | Mỗi thao tác (tạo, xoá nhiều, kéo mép, đổi kiểu/mức/fade, đổi mục đích, thay nhạc); undo | Mỗi thao tác 1 bước undo. |
| TC-F-055-30 | P1 | AC 9 | Vùng nhạc trên clip | Di chuyển/split/trim/2x/nhân bản/tách audio/xoá clip | Vùng đi theo như F-051 AC 7; fade theo thời gian timeline. |
| TC-F-055-31 | P1 | AC 9 | 10 vùng nhạc + 3 nhạc thay thế | Export; đo mép; so với preview | Mép lệch ≤ 5 ms; preview khớp export. |
| TC-F-055-32 | P1 | AC 9 | — | Đóng/mở lại dự án | Vùng nhạc + clip nhạc thay thế khôi phục đầy đủ. |
| TC-F-055-33 | P1 | Quy tắc | Clip có giọng + nhạc | Vùng nhạc Tắt hẳn | Cả giọng và game trong vùng cũng mất (đúng thiết kế); giao diện có thể hiện điều này và gợi ý F-056. |
| TC-F-055-34 | P1 | Quy tắc / NFR-05 | Chế độ máy bay | Tạo vùng, thay nhạc từ Nhạc của tôi, export | Hoạt động. |
| TC-F-055-35 | P2 | Biên | Clip nguồn tắt tiếng cả clip | Tạo vùng nhạc + thay nhạc | Tạo được; nhạc thay thế vẫn phát. |
| TC-F-055-36 | P2 | Biên | Đã chèn nhạc thay thế | Đổi tốc độ clip nguồn 2x | Vùng co theo; clip nhạc không đổi; cảnh báo lệch. |
| TC-F-055-37 | P2 | Biên | Đã chèn nhạc thay thế | Xoá clip nguồn; undo | Vùng xoá theo, clip nhạc còn; undo khôi phục vùng. |
| TC-F-055-38 | P2 | Biên | File nhạc hỏng / không hỗ trợ | Chọn làm nhạc thay thế | Lỗi theo F-002; không tạo clip; vùng vẫn giữ. |
| TC-F-055-39 | P2 | Biên | Nhạc 44,1 kHz mono trong dự án 48 kHz stereo | Thay nhạc, export | Phát/export bình thường, đúng cao độ (sine 440 Hz vẫn 440 Hz). |
| TC-F-055-40 | P3 | Biên | Vùng nhạc bao toàn bộ clip | Kiểm | Hợp lệ; không tự chuyển thành "tắt tiếng clip" F-014. |
