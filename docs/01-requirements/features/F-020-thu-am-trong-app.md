# F-020 Thu âm trong app (voiceover)
Ưu tiên: Must | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> Viết 2026-12-24. Tài liệu và skill hiện có **không có số liệu** về thu âm (skill vlog dùng giọng nằm sẵn trong clip), nên mọi mặc định gắn **[ĐX]** là **đề xuất của BA, chưa chốt**.

## Bối cảnh
P1 cần đọc lời dẫn trong lúc xem video đã dựng, không phải thu bằng app khác rồi import.

## User stories
- Là editor vlog, tôi muốn vừa xem preview vừa thu lời dẫn, tiếng khớp đúng chỗ tôi đang xem.
- Là editor, tôi muốn thu lại một câu hỏng mà không mất bản khác.
- Là editor, tôi muốn thấy mức micro trước khi thu để không bị vỡ tiếng.

## Phạm vi
- **Có:** chọn micro, xem mức, đếm ngược, thu kèm preview, thu nhiều lần, clip giọng trên timeline.
- **Không có ở MVP:** khử ồn (F-038), nghe lại giọng mình khi đang thu, thu tiếng hệ thống, thu nhiều micro cùng lúc, quay màn hình/camera, thu khi app ở nền.

## Quy tắc nghiệp vụ & giới hạn
1. **Định dạng:** WAV không nén, **48 kHz, mono, 16-bit** trở lên (≈ 5,8 MB/phút). Micro khác 48 kHz thì chuyển đổi.
2. **Đếm ngược** 3 giây trước khi thu, tắt được **[ĐX]**; tiếng đếm (nếu có) không lọt vào bản thu.
3. **Khi thu:** preview phát từ playhead, bản thu bắt đầu đúng tại playhead. Trong lúc thu không sửa timeline, không tua, không đổi micro.
4. **Tiếng dự án khi thu [ĐX — Q-F020-1]:** mặc định **tắt tiếng dự án** để không lọt loa vào micro; có tuỳ chọn "Nghe tiếng dự án (dùng tai nghe)", app nhớ lựa chọn.
5. **Kết quả:** một clip âm thanh, vai trò **"giọng"** (F-018 mục 2), tên "Thu âm 1", "Thu âm 2"…, âm lượng 100%, fade 0, đặt trên track audio trống gần nhất; không ghi đè clip cũ. Mỗi lần thu là 1 bước undo.
6. **Thu lại:** "Bỏ và thu lại" xoá bản vừa thu và quay về điểm bắt đầu. Bấm thu lần nữa mà không bỏ thì tạo clip mới ở track khác, giữ cả hai bản.
7. **Giới hạn:** mỗi lần thu **0,5 giây – 60 phút [ĐX]**. Dưới 0,5 giây: bỏ và báo. Đủ 60 phút: tự dừng, giữ bản thu.
8. **Quá cuối video:** thu tiếp được, preview dừng ở khung cuối. Phần quá cuối track chính có chỉ báo và không được xuất (đề xuất đang mở Q-F005-2).
9. **Lưu file:** nằm trong dữ liệu của dự án, đi theo dự án khi nhân bản và đóng gói F-073. Xoá clip khỏi timeline không xoá ngay file (undo được).
10. **Riêng tư:** chỉ mở micro khi người dùng đang ở màn thu âm; đóng màn là ngừng dùng micro ≤ 1 giây. Bản thu không gửi đi đâu.
11. **Kênh F-075 [ĐX — Q-F020-2]:** bắt đầu thu bằng AI/script **không cho phép** (`not_allowed`), vì liên quan micro. Sửa clip đã thu thì như clip âm thanh thường.

## Acceptance criteria (Given/When/Then)
1. **Quyền:** Given chưa từng cấp quyền, When mở màn thu âm lần đầu, Then hệ điều hành hỏi quyền micro; từ chối thì hiện hướng dẫn và lối mở cài đặt quyền, phần còn lại của app dùng bình thường.
2. **Mức micro:** Given đã có quyền, Then thanh mức cập nhật ≥ 10 lần/giây trước và trong khi thu; đỉnh ≥ −1 dBFS thì báo "quá to", giữ ≥ 1 giây.
3. **Thu và đặt clip:** Given playhead ở 12,0 giây, When thu 8,0 giây rồi dừng, Then có 1 clip giọng bắt đầu ở 12,0 giây (± 1 khung), dài 8,0 giây ± 0,1; sẵn sàng phát ≤ 1 giây sau khi dừng; undo 1 lần thì clip mất.
4. **Đồng bộ:** Given timeline có tiếng "tách" tại 5,0 giây phát ra loa và bật nghe tiếng dự án, When thu lại tiếng đó bằng micro và loa gắn liền máy, Then tiếng trong clip thu lệch tiếng gốc trên timeline ≤ **40 ms** (3 lần đo, lấy trung vị) trên MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max.
5. **Tắt tiếng dự án:** Given mặc định, When thu, Then loa không phát tiếng dự án; dừng thu thì tiếng dự án trở lại như trước.
6. **Thu nhiều lần:** Given đã có clip ở 12–20 giây, When thu lại từ 12 giây, Then clip mới nằm ở track audio khác, clip cũ không đổi.
7. **Bỏ và thu lại:** When chọn, Then clip vừa thu bị bỏ, playhead về điểm bắt đầu, sẵn sàng thu ≤ 1 giây.
8. **Liên tục:** Given thu 30 phút khi preview 1080p30 đang phát, Then bản thu không mất mẫu (độ dài lệch thời gian thực ≤ 0,1 giây, không có khoảng im do rớt dữ liệu).
9. **Tắt đột ngột:** Given đang thu 5 phút, When app bị tắt cưỡng bức, Then lần mở dự án sau khôi phục được bản thu, mất ≤ 5 giây cuối (NFR-03).
10. **Hết chỗ:** Given dung lượng trống < 200 MB, When bấm thu, Then cảnh báo; When đầy giữa chừng, Then dừng, giữ phần đã thu, báo rõ.
11. **Rút micro:** Given đang thu, When micro bị rút hoặc ngắt kết nối, Then dừng ≤ 1 giây, giữ phần đã thu, báo lý do; không tự chuyển sang micro khác giữa chừng.
12. **Xuất:** clip thu trộn vào file xuất đúng vị trí như preview (lệch ≤ 1 khung); quét được bằng F-036/F-053 (M3).

