# Test case — F-064 Bố cục nhiều vùng từ một clip gốc
Đặc tả: `docs/01-requirements/features/F-064-bo-cuc-nhieu-vung-tu-mot-clip.md` (Ready) · Mốc: M2 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Trạng thái mọi case: **Chưa chạy**. Dữ liệu: MS-05 (lưới định vị 1920×1080, thêm bản 2560×1440 và 4:3 1440×1080 cùng lưới %), MS-01 (số khung — kiểm đồng bộ lớp), MR-02, MR-05 (1440p60).

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-064-01 | P1 | AC 1 | Clip MS-05 trên timeline | Vào "khoanh vùng" | Preview hiện toàn bộ khung gốc tại playhead + các vùng đã có. |
| TC-F-064-02 | P1 | AC 1 | Clip đã crop F-013 vùng 480×270 | Tạo vùng đầu tiên; huỷ; lặp và xác nhận; undo | Hỏi xác nhận thay crop; huỷ không đổi; xác nhận: Vùng 1 = vùng crop cũ; 1 undo trả crop. |
| TC-F-064-03 | P1 | AC 2 | — | Vẽ vùng nhỏ hơn 5% rộng/cao; vẽ toàn khung | Chặn tại 5%; toàn khung được. |
| TC-F-064-04 | P1 | AC 2 | Clip có 5 vùng | Vẽ vùng thứ 6; nhân bản 1 vùng | Bị chặn, báo "tối đa 5 vùng mỗi clip"; không có vùng thứ 6. |
| TC-F-064-05 | P1 | AC 2 | — | Xem tên/màu; đổi tên "Facecam" (1–30 ký tự), 31 ký tự, rỗng | Tên mặc định "Vùng 1"… và màu khác nhau; 1–30 nhận; 31/rỗng chặn. |
| TC-F-064-06 | P1 | AC 2 | — | Di chuyển, đổi kích thước bằng kéo cạnh/góc; nhập X/Y/rộng/cao pixel nguồn (1440, 0, 480, 270); snap mép khung nguồn và mép vùng khác; tắt snap | Vùng đúng toạ độ nguồn (kiểm bằng lưới); snap hoạt động và tắt được. |
| TC-F-064-07 | P1 | AC 2 | — | Khoá tỉ lệ: tự do, theo ô mẫu, 16:9, 9:16, 1:1, 4:3, 3:4, 4:5 | Kéo giữ đúng tỉ lệ mỗi lựa chọn. |
| TC-F-064-08 | P1 | AC 2 | — | Vẽ 2 vùng chồng nhau; xoá 1; nhân bản 1; undo từng thao tác | Cho chồng; mỗi thao tác 1 bước undo. |
| TC-F-064-09 | P1 | AC 2 | Clip 4K và 1440p60 | Kéo vùng liên tục, đo fps preview | ≥ 30 fps trên cả 4 thiết bị. |
| TC-F-064-10 | P1 | AC 3 | 2 vùng | Kéo thả vùng từ danh sách và từ preview nguồn vào canvas 9:16 | Tạo lớp tại vị trí thả. |
| TC-F-064-11 | P1 | AC 3 | Lớp vùng | Scale 9%, 10%, 500%, 501%; kéo, snap, nhập số; đưa lên/xuống; ẩn/hiện | 10–500% nhận, giữ tỉ lệ vùng (lưới vuông); thứ tự lớp đổi đúng; ẩn thì không hiện ở preview/export. |
| TC-F-064-12 | P1 | AC 3 | Lớp vùng | Bo góc 0/200/201 px; viền 0/20/21 px, màu | Trong khoảng nhận; ngoài chặn; export đo bán kính bo và độ dày viền đúng (±2 px). |
| TC-F-064-13 | P1 | AC 3 | Lớp vùng 16:9 | Kéo đổi hình dạng lớp sang 1:1 | Vùng nguồn đổi theo để cùng tỉ lệ. |
| TC-F-064-14 | P2 | AC 3 | — | Kéo lớp ra ngoài khung | Cho phép, có chỉ báo. |
| TC-F-064-15 | P1 | AC 4 | Canvas 9:16 | Liệt kê mẫu | Có Trên–dưới 1:1, Trên–dưới 1:2, PiP góc (lớp A rộng 35% = 378 px, cách mép 40 px), Một vùng toàn khung. Canvas 16:9: PiP góc + toàn khung. |
| TC-F-064-16 | P1 | AC 4 | Vùng A 16:9 (facecam), B 4:3 (game) | Áp Trên–dưới 1:1; đổi gán A↔B; chọn "vừa ô"; bật "khoá tỉ lệ vùng theo ô"; undo | Mặc định gán theo thứ tự; lấp đầy ô, phần thừa bị cắt, vùng nguồn không đổi (toạ độ giữ); "vừa ô" thấy trọn vùng + nền; khoá tỉ lệ sửa vùng nguồn khớp ô; áp mẫu = 1 undo; sau áp vẫn chỉnh tay. |
| TC-F-064-17 | P2 | AC 5 | Nền mờ (F-004 khi có), nền màu | Export | Phần trống hiện nền; nền mờ lấy từ toàn khung gốc. |
| TC-F-064-18 | P1 | AC 6 | Nguồn MS-01 với 3 lớp vùng đều chứa vùng số khung | Phát, tua, export; trích 20 khung | Mọi lớp hiện cùng số khung (lệch 0 khung) ở preview và export. |
| TC-F-064-19 | P1 | AC 6 | 3 lớp, nguồn có tiếng | Export, đo mức âm so với clip không có vùng | Âm phát một lần (mức không tăng ~+9,5 dB); vùng tắt tiếng/nhạc của clip vẫn hoạt động. |
| TC-F-064-20 | P1 | AC 6 | Clip có bố cục | Split; sửa bố cục phần sau; trim; di chuyển; 2x; nhân bản; xoá + undo | Hai phần giữ bố cục, sửa phần sau không ảnh hưởng phần trước; mọi thao tác khác lớp đi theo. |
| TC-F-064-21 | P1 | AC 7 | Bố cục 3 vùng | Lưu preset "Dọc facecam trên", creator "PewPew" (nhập mới); tên trùng trong cùng creator; tên 51 ký tự | Lưu được kèm ảnh xem trước; trùng tên cùng creator bị chặn; 51 chặn. |
| TC-F-064-22 | P1 | AC 7 | 3 creator, 100 preset (script) | Lọc theo creator; đổi tên; nhân bản; xoá (có xác nhận); mở dự án khác | Lọc đúng; ≥ 100 preset; preset dùng được ở mọi dự án. |
| TC-F-064-23 | P1 | AC 7 | Danh sách creator | So danh sách với F-051 (preset từ tục), F-066, F-063 | Cùng một danh sách; mỗi creator đặt được preset từ tục. |
| TC-F-064-24 | P1 | AC 7 | Preset tạo từ MS-05 1920×1080 | Áp lên MS-05 2560×1440; áp lên bản 4:3 | 2560×1440: vùng cùng vị trí tương đối, lệch ≤ 1 px nguồn. 4:3: vẫn áp + cảnh báo "bố cục có thể lệch". |
| TC-F-064-25 | P1 | AC 7 | Preset 9:16 áp vào dự án 16:9 | Áp | Hỏi: đổi tỉ lệ dự án theo preset / áp tương đối; mỗi lựa chọn đúng. |
| TC-F-064-26 | P1 | AC 7 | Clip X đã áp preset P | Sửa P; xem X; "cập nhật preset từ clip này" trên clip Y | X không đổi; P cập nhật theo Y. |
| TC-F-064-27 | P2 | AC 7 | — | Xuất preset ra file; nhập trên máy khác; nhập trùng tên (đổi tên/ghi đè/bỏ qua) | File văn bản; nhập đúng; xử lý trùng theo lựa chọn. |
| TC-F-064-28 | P2 | Biên | File preset sửa tay có 1 preset 6 vùng + 2 preset hợp lệ | Nhập | Từ chối preset 6 vùng (báo lý do); 2 preset kia vào. |
| TC-F-064-29 | P1 | AC 8 | 100 clip video + 3 text được chọn | Áp preset; bấm giờ; undo | 100 clip nhận bố cục ≤ 2 s trên cả 4 thiết bị; 1 undo; báo "bỏ qua 3 clip". |
| TC-F-064-30 | P1 | AC 8 | — | "Sao chép bố cục từ clip đang chọn sang clip khác" | Như trên. |
| TC-F-064-31 | P1 | AC 9 / NFR-02 | 9:16 30fps, nguồn 1080p30 và 1080p60, 3 lớp + nền mờ + 5 text | Phát 60 s, đọc bộ đếm khung rớt | Rớt ≤ 5% trên cả 4 thiết bị, tiếng không ngắt. |
| TC-F-064-32 | P1 | AC 9 | Nguồn 1440p60 (MR-05) | Như trên | Desktop (i5, M1) ≤ 5%; mobile (S20 FE, iPhone) ≤ 10%. |
| TC-F-064-33 | P1 | AC 10 | Bố cục 3 lớp có bo góc + viền | Export 1080×1920; so khung với preview | Vị trí/kích thước/bo góc/viền lệch ≤ 2 px; lớp không lệch khung nhau. |
| TC-F-064-34 | P1 | AC 10 | — | Đóng/mở lại dự án | Bố cục khôi phục đầy đủ. |
| TC-F-064-35 | P1 | Quy tắc | MR-07 quay dọc rotation 90° | Khoanh vùng | Khung nguồn hiển thị đúng chiều dọc trước khi khoanh; vùng đúng vị trí trong export. |
| TC-F-064-36 | P2 | Quy tắc | Lớp facecam | Lật ngang lớp | Lớp đó lật gương, lớp khác không đổi. |
| TC-F-064-37 | P2 | Biên | Clip có bố cục; relink sang nguồn khác độ phân giải/tỉ lệ | Relink | Vùng giữ theo %; vùng vượt khung bị cắt vào trong, báo số vùng ảnh hưởng. |
| TC-F-064-38 | P2 | Biên | Clip ảnh | Khoanh vùng, áp mẫu | Hoạt động như video. |
| TC-F-064-39 | P2 | Biên | Clip 3 vùng | Xoá hết vùng | Clip về hiển thị toàn khung theo fit/fill F-003. |
| TC-F-064-40 | P2 | Biên | Dự án 9:16 có bố cục | Đổi sang 16:9 | Lớp giữ vị trí tương đối % canvas; lớp ra ngoài có chỉ báo. |
| TC-F-064-41 | P1 | NFR-07 | — | Toàn bộ thao tác, export | SHA-256 nguồn không đổi. |
