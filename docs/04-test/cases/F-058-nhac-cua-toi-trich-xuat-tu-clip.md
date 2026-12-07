# Test case — F-058 Nhạc của tôi + trích nhạc từ clip + danh sách nhạc bị cấm dùng chung
Đặc tả: `docs/01-requirements/features/F-058-nhac-cua-toi-trich-xuat-tu-clip.md` (Ready) · Mốc: M2 (giai đoạn 1 — xuất/nhập file; giai đoạn 2 đồng bộ dịch vụ: chưa kiểm) · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Cần ≥ 2 máy (A = Windows, B = Mac; thêm iPhone) để kiểm hợp nhất.

### A. Trích xuất & thư viện
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-058-01 | P1 | AC 1 | Clip trong dự án đã trim 10–70 s; file video 4 giờ chưa import | Mở trích xuất từ mỗi nguồn | Có sóng âm, nghe thử, in/out; clip dự án mặc định = phần đang dùng (10–70 s); file mới mặc định = toàn bộ. |
| TC-F-058-02 | P1 | AC 1 | — | Đặt in/out từng bước nhỏ nhất; đặt in 00:15,000 out 01:05,000 | Bước ≤ 10 ms; file trích dài 50,000 s (±10 ms). |
| TC-F-058-03 | P1 | AC 1 | — | Đoạn 0,9 s; 1,0 s; 60 phút; 60 phút 1 s | 1,0 s và 60 phút nhận; ngoài khoảng bị chặn. |
| TC-F-058-04 | P1 | AC 1 | — | Fade vào/ra 0, 100, 5000, 5100, 150 ms | 0–5000 bước 100 nhận; mặc định 0; fade áp đúng trong file trích (đo mức). |
| TC-F-058-05 | P1 | AC 1 | Nguồn `concert.mp4` | Lưu đoạn 00:15–01:05; chọn "thêm ngay vào dự án"; mở từ F-055 chọn "dùng làm nhạc thay thế" | Tên mặc định "concert.mp4 00:15–01:05", đổi tên được; thêm vào track audio tại playhead; từ F-055 chèn vào vùng. |
| TC-F-058-06 | P1 | AC 1 | 5 phút âm thanh | Trích, bấm giờ; huỷ giữa chừng lần 2 | Desktop ≤ 10 s (i5 và M1); mobile ≤ 30 s (S20 FE và iPhone); có tiến độ; huỷ không để lại mục hỏng. |
| TC-F-058-07 | P1 | AC 1 | Nguồn AAC 48 kHz stereo; WAV 44,1 kHz mono | Trích, kiểm file lưu (ffprobe) | Sample rate, kênh giữ nguyên; nghe không giảm chất lượng (ghi định dạng lưu Dev chọn). |
| TC-F-058-08 | P1 | AC 1 | Mục đã trích | Xoá/di chuyển video gốc; phát mục | Vẫn phát được. |
| TC-F-058-09 | P1 | AC 1 | Video không âm | Trích | Thông báo, không trích. |
| TC-F-058-10 | P2 | AC 1 | MR-06 nhiều track âm | Trích | Dùng track mặc định (theo F-002: luồng đầu). |
| TC-F-058-11 | P1 | AC 2 | File MP3 30 MB | Import vào Nhạc của tôi; xoá file gốc | Được sao chép; vẫn phát; hiển thị dung lượng chiếm dụng. |
| TC-F-058-12 | P1 | AC 3 | 10 mục từ nhiều nguồn | Xem danh sách; sắp xếp ngày/tên/thời lượng; tìm "tam su" và "Tâm sự" | Đủ cột (tên, thời lượng, nguồn, yêu thích, có ghi chú giấy phép); sắp đúng; tìm không dấu ra kết quả có dấu. |
| TC-F-058-13 | P1 | AC 3 | — | Lọc tất cả/yêu thích/từng nguồn | Lọc đúng. |
| TC-F-058-14 | P1 | AC 3 | — | Nghe thử; tua khi nghe | Bắt đầu ≤ 500 ms; tua được. |
| TC-F-058-15 | P1 | AC 3 | Mục đang dùng trong dự án P | Đổi tên; yêu thích; ghi chú giấy phép 500 và 501 ký tự; xoá (huỷ rồi xác nhận); mở P | 500 nhận, 501 chặn; xoá có hỏi; P vẫn phát được đoạn nhạc đó; tổng dung lượng hiển thị, giảm sau xoá (nếu Dev không giữ bản cho P). |
| TC-F-058-16 | P2 | AC 3 | 500 mục (script) | Mở danh sách | ≤ 1 s. |
| TC-F-058-17 | P1 | AC 3 | 5 mục | Cập nhật app lên bản mới (cài đè) | Thư viện còn nguyên. |
| TC-F-058-18 | P1 | AC 3 / NFR-06 | Giám sát mạng | Trích, import, nghe | Không có dữ liệu gửi đi. |
| TC-F-058-19 | P1 | AC 4 | — | Thêm từ thư viện vào dự án tại playhead; dùng 21 bài khác nhau rồi mở bộ chọn | Clip nhạc tại playhead; "dùng gần đây" hiện 20 bài mới nhất ở đầu. |
| TC-F-058-20 | P2 | AC 5 | App mới cài | Trích lần đầu; thêm file lần đầu | Hiện lưu ý đúng câu chữ. |

