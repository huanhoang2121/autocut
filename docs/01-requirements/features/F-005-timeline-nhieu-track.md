# F-005 Timeline nhiều track + kéo thả, zoom, snap
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Nền tảng (Đã chốt 2026-12-05):** iOS, macOS, Windows là nền tảng chính; Android là nền tảng phụ. Mọi chỉ tiêu ghi "đo trên Galaxy S20 FE", "mobile tham chiếu" hay "cả 4 thiết bị tham chiếu" trong file này đọc theo PRD mục 6.1 (bản 0.13): **bắt buộc** trên MacBook Pro M1, laptop i5-1135G7, iPhone 15 Pro Max; **mục tiêu mềm** trên Galaxy S20 FE (vẫn đo và ghi, không chặn nghiệm thu). Câu chữ gốc giữ nguyên để lưu lịch sử.

## Bối cảnh
Timeline là nơi sắp xếp mọi thành phần theo thời gian. Cần nhiều track để: video chính (P1 ghép clip), overlay (P2 đặt facecam, logo), audio (nhạc nền, voiceover, file thu âm riêng của P3), text (tiêu đề, phụ đề, tên người nói), sticker (v2).

## Thuật ngữ
- **Track chính:** track video gốc; các clip nối liền nhau, không có khoảng trống (xoá clip thì clip sau dồn lên).
- **Track phụ:** overlay, audio, text, sticker; clip đặt tự do theo thời gian, cho phép khoảng trống.
- **Playhead:** vạch chỉ thời điểm đang xem.
- **Thứ tự lớp:** track overlay nằm trên hiển thị đè lên track dưới; text luôn trên video; track chính ở dưới cùng.

## User stories
- Là editor vlog, tôi muốn kéo thả để đổi thứ tự clip trên track chính.
- Là editor highlight, tôi muốn đặt facecam trên track overlay chồng lên gameplay.
- Là editor talkshow, tôi muốn đặt file thu âm riêng vào track audio và căn khớp với video.
- Là editor, tôi muốn phóng to timeline để cắt chính xác từng khung hình, và thu nhỏ để thấy toàn bộ video 2 giờ.
- Là editor, tôi muốn clip tự hút vào playhead/mép clip khác để căn chính xác nhanh.

## Acceptance criteria (Given/When/Then)
1. **Cấu trúc track**
   - Given dự án mới, Then timeline có 1 track chính; track phụ được tạo tự động khi thêm phần tử loại tương ứng nếu không có chỗ trống tại vị trí đó.
   - Given một dự án, Then hỗ trợ tối thiểu đồng thời: 1 track chính, 10 track overlay, 10 track audio, 20 track text (phụ đề có thể nằm trên track riêng).
   - Given 2 clip overlay chồng thời gian trên 2 track, Then clip ở track cao hơn hiển thị trên.
