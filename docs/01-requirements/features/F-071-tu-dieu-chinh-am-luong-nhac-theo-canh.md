# F-071 Tự điều chỉnh âm lượng nhạc nền theo cảnh (ducking dưới lời nói, chuyển mượt bằng keyframe)
Ưu tiên: Should | Giai đoạn: **MVP (M3)** *(chủ dự án chốt 2026-12-05 — Q-30)* | Trạng thái: Ready

> Ghi chú: tính năng mới 2026-12-04 từ skill vlog của chủ dự án; trả lời dữ liệu cho Q-F014-3. Cần keyframe âm lượng (phần âm thanh của F-030). Bảng mức là **mức chủ dự án đã duyệt (12/2026)**.
>
> **Cập nhật 2026-12-05 (chủ dự án chốt Q-30):** F-071 vào **M3** (MVP), sớm hơn F-070 và F-072 (cùng ở v2). Hệ quả cho phạm vi M3 — xem mục 8.

## Bối cảnh
Nỗi đau P1: nhạc nền đè giọng nói. Chủ dự án đặt nhạc theo loại cảnh và yêu cầu nhạc **chuyển mượt**, **không nhảy bậc**, và **không để nhạc quá nhỏ**.

## User stories
- Là editor vlog, tôi muốn nhạc tự nhỏ xuống trước khi tôi nói và to lên sau khi tôi nói xong, mượt, không phải đặt keyframe tay.

## Acceptance criteria (Given/When/Then)
1. **Bảng mức mặc định** (hệ số âm lượng của track nhạc, áp sau chuẩn hoá F-072; sửa được trong cài đặt/hồ sơ creator):

   | Loại cảnh | Mức nhạc | Âm của chính clip |
   |---|---|---|
   | teaser / montage / magic / timelapse | **1,0** | teaser 15%; timelapse 70% |
   | b-roll không lời | **0,7** | 35% (vlog ăn uống: có thể ~158% để nghe không khí) |
   | dưới lời nói | **0,2** (chủ dự án thấy 0,25 hơi to; đoạn nhiều thoại có thể thấp hơn) | giọng theo F-072 |
   | cảnh "phim" (giữ tiếng gốc) | 0,15 | 100% |

2. **Nguồn loại cảnh:** từ F-070, hoặc tự nhận: đoạn có lời nói (F-036, bỏ câu ảo giác F-036 mục 13, bỏ đoạn chỉ "à/ừ") = dưới lời nói; tốc độ > 1,5x = timelapse; còn lại b-roll.
3. **Chuyển mượt**
   - Mức **giảm** (ví dụ 0,7 → 0,2): bắt đầu giảm **1,0 giây trước** điểm vào cảnh nói, đạt mức thấp đúng tại điểm vào.
   - Mức **tăng**: bắt đầu tại (hoặc 0,3 giây trước) điểm cắt, đạt mức cao sau **0,7–1,5 giây** (mặc định 1,0).
   - Không có bước nhảy mức tức thời > **1 dB** giữa hai mẫu do việc điều chỉnh gây ra (đo bằng phân tích); giữa hai bài nhạc nối nhau: bài cũ giảm về 0 trong 1,0 giây cuối, bài mới tăng từ 0 trong 0,6 giây đầu.
   - Mở đầu video: 0 → mức trong 0,6 giây; kết thúc: giữ mức tới 3–4 giây cuối rồi về 0.