### B. Nhật ký nguồn & danh sách cấm (mục 6)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-058-21 | P1 | AC 6 | — | Nhập trường nguồn 0, 500, 501 ký tự; ngày tải; xuất nhật ký | 0–500 nhận; file UTF-8 có tên bài, nguồn, đường dẫn, ngày, trạng thái; mở đúng dấu trong trình soạn thảo. |
| TC-F-058-22 | P1 | AC 6 | Bài Y dùng trong dự án P | Đánh dấu Y bị khiếu nại (Facebook, ngày, ghi chú); mở bộ chọn F-055/F-018; mở P; export P | Y ẩn khỏi bộ chọn; không thêm được vào dự án mới; mở P và export P hiện "Dự án dùng nhạc đã bị khiếu nại: Y" + thao tác thay nhạc; file Y xoá khỏi thư viện, bản ghi còn trong nhật ký trạng thái cấm. |
| TC-F-058-23 | P1 | AC 6 | Y bị cấm | Import lại file Y (cùng tên + nghệ sĩ); import file Y đổi tên (cùng nội dung) | Cảnh báo, mặc định không thêm (đổi tên: chặn nếu Dev có dấu vân tay; ghi lại). |
| TC-F-058-24 | P1 | AC 6 | App mới cài | Xem danh sách cấm | Có "Upbeat Music" – The_Mountain và "Vlog Sunny Travel Diary" – alex-morgan, thời điểm 03/12/2026, người "Mặc định của app". |