2. **Hiển thị**
   - Clip video hiển thị dải ảnh thu nhỏ; clip audio hiển thị dạng sóng âm; clip text hiển thị nội dung chữ (rút gọn nếu dài).
   - Thước thời gian hiển thị mốc thời gian phù hợp mức zoom (định dạng mm:ss hoặc h:mm:ss; ở mức zoom tối đa hiển thị số khung).
   - Tổng thời lượng dự án và thời điểm playhead hiển thị chính xác đến khung hình (h:mm:ss:ff).
   - **Dạng sóng âm (waveform)** — bổ sung 2026-12-04 theo yêu cầu tắt tiếng từ cấm (F-051, F-053, F-054); số liệu là đề xuất của BA:
     - Given clip video **có âm thanh** (chưa tách audio), Then hiển thị sóng âm cùng với dải ảnh thu nhỏ (Designer quyết bố cục); clip video không có âm thanh không hiển thị sóng âm. Clip audio (nhạc, voiceover, file thu âm, audio đã tách) luôn hiển thị sóng âm.
     - Chiều cao sóng âm tại mỗi vị trí tỉ lệ với biên độ đỉnh của âm thanh trong khoảng thời gian tương ứng (thang hiển thị do Designer/Dev chọn); ở mức zoom tối đa, khoảng lặng ≥ 50 ms giữa hai từ (mức ≤ −40 dBFS giữa hai từ ở −20 đến −6 dBFS) phải phân biệt được bằng mắt.
     - **Chi tiết theo zoom:** Given phóng to timeline, Then sóng âm được tính lại theo độ phân giải mới (không phóng to ảnh cũ bị nhoè) trong ≤ 500 ms sau khi ngừng zoom; ở mức zoom tối đa mỗi cột điểm ảnh biểu diễn ≤ **5 ms** âm thanh.
     - **Thời gian tạo:** Given import nguồn có âm thanh dài 10 phút, Then sóng âm đầy đủ sẵn sàng ≤ **10 giây** trên desktop tham chiếu (đo trên laptop i5-1135G7; MacBook Pro M1 cũng phải đạt), ≤ **20 giây** trên mobile tham chiếu (đo trên Galaxy S20 FE; iPhone 15 Pro Max cũng phải đạt) — PRD mục 6.1. Given nguồn dài 4 giờ, Then phần đang hiển thị trên timeline có sóng âm ≤ **3 giây**, phần còn lại tạo dần ở nền, không chặn thao tác; phần chưa có sóng âm có chỉ báo "đang tạo".
     - Dữ liệu sóng âm được lưu lại để mở lại dự án không phải tạo lại; nếu bị xoá (dọn bộ nhớ đệm) thì tự tạo lại.
     - **Phản ánh chỉnh sửa:** sóng âm thể hiện âm lượng clip (F-014), trạng thái tắt tiếng cả clip (thể hiện khác biệt, ví dụ mờ/phẳng), tốc độ (co giãn theo, F-009), phần đã trim (chỉ hiện phần đang dùng), fade (F-021), và **vùng tắt tiếng** (F-051: vùng hiển thị khác biệt, sóng âm trong vùng thể hiện mức sau xử lý).
     - Âm thanh stereo/nhiều kênh hiển thị gộp thành 1 sóng âm ở MVP.
     - Hiệu năng zoom/cuộn (mục 4) vẫn đạt ≥ 30 khung hình/giây giao diện khi mọi clip đều hiển thị sóng âm (dự án 200 clip).
     - Người dùng có cách tăng chiều cao track/clip để xem sóng âm rõ hơn (Designer quyết; xem Q-F005-5).
3. **Kéo thả**
   - Given track chính có clip A, B, C, When kéo C đặt trước A, Then thứ tự thành C, A, B, không có khoảng trống, tổng thời lượng không đổi.
   - Given một clip trên track phụ, When kéo sang vị trí thời gian khác hoặc sang track khác cùng loại, Then clip di chuyển, giữ nguyên thời lượng và điểm cắt.
   - Given kéo clip track phụ chồng lên clip khác trên cùng track, Then không cho chồng: clip được đặt sang track mới (hoặc track trống gần nhất) — không ghi đè clip cũ.
   - Given kéo một clip video từ track overlay xuống track chính (và ngược lại), Then cho phép; khi vào track chính clip chèn vào vị trí giữa 2 clip gần nhất.
   - Given chọn nhiều clip (tối thiểu hỗ trợ chọn nhiều trên desktop bằng phím bổ trợ, trên mobile bằng chế độ chọn nhiều), When kéo, Then cả nhóm di chuyển giữ nguyên khoảng cách tương đối.
4. **Zoom**
   - Given dự án dài 4 giờ, When thu nhỏ tối đa, Then toàn bộ dự án hiển thị vừa vùng timeline.
   - Given bất kỳ dự án nào, When phóng to tối đa, Then mỗi khung hình (ở fps dự án) có độ rộng đủ để chọn riêng (Designer quyết kích thước cụ thể).
   - Zoom bằng chụm/mở 2 ngón (mobile, trackpad) và tổ hợp phím/con lăn (desktop); tâm zoom giữ quanh playhead hoặc vị trí con trỏ.
   - Zoom/cuộn timeline phản hồi mượt (≥ 30 khung hình/giây giao diện) với dự án 200 clip.
