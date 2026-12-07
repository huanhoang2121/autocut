# Test case — F-001 Quản lý dự án
Đặc tả: `docs/01-requirements/features/F-001-quan-ly-du-an.md` (Ready) · Mốc: M1 · Nền tảng: iOS, macOS, Windows (chính), Android (phụ)
Quy ước: ưu tiên P1/P2/P3 và media mẫu (MS-/MR-/ME-/MA-) xem `docs/04-test/test-plan.md`. "AC x" = mục acceptance criteria trong đặc tả. Trạng thái mọi case: **Chưa chạy**.

| Mã | Ưu tiên | Nguồn | Tiền điều kiện / dữ liệu | Bước | Kết quả mong đợi |
|---|---|---|---|---|---|
| TC-F-001-01 | P1 | AC 1 | App mới cài, màn hình danh sách dự án | 1) Bấm tạo dự án mới. 2) Bấm giờ từ lúc bấm đến khi màn hình dựng hiện. | Dự án rỗng tên `Dự án <dd-MM-yyyy HH:mm>` đúng giờ máy; tỉ lệ 9:16; fps 30; vào màn hình dựng ≤ 1 s (đo 3 lần, ghi trung vị, từng thiết bị). |
| TC-F-001-02 | P1 | AC 2 | Dự án mở, có 1 clip MS-01 | 1) Đổi âm lượng clip. 2) Theo dõi file dự án trên đĩa (desktop: thời điểm sửa file; mobile: log engine). | File dự án cập nhật ≤ 5 s sau thay đổi; không có hộp thoại; preview đang phát không rớt quá 1 khung (bộ đếm khung rớt của engine). |
| TC-F-001-03 | P1 | AC 2 | Như trên | 1) Thực hiện chuỗi thay đổi A (thêm clip), chờ 6 s. 2) Thay đổi B (xoá clip) rồi ngay lập tức kill process (Task Manager / `kill -9` / vuốt tắt app trên mobile). 3) Mở lại app và dự án. | Thay đổi A còn nguyên. Thay đổi B có thể mất (chấp nhận) nhưng dự án không hỏng. Lặp 10 lần: 10/10 giữ được mọi thay đổi cũ hơn 5 s. |
| TC-F-001-04 | P1 | AC 2 | Desktop | 1) Thay đổi bất kỳ. 2) Ngay lập tức đóng cửa sổ (nút X / Cmd+Q). 3) Mở lại. | Thay đổi vừa làm được lưu (kể cả chưa đủ 5 s). |
| TC-F-001-05 | P1 | AC 2 | Mobile (iOS, Android) | 1) Thay đổi. 2) Ngay lập tức vuốt về màn hình chính. 3) Kill app từ đa nhiệm. 4) Mở lại. | Thay đổi vừa làm được lưu. |
| TC-F-001-06 | P1 | AC 3 | 3 dự án với tỉ lệ 9:16, 16:9, 1:1; thời lượng 45 s, 12 phút, 1 giờ 5 phút; sửa lần lượt | Mở danh sách dự án | Mỗi dòng có: tên, ảnh đại diện = khung đầu timeline, thời lượng `00:45`/`12:00`/`1:05:00`, tỉ lệ, thời điểm sửa cuối; sắp xếp theo sửa cuối mới nhất trước. |
| TC-F-001-07 | P2 | AC 3 | 200 dự án (tạo bằng script/engine API) | 1) Mở màn hình danh sách. 2) Cuộn nhanh từ đầu đến cuối. | Hiển thị ≤ 2 s; cuộn mượt (≥ 30 fps giao diện, đo bằng công cụ hiệu năng Flutter/OS). |
| TC-F-001-08 | P1 | AC 4 | Dự án 100 clip (MR-15 lặp), playhead ở 03:21:15, zoom ở mức 3 | 1) Đóng dự án. 2) Mở lại, bấm giờ. | Timeline đầy đủ và preview khung tại playhead hiện ≤ 3 s trên cả 4 thiết bị (ghi riêng từng máy); playhead và mức zoom khôi phục đúng. |
| TC-F-001-09 | P1 | AC 5 | Dự án bất kỳ | Đổi tên lần lượt: `A` (1 ký tự); 100 ký tự có dấu `Tâm sự đêm khuya…`; tên có emoji `Highlight 😂🔥`; 101 ký tự; chuỗi rỗng; chỉ khoảng trắng | 1/100 ký tự, có dấu, emoji: lưu và hiển thị đúng (Unicode NFC, không lỗi font). 101 ký tự: bị chặn/cắt có báo. Rỗng/khoảng trắng: không cho lưu. |
| TC-F-001-10 | P1 | AC 5 | Dự án "X" có 5 clip đã chỉnh | 1) Nhân bản. 2) Mở bản sao, xoá 1 clip, đổi tỉ lệ. 3) Mở lại bản gốc. | Bản sao tên `X (bản sao)`, nội dung giống hệt, tham chiếu cùng file media (không sao chép file); bản gốc không đổi sau khi sửa bản sao. |
| TC-F-001-11 | P1 | AC 5 | Dự án dùng file `ME-04` trên đĩa | 1) Xoá dự án → huỷ ở hộp xác nhận. 2) Xoá → xác nhận. 3) Kiểm tra file media trên đĩa/thư viện ảnh. | Huỷ: dự án còn. Xác nhận: dự án biến mất khỏi danh sách; file media gốc vẫn còn, SHA-256 không đổi. |
| TC-F-001-12 | P1 | AC 6 | Dự án có 3 clip; đổi tên/di chuyển file của clip 2 khi app đóng | 1) Mở dự án. 2) Phát qua clip 2. | Dự án mở được; clip 2 đánh dấu "thiếu file"; preview hiện khung báo thiếu, âm im lặng, phát không dừng. |
| TC-F-001-13 | P1 | AC 6 | Tiếp TC-12 | Relink clip 2 tới file gốc đã di chuyển (cùng thời lượng) | Clip khôi phục, giữ nguyên điểm cắt (so khung đầu/cuối trước–sau bằng MS-01). |
| TC-F-001-14 | P2 | AC 6 (biên) | Tiếp TC-12 | Relink tới file thời lượng lệch 0,09 s; rồi file lệch 0,2 s; rồi file khác hẳn | 0,09 s: chấp nhận. 0,2 s và file khác: từ chối/cảnh báo, clip vẫn "thiếu file" (AC không nói rõ hành vi khi lệch > 0,1 s — xem báo cáo BA). |
| TC-F-001-15 | P1 | AC 6 | Dự án còn 2 clip thiếu file | 1) Bấm export. 2) Huỷ ở cảnh báo. 3) Export lại → tiếp tục. | Cảnh báo nêu đúng "2 clip thiếu"; huỷ thì không export. Tiếp tục: file export có khung đen + im lặng đúng đoạn thiếu (ffprobe/trích khung; mức âm ≤ −60 dB đoạn đó). |
| TC-F-001-16 | P2 | Biên: ổ ngoài | Desktop; clip từ ổ USB (ME-05) | Rút USB khi đang mở dự án, rồi đóng/mở lại dự án | Không crash; clip "thiếu file"; cắm lại thì phục hồi (tự động hoặc relink). |
| TC-F-001-17 | P1 | Biên: bộ nhớ đầy | Ổ chứa dữ liệu app gần đầy (ME-06) | Thay đổi dự án liên tục cho đến khi đầy; giải phóng chỗ; thay đổi tiếp | Hiện cảnh báo "không đủ bộ nhớ để lưu"; không hỏng bản lưu trước (mở lại được bản trước); sau khi có chỗ, lần thay đổi kế tiếp lưu thành công. |
| TC-F-001-18 | P1 | Biên: file hỏng | Desktop: sửa tay file dự án thành nửa file (cắt cụt) / chèn byte rác | Mở dự án | App khôi phục bản lưu hợp lệ gần nhất, có thông báo; không mất toàn bộ dự án; không crash. |
| TC-F-001-19 | P2 | Biên: phiên bản | File dự án có `formatVersion` lớn hơn bản app (sửa tay hoặc tạo từ build mới hơn) | Mở dự án | Báo cần cập nhật app; không mở; file không bị ghi đè (SHA-256 không đổi). |
| TC-F-001-20 | P2 | Quy tắc: tương thích ngược | File dự án mẫu của mọi `formatVersion` cũ (`engine/tests/fixtures/projects/`) | Mở bằng bản app mới | Mở được, nội dung đúng (so với ảnh chụp mong đợi). Có kiểm tự động bằng ctest migrate. |
| TC-F-001-21 | P2 | Biên: 2 cửa sổ | Desktop | Mở cùng dự án lần 2 (từ danh sách hoặc mở file) | Không mở cửa sổ thứ hai; cửa sổ đang mở được đưa lên trước. |
| TC-F-001-22 | P2 | Biên: quyền mobile | iOS/Android, dự án dùng video từ thư viện ảnh | Thu hồi quyền thư viện trong Cài đặt; mở lại dự án | Clip xử lý như "thiếu file"; có hướng dẫn cấp lại quyền; không crash. |
| TC-F-001-23 | P1 | Quy tắc: mobile truy cập lại | iOS/Android, chọn video từ thư viện | Đóng app, khởi động lại máy, mở dự án | Clip vẫn phát được (không "thiếu file"). |
| TC-F-001-24 | P2 | Quy tắc: dữ liệu tạm | Dự án có ảnh thu nhỏ, sóng âm | Xoá bộ nhớ đệm (cài đặt app hoặc xoá thư mục cache) rồi mở dự án | Dự án mở đúng; ảnh thu nhỏ/sóng âm tự tạo lại. |
| TC-F-001-25 | P2 | Quy tắc: trùng tên | 2 dự án | Đặt cùng tên | Cho phép, cả hai cùng tồn tại. |
| TC-F-001-26 | P3 | NFR-07 | Dự án dùng 10 file | Dựng, export, xoá dự án | SHA-256 của 10 file gốc không đổi sau toàn bộ quy trình. |

Tự động hoá đề xuất: TC-02/03 (integration_test + kill bằng `adb shell am kill`/`taskkill`), TC-18/19/20 (ctest với file dự án mẫu), TC-09 (widget test độ dài tên).
