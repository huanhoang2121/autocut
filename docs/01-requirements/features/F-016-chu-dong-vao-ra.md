# F-016 Chữ động vào/ra
Ưu tiên: Should | Giai đoạn: MVP (mốc M2) | Trạng thái: Ready

> Viết 2026-12-24. Chưa có mẫu hay số liệu từ chủ dự án: danh sách kiểu và mọi thông số gắn **[ĐX]** là **đề xuất của BA, chưa chốt**; Designer được chỉnh thông số chuyển động trước khi Dev làm.

## Bối cảnh
Chữ hiện/tắt đột ngột trông thô. P1, P2 cần vài kiểu vào/ra đơn giản cho tiêu đề và chữ nhấn mạnh.

## User stories
- Là editor, tôi muốn tiêu đề mờ dần hiện ra và mờ dần biến mất.
- Là editor highlight, tôi muốn chữ bật phóng ra để nhấn mạnh.
- Là editor, tôi muốn áp cùng kiểu cho nhiều chữ một lần.

## Phạm vi
- **Có:** một kiểu **vào** và một kiểu **ra** cho mỗi clip chữ F-015, chỉnh thời lượng, xem trước.
- **Không có ở MVP:** hiệu ứng lặp giữa clip, từng từ nhảy (karaoke là F-036), chỉnh đường chuyển động, keyframe (F-030), hiệu ứng cho clip hình (F-029).

## Quy tắc nghiệp vụ & giới hạn
1. **Các kiểu [ĐX — Q-F016-1]** (p đi từ 0 tới 1; e = 1 − (1 − p)³; kiểu ra là chiều ngược của kiểu vào, tức cùng công thức với p đi từ 1 về 0):

   | Kiểu | Trạng thái tại p |
   |---|---|
   | Không (mặc định) | hiện ngay |
   | Mờ dần | độ đục = p |
   | Trượt (lên, xuống, trái, phải) | bắt đầu lệch **120 px** ngược hướng trượt, khoảng lệch = 120 × (1 − e); độ đục = p |
   | Phóng to | cỡ = 80% + 20% × e, quanh tâm khối chữ; độ đục = p |
   | Gõ chữ | số ký tự hiện = làm tròn lên (p × tổng ký tự), theo thứ tự đọc |

   Px tính trên canvas 1080p. Tên hướng trượt là hướng chữ **đi**: vào "Trượt lên" thì chữ bắt đầu ở dưới và đi lên vị trí của nó; ra "Trượt lên" thì chữ rời vị trí và đi lên, nên với kiểu ra khoảng lệch 120 × (1 − e) nằm **cùng** hướng trượt. Kiểu ra "Gõ chữ" là xoá dần từ cuối.
2. **Thời lượng:** 0,1–2,0 giây, bước 0,05, mặc định **0,3 giây [ĐX]**, riêng "Gõ chữ" mặc định **1,0 giây [ĐX]**. Tính bằng giây trên timeline.
3. Tổng vào + ra không dài hơn clip: chặn khi đặt; clip ngắn lại thì cả hai co cùng tỉ lệ, giá trị đã đặt được giữ (như F-021 quy tắc 5).
4. Chữ, viền, bóng, nền (kể cả dải nền từng dòng) chuyển động **cùng nhau như một khối**. Riêng "Gõ chữ": nền hiện đủ ngay từ đầu, **bố cục dòng cố định** theo nội dung đầy đủ (chữ không nhảy dòng khi đang gõ).
5. "Ký tự" là ký tự người dùng nhìn thấy, tiếng Việt có dấu tính là một (ví dụ "ặ" không hiện dần dấu).
6. Chuyển động cộng thêm vào vị trí, cỡ, xoay, độ đục của chữ; ngoài hai đoạn vào/ra chữ ở đúng trạng thái F-015.
7. **Mẫu có sẵn:** chữ tiêu đề highlight `hl_yellow_v1` mặc định **Không** (đã chốt đứng yên suốt clip — F-074 mục 4a). Phụ đề F-036 không có chữ động ở M2; có mở cho phụ đề hay không xét cùng F-036.
8. **Split:** phần đầu giữ kiểu vào, phần sau giữ kiểu ra. Trim: đoạn vào/ra dời theo mép. Nhân bản và sao chép style (F-015 mục 8): **[ĐX]** nhân bản giữ kiểu động; sao chép style **không** mang kiểu động, có lệnh "Áp chữ động cho mọi chữ trên track".
9. Kênh F-075: được phép, không cần xác nhận.