5. **Snap (hút)**
   - Given snap đang bật, When kéo clip/mép trim tới gần playhead, mép clip khác (mọi track), điểm đầu timeline, hoặc beat marker (khi có F-022), Then clip hút đúng vào điểm đó (sai số 0 khung) và có phản hồi nhận biết (Designer quyết; mobile có thể kèm rung nhẹ).
   - Given người dùng tắt snap, Then clip di chuyển tự do theo đơn vị 1 khung hình.
   - Mặc định: snap bật.
6. **Chọn & thao tác**
   - Given chạm/nhấn vào clip, Then clip được chọn, hiển thị các thao tác áp dụng được cho loại clip đó; chạm vào vùng trống bỏ chọn.
   - Given di chuyển playhead (kéo trên thước hoặc cuộn timeline), Then preview cập nhật khung hình tương ứng (xem F-007).
7. **Liên kết video-audio**
   - Given clip video có audio, Then audio thuộc cùng clip (không tách track) cho đến khi người dùng tách audio (F-014).
   - Given clip audio đã tách từ video, When kéo clip video trên track chính, Then audio tách rời không tự di chuyển theo (MVP). Xem câu hỏi mở.
8. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (đề xuất BA)
   - **m2 — "khoảng lặng 50 ms phân biệt được bằng mắt":** ở mức zoom tối đa, với từ ở −20 dBFS và khoảng lặng ≥ 50 ms ở ≤ −40 dBFS, chiều cao sóng âm tại khoảng lặng **≤ 20%** chiều cao tại từ, và khoảng lặng rộng **≥ 3 px** trên màn hình.

## Quy tắc nghiệp vụ & giới hạn
- Độ chính xác vị trí: 1 khung hình theo fps dự án (mặc định 30fps).
- Thời lượng tối đa dự án: tối thiểu phải hỗ trợ 4 giờ (để làm việc với nguồn livestream).
- Thời lượng tối thiểu một clip: 0,1 giây (3 khung ở 30fps).
- Tổng thời lượng dự án = điểm kết thúc muộn nhất của track chính; phần tử track phụ vượt quá cuối track chính: câu hỏi mở (đề xuất: không xuất phần vượt quá, hiển thị vùng vượt quá khác biệt).
- Mọi thao tác trên timeline ghi vào lịch sử undo (F-006).

## Trường hợp biên & lỗi
- Track chính rỗng nhưng có overlay/text: dự án dài bằng phần tử dài nhất? → theo quy tắc trên, thời lượng = 0, không export được; hiển thị gợi ý thêm clip vào track chính. (Xem câu hỏi mở.)
- Kéo clip ra ngoài trước thời điểm 0: chặn tại 0.
- Đạt số track tối đa: thông báo không thể thêm track.
- Thao tác kéo bị ngắt (cuộc gọi đến, mất focus): clip quay về vị trí trước khi kéo.

## Phụ thuộc
- F-006 (undo), F-007 (preview), F-008 (cắt), F-014 (tách audio), F-022 (beat marker, v2).
- Sóng âm là nền cho F-051 (vùng tắt tiếng), F-053 (đánh dấu từ cấm), F-054 (click tắt tiếng trên sóng âm), F-055 (vùng nhạc, phân biệt với vùng từ cấm), F-056/F-061 (chỉ báo clip/vùng đã tách nhạc, "đang xử lý", "chưa tách nhạc"), F-057 (đánh dấu đoạn nhạc/hát để duyệt).

## Câu hỏi mở
- Q-F005-1: Có cần "liên kết" (link) audio đã tách với video để di chuyển cùng nhau không?
- Q-F005-2: Phần tử track phụ vượt quá cuối track chính xử lý thế nào?
- Q-F005-3: Có cần khoá track, ẩn track, tắt tiếng cả track ở MVP không? (Đề xuất: tắt tiếng track và ẩn track là Should MVP.)
- Q-F005-4: Có cần thao tác "ripple delete" trên track phụ (xoá và dồn các phần tử phía sau)?
- Q-F005-5: Sóng âm trên clip video luôn hiển thị hay có tuỳ chọn ẩn (để tiết kiệm chỗ trên mobile)? Có cần chỉnh chiều cao từng track không?