4. **Kết quả là keyframe sửa được:** app tạo keyframe âm lượng trên clip nhạc; người dùng kéo/sửa/xoá từng điểm; 1 bước undo cho cả lần áp dụng.
5. **Áp lại**: khi timeline đổi, thao tác "áp lại" dựng lại keyframe theo cảnh hiện tại (dùng chung với F-070 mục 9); keyframe người dùng đã sửa tay được hỏi giữ hay ghi đè.
6. **Không quá nhỏ:** mức "dưới lời nói" không được đặt dưới **0,1** khi áp dụng tự động (cảnh báo nếu người dùng đặt thấp hơn).
7. Preview và export khớp nhau (lệch mức ≤ 0,5 dB).
8. **Phạm vi ở M3 (khi F-070, F-072, F-030 còn ở v2)**
   - **Loại cảnh:** chỉ dùng cách **tự nhận** ở mục 2 (lời nói từ F-036 → "dưới lời nói"; tốc độ > 1,5x → timelapse; còn lại b-roll) và loại cảnh người dùng **đặt tay** cho một đoạn/clip. Loại "teaser/montage/magic" và "phim" chỉ có khi người dùng đặt tay (F-070 chưa có). Given dự án không có F-070, When áp dụng F-071 cho track nhạc, Then mọi tiêu chí mục 3–7 vẫn đạt với loại cảnh tự nhận/đặt tay.
   - **Không có F-072:** mức theo bảng mục 1 nhân lên **âm lượng hiện có** của clip nhạc (F-014), không chuẩn hoá −12 LUFS trước. Khi F-072 có (v2), thứ tự áp là chuẩn hoá → mức theo cảnh như mục 1.
   - **Keyframe âm lượng:** M3 cần khả năng **keyframe âm lượng trên clip nhạc** (tạo/kéo/sửa/xoá điểm, nội suy mượt) đủ cho mục 3–4, dù F-030 (keyframe tổng quát) ở v2. Phần này thuộc F-071 ở M3; F-030 ở v2 mở rộng cho thuộc tính khác — cách chia việc do Dev quyết.
   - **Áp lại** (mục 5) hoạt động độc lập, không cần F-070.
   - Bảng mức sửa được ở **cài đặt mức ứng dụng**; sửa theo hồ sơ creator khi có hồ sơ creator (F-063, M3).
   - *(Làm rõ 2026-12-07 — trả lời Tester m1, đề xuất BA)* Ở M3, F-071 **chỉ chỉnh âm lượng track nhạc** (keyframe trên clip nhạc). Cột "âm của chính clip" trong bảng mục 1 (teaser 15%, b-roll 35%…) **không** được tự áp ở M3 — chỉ để tham khảo; tự đặt âm lượng clip video theo cảnh thuộc F-070/F-072 (v2).

9. **Chế độ nhanh "Giảm nhạc khi có giọng" cho mọi loại dự án** *(bổ sung 2026-12-17 — **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại; **Đã chốt 2026-12-17 theo đề xuất (Q-F071-1, Q-41f): M3** cùng F-071, không tách mã)*
   - Ngoài vlog, dùng cho highlight/talkshow có thêm nhạc nền (F-018, F-055 nhạc thay thế, F-058). Một nút bật/tắt trên track nhạc: chỉ dùng **hai mức** — "có giọng" (mặc định **0,2**) và "không giọng" (mặc định **1,0**, hoặc mức hiện tại của clip nhạc), cùng quy tắc chuyển mượt mục 3, gộp lời ngắn như Trường hợp biên; không cần phân loại cảnh.
   - Nguồn "có giọng": lời nói trên **mọi track không phải nhạc** (clip video, voiceover F-020) — từ F-036 nếu có, nếu chưa có nhận dạng thì từ **phát hiện có tiếng nói** theo năng lượng/âm thanh (offline, không cần F-036 — đề xuất BA) để dùng được ngay từ M2/M3 trên dự án chưa chạy phụ đề.
   - Given clip highlight có giọng streamer liên tục và nhạc thay thế ở mức 1,0, When bật chế độ nhanh, Then trong mọi khoảng có giọng nhạc ở 0,2 ± 0,5 dB; khoảng không giọng ≥ 3 s nhạc lên 1,0; không có bước nhảy > 1 dB.
   - **Giới hạn:** chỉ giảm **track nhạc riêng**; nhạc đã trộn sẵn trong tiếng gốc livestream không giảm được bằng tính năng này (cần F-056 tách nhạc + F-055).
   - Đã có trong backlog từ trước (F-071) — mục này chỉ mở rộng phạm vi; Q-F071-1.