## Acceptance criteria (Given/When/Then)
> Dự án 30 fps, 1080p, so khung trong file xuất.
1. **Mặc định:** Given chữ mới, Then không có chuyển động; khung đầu và khung cuối hiện đủ 100%.
2. **Mờ dần:** Given chữ trắng trên nền đen, vào 0,4 giây, Then khung tại 0,2 giây độ sáng RGB lõi nét chữ là 128 ± 8; từ 0,4 giây là 255 ± 3.
3. **Trượt lên:** Given chữ tâm y = 960, vào 0,4 giây, Then khung tại 0,2 giây tâm khối chữ ở y = 975 ± 2 px (lệch 120 × 0,125); từ 0,4 giây y = 960 ± 2 px.
4. **Phóng to:** Given khối chữ rộng 500 px, vào 0,4 giây, Then khung tại 0,2 giây rộng 487,5 ± 3 px, tâm không đổi (± 2 px).
5. **Gõ chữ:** Given "Nguyễn Đắk Lắk" (14 ký tự kể cả dấu cách), vào 1,0 giây, Then khung tại 0,5 giây hiện đúng "Nguyễn" và dấu cách (7 ký tự), đủ dấu, đúng vị trí cuối cùng (± 1 px); không có khung nào hiện dấu tách rời.
6. **Kiểu ra:** Given clip 3,0 giây, ra mờ dần 0,5 giây, Then trước 2,5 giây hiện đủ; tại 2,75 giây độ đục 50% ± 3%.
7. **Clip ngắn:** Given vào 0,3, ra 0,3, When trim clip còn 0,4 giây, Then mỗi đoạn hiệu lực 0,2 giây; kéo dài lại 3 giây thì trở về 0,3.
8. **Split:** Given clip có vào và ra, When split ở giữa, Then không có chuyển động tại điểm cắt, hình liền mạch.
9. **Khối chữ có nền:** Given chữ 2 dòng có dải nền từng dòng, viền, bóng, When trượt hoặc phóng to, Then khoảng cách giữa chữ và nền không đổi (± 1 px sau khi quy về tỉ lệ cỡ).
10. **Xem trước:** chọn một kiểu thì preview phát thử đoạn vào (hoặc ra) trong ≤ 300 ms; không đổi playhead sau khi phát thử; mỗi lần đổi kiểu/thời lượng là 1 bước undo.
11. **Nhiều chữ:** Given chọn 20 clip chữ, When đặt kiểu vào, Then cả 20 nhận trong 1 bước undo.
12. **Hiệu năng:** 5 chữ cùng chuyển động trên video 1080p30: rớt ≤ 5% khung trên 3 thiết bị tham chiếu chính; dừng playhead giữa đoạn động thì preview trùng khung xuất (≤ 2 px).
13. **Lưu:** giữ nguyên khi mở lại dự án và qua gói F-073.

## Trường hợp biên & lỗi
- Chữ có emoji/ký tự dự phòng: "Gõ chữ" tính mỗi emoji (kể cả emoji ghép) là một ký tự.
- Nội dung sửa sau khi đặt "Gõ chữ": thời lượng giữ nguyên, tốc độ gõ đổi theo.
- Chữ trượt ra ngoài khung: cho phép.
- Kiểu động không nhận ra (dự án từ bản app mới hơn): hiện chữ đứng yên, không mất dữ liệu kiểu, không lỗi.

## Khác biệt trên iOS
- Kết quả giống máy tính. Khi hệ thống bật "Giảm chuyển động", chỉ hiệu ứng của **giao diện** app giảm; chữ động trong preview và file xuất không đổi.

## Phụ thuộc
- F-015 (clip chữ, nền từng dòng), F-005, F-008, F-006, F-007, F-023. Liên quan: F-036, F-074 mục 4a, F-017 (v2), F-029, F-030.
- Designer: xác nhận hoặc chỉnh bảng ở quy tắc 1.

## Tình trạng cài đặt (2026-12-25, Windows)
**Đã có:** đủ 4 kiểu cho lúc vào và lúc ra, hướng, thời lượng, xem thử (P), nhiều chữ một lần, áp cho mọi chữ trên track, lệnh cho trợ lý AI. Preview và file xuất dùng chung một đường vẽ.

**Đã kiểm:** test đo điểm ảnh theo các AC 2–6, 8, 9; trong app thật: gõ chữ, trượt ra, xem thử không dời playhead. 5 chữ hai dòng cùng động ở 1080×1920: trung vị 2–6 ms/khung trên máy phát triển, đôi khi có khung lẻ tới 30–54 ms chưa rõ nguyên nhân.

**Chưa có / chưa kiểm:** rê chuột để diễn thử khi chưa áp; AC 12 trên 3 thiết bị tham chiếu; gói F-073 (chưa làm); macOS/iOS chưa có preview.

## Câu hỏi mở (không chặn)
- **Q-F016-1** (TB): bộ kiểu Mờ dần, Trượt 4 hướng, Phóng to, Gõ chữ, mặc định 0,3 giây có đủ dùng? Có clip mẫu nào cần làm theo không? *[ĐX: đủ cho M2.]*
- **Q-F016-2** (Thấp): sao chép style chữ có mang theo kiểu động? *[ĐX: không, dùng lệnh riêng.]*