## Trường hợp biên & lỗi
- Không có micro: nút thu bị vô hiệu kèm lý do; cắm micro vào thì dùng được, không phải mở lại app.
- Micro đang bị app khác chiếm: báo "Micro đang được ứng dụng khác sử dụng".
- Toàn bộ bản thu im lặng (đỉnh < −60 dBFS): vẫn giữ, cảnh báo kiểm tra micro.
- Micro/tai nghe Bluetooth: cho dùng, báo tiếng có thể trễ; chỉ tiêu 40 ms không áp dụng; người dùng dời clip bằng tay.
- Đủ 10 track audio mà không còn chỗ: báo **trước** khi thu.

## Khác biệt theo nền tảng
- **iOS:**
  - Phải khai báo lý do dùng micro. Bị từ chối thì chỉ mở lại được trong Cài đặt hệ thống.
  - Cuộc gọi, Siri, báo thức chen ngang, khoá màn hình hoặc chuyển app: **dừng thu và giữ phần đã thu**, không tự thu tiếp, không thu ở nền.
  - Màn hình không tự khoá khi đang thu.
  - Tai nghe Bluetooth có thể làm giảm chất lượng tiếng khi micro đang mở: báo cho người dùng; ưu tiên micro gắn liền máy trừ khi người dùng chọn khác **[ĐX]**.
- **macOS:** quyền micro cấp trong Cài đặt hệ thống. **Windows:** quyền micro cho ứng dụng máy tính có thể bị tắt trong Cài đặt; app nhận ra và hướng dẫn.

## Phụ thuộc
- F-005, F-007 (phát preview), F-014, F-018 (vai trò clip), F-021, F-006, F-001, F-073, F-023.
- Dùng bởi: F-036, F-053 (quét giọng), F-071 (nhận có giọng). Dev/DevOps: khai báo quyền micro cho từng nền tảng.

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** trang Thu âm (chọn micro, thanh mức, đếm ngược, thu cùng hình đang phát, bỏ và thu lại), tự dừng và giữ phần đã thu khi mất micro/hết đĩa/đủ 60 phút, khôi phục bản thu sau khi app tắt đột ngột. Bản thu nằm trong thư mục dự án; nhân bản hoặc tạo dự án từ một đoạn thì chép theo. Trợ lý AI không thu được. Thu nhỏ cửa sổ thì dừng thu và giữ phần đã thu.

**Đo bằng micro và loa giả:** lệch với preview tối đa 18,4 ms; mất micro thì dừng trong dưới 1 s. **Micro và loa thật của laptop Windows (hai lần thu, tiếng tít qua loa): lệch 14,4–14,6 ms**, trước khi bù là 130 ms. Micro được mở ở chế độ thô, bỏ phần xử lý giọng của Windows/máy (phần này giữ tiếng lại ~86 ms mà không báo); nền ồn không cao hơn, tiếng nhỏ hơn vài dB.

**Chưa có / chưa kiểm:** rút micro, bị chặn quyền, Bluetooth, máy không có chế độ thô (khi đó vẫn thu được nhưng có thể trễ), bản thu dài; nút "Mở cài đặt" trên điện thoại; báo sắp hết đĩa ngoài Windows; mang bản thu theo gói F-073 (gói chưa làm); macOS/iOS chưa chạy.

## Câu hỏi mở (không chặn)
- **Q-F020-1** (TB): khi thu mặc định tắt tiếng dự án? *[ĐX: có.]*
- **Q-F020-2** (TB): không cho trợ lý AI tự bật micro qua F-075? *[ĐX: không cho.]*
- **Q-F020-3** (Thấp): đếm ngược 3 giây, tối đa 60 phút/lần thu? *[ĐX: có.]*