### C. Dùng chung team bằng xuất/nhập file (mục 7, 7a, 7b, 7c)
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-058-25 | P1 | AC 7 | Máy A có 30 bản ghi (5 cấm, có lịch sử) | Xuất file; mở bằng trình soạn thảo | UTF-8, đọc/sửa được; đủ trạng thái, thời điểm (UTC), người, máy, lịch sử từng bản ghi. |
| TC-F-058-26 | P1 | AC 7 | Máy B có 10 bản ghi (3 trùng với A) | Nhập file của A | Thêm 27, cập nhật 3; không xoá bản ghi nào của B; tổng kết đúng: thêm, cập nhật, số bài mới bị cấm, số được gỡ cấm, số xung đột, số dòng lỗi. |
| TC-F-058-27 | P1 | AC 7 | File sửa tay có 2 dòng hỏng; file UTF-16; file ảnh đổi đuôi | Nhập | File có dòng hỏng: nhập phần đúng, tổng kết liệt kê số dòng lỗi. File UTF-16/ảnh: báo lỗi, dữ liệu không đổi. |
| TC-F-058-28 | P2 | AC 7 | File định dạng cũ (không có thời điểm) chứa X "bình thường"; máy có X "cấm" có thời điểm | Nhập | X vẫn cấm (bản ghi thiếu thời điểm coi là cũ hơn). |
| TC-F-058-29 | P1 | AC 7 | Máy B có bài Z trong Nhạc của tôi; file A có Z bị cấm | Nhập | Z thành cấm ngay: ẩn khỏi bộ chọn, dự án dùng Z cảnh báo. |
| TC-F-058-30 | P2 | AC 7 | 1.000 bản ghi × 50 lịch sử | Xuất; nhập; bấm giờ | Mỗi chiều ≤ 2 s. |
| TC-F-058-31 | P2 | AC 7 | iOS, Android | Xuất qua chia sẻ hệ thống; nhập qua trình chọn file | Hoạt động. |
| TC-F-058-32 | P2 | AC 7 | — | Nhập file; xem màn danh sách cấm | Hiện thời điểm nhập file gần nhất. |
| TC-F-058-33 | P1 | AC 7a | Tên người dùng chưa đặt; tài khoản HĐH "huan" | Cấm bài lần đầu | Ô tên điền sẵn "huan", sửa được; lưu; lần sau không hỏi lại. |
| TC-F-058-34 | P2 | AC 7a | Tài khoản HĐH tên 60 ký tự; máy không cung cấp được tên (giả lập/mobile) | Cấm lần đầu | 60 → cắt 50, sửa được; không có tên → bắt buộc nhập 1–50. |
| TC-F-058-35 | P2 | AC 7a | Đã có lịch sử với tên cũ | Đổi tên người dùng; cấm bài khác | Lịch sử cũ giữ tên cũ; thay đổi mới dùng tên mới. Tên thiết bị tự lấy, sửa được. |
| TC-F-058-36 | P1 | AC 7a | Bài X cấm | Gỡ cấm: xem hộp xác nhận; nhập lý do 500/501 ký tự; huỷ; lặp và xác nhận; bấm giờ | Hộp có tên bài, nền tảng/ngày khiếu nại, người cấm gần nhất, câu thông báo đúng; huỷ không đổi gì; xác nhận: "đã gỡ cấm", ghi thời điểm/người/máy/lý do; X không còn bị chặn nhập; dự án dùng X hết cảnh báo; hiệu lực ≤ 1 s. Có trên iOS, macOS, Windows (Android khi có). |
| TC-F-058-37 | P1 | AC 7a | X đã gỡ cấm, file đã bị xoá khi cấm | Kiểm thư viện; import lại X | File không tự khôi phục; import lại nối với bản ghi cũ, giữ lịch sử. |
| TC-F-058-38 | P1 | AC 7a | X đã gỡ cấm | Cấm lại | Được; lịch sử thêm mục mới. |
| TC-F-058-39 | P1 | AC 7b | Máy A cấm X lúc 10:00; máy B gỡ cấm X lúc 11:00, xuất file | Máy A nhập file B | X "đã gỡ cấm" trên A. |
| TC-F-058-40 | P1 | AC 7b | Máy B gỡ cấm X 11:00; máy A cấm lại X 12:00, xuất | Máy B nhập file A | X "cấm" trên B. |
| TC-F-058-41 | P1 | AC 7b | — | Nhập cùng file 2 lần | Kết quả không đổi; lịch sử không nhân đôi. |
| TC-F-058-42 | P1 | AC 7b | 2 bản ghi X cùng thời điểm tới giây, A cấm, B gỡ cấm (đặt giờ máy) | Nhập | X "cấm"; xung đột ghi trong tổng kết. |
| TC-F-058-43 | P2 | AC 7b | File có bản ghi thời điểm muộn hơn giờ máy nhập 25 giờ; và 23 giờ | Nhập | 25 giờ: vẫn hợp nhất theo quy tắc + liệt kê cảnh báo "thời điểm bất thường — kiểm tra". 23 giờ: không cảnh báo. |
| TC-F-058-44 | P2 | AC 7b | Bản ghi X khác nguồn/ghi chú giữa 2 máy | Nhập | Trường khác lấy theo bản ghi mới nhất; không xoá bản ghi. |
| TC-F-058-45 | P1 | AC 7c | X có 4 lần đổi trạng thái trên 2 máy | Xem lịch sử X sau hợp nhất | Đủ mục (thời điểm, người, máy, trạng thái, nền tảng/ngày khiếu nại, lý do), sắp theo thời điểm, không trùng; không có thao tác sửa/xoá lịch sử. |
| TC-F-058-46 | P2 | AC 7 | Giám sát mạng | Xuất/nhập | Hoạt động offline; chỉ file văn bản, không có file nhạc trong file xuất. |

### D. Quy tắc, biên
| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-058-47 | P2 | Biên | Đang nhập file có bản ghi cấm X mới hơn | Gỡ cấm X cùng lúc | Kết quả theo mới nhất thắng; tổng kết báo X. |
| TC-F-058-48 | P2 | Biên | Bộ nhớ gần đầy | Trích 60 phút | Dừng, báo rõ, không tạo mục hỏng. |
| TC-F-058-49 | P2 | Biên | Nguồn VFR MR-11 | Trích 10 phút | Đoạn trích theo thời gian âm thanh nguồn (bíp đúng thời điểm). |
| TC-F-058-50 | P3 | Biên | — | Lưu 2 mục cùng tên | Mục 2 có hậu tố "(2)". |
| TC-F-058-51 | P2 | Biên | Clip 2x trong dự án, có vùng tắt tiếng | Trích từ clip | Trích âm nguồn ở 1x (ghi rõ trên màn hình); âm gốc, không áp vùng tắt tiếng. |
| TC-F-058-52 | P1 | Quy tắc / NFR-07 | — | Trích từ file | SHA-256 file nguồn không đổi. |