## Quy tắc nghiệp vụ & giới hạn
- Chỉ tác động track nhạc nền (F-018) được chọn; không đụng âm clip video.
- Offline, không dùng tính năng trả phí/bên thứ ba.
- *(2026-12-24 — đề xuất BA, chưa chốt: Q-F021-2, Q-F018-2)* Clip nhạc thêm bằng F-018 đã có sẵn fade F-021 và có thể đã hạ âm lượng tay. Khi áp F-071: không tạo thêm đoạn tăng/giảm ở đầu clip nào đã có fade (tránh fade hai lần — F-021 quy tắc 8); âm lượng khác 100% thì hỏi có đưa về 100% không (tránh nhân mức hai lần — F-018 quy tắc 8).

## Trường hợp biên & lỗi
- Lời nói rất ngắn (< 1 giây) cách nhau < 2 giây: gộp thành một khối để nhạc không "nhấp nhô".
- Clip nói chuyện nhưng nhận dạng không ra lời (gió): người dùng đặt loại cảnh tay.

## Phụ thuộc
- F-018 (M2), F-014 (M1), F-036 (M3), F-021 (fade, M2). Keyframe âm lượng: tự có ở M3 (mục 8); F-030 (v2) mở rộng.
- Tuỳ chọn, khi có (v2): F-070 (loại cảnh từ dựng vlog), F-072 (chuẩn hoá trước khi áp mức).

## Tình trạng cài đặt (2026-12-26, Windows)
**Đã có:** công tắc "Giảm nhạc khi có giọng" (mục 9) và panel "Âm lượng theo cảnh" (mục 1–8); đường âm lượng kéo, thêm, xoá được trên clip nhạc; dải Cảnh và đặt tay loại cảnh; bảng mức sửa được ở mức app; hỏi giữ/ghi đè điểm sửa tay; hỏi đưa về 100% (Q-F018-2); trợ lý AI dùng được qua `music.auto_volume`. Giao kèo: `docs/03-architecture/m3-music-auto-volume.md`.

**Cách làm khác bản trên:**
- Tìm lời nói bằng mô hình phát hiện giọng kèm app; đoạn đã nhận dạng lời thì dùng kết quả đó. Không phải chạy phụ đề trước.
- Hai đoạn nói cách nhau dưới 3,0 s được gộp (thay quy tắc 1 s / 2 s ở Trường hợp biên), để nhạc không lên xuống liên tục.
- Đầu và cuối bài dùng fade F-021 đang có, không tạo thêm điểm (Q-F021-2).
- Đổi, thêm, tách clip video thì app chỉ báo "Cảnh đã thay đổi · Áp lại", không tự áp.
- Nhạc thay thế của vùng nhạc (F-055) được bỏ qua khi áp cho mọi clip nhạc.

**Đo trên app thật (hai video nói chuyện, 3,5 phút):** mức nhạc trong file xuất lệch trung vị 0,01 dB, 95% số điểm đo dưới 0,11 dB. So với 552 từ nhận dạng được: clip đã có phụ đề thì 552 từ đều nằm lúc nhạc nhỏ; chỉ dùng mô hình phát hiện giọng thì 547 (hai từ bị bỏ sót hẳn). Tìm đoạn nói: khoảng 15 giây cho 1 giờ tiếng khi máy rảnh, chậm hơn nhiều khi máy bận.

**Chưa kiểm:** bấm tay trên giao diện; vlog có nhiều cảnh không lời; nhạc hoặc tiếng hát sẵn trong clip có thể bị coi là giọng; macOS, iPhone.

**Chưa có:** bảng mức theo creator (chờ hồ sơ creator F-063); kính lúp khi kéo điểm trên điện thoại.

## Câu hỏi mở
- *(Đã chốt 2026-12-05)* Q-30: F-071 vào **M3**.
- **Q-F071-1 — Đã chốt 2026-12-17 (theo đề xuất):** có, M3, mức mặc định 0,2 sửa được. Câu gốc: Chế độ nhanh "Giảm nhạc khi có giọng" (mục 9) cho highlight/talkshow — có cần ở M3 không, và mức 0,2 khi có giọng có hợp với nhạc thay thế trong highlight không? Đề xuất BA: có, M3, mức mặc định 0,2 sửa được.
