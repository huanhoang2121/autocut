# F-070 Tự dựng vlog theo nhịp nhạc (teaser, montage theo beat, timelapse, "magic jump cut", chỉnh nhạc lại sau khi sửa)
Ưu tiên: Should | Giai đoạn: **v2** *(chủ dự án chốt 2026-12-05 — Q-30)* | Trạng thái: Ready

> Ghi chú: tính năng mới 2026-12-04, rút từ skill dựng vlog của chủ dự án (persona P1). Skill hiện dựng vlog bằng script rồi chủ dự án duyệt/sửa trong app edit hiện tại. Đề xuất **gộp F-040 "Auto cut theo nhạc"** (Could v3) vào tính năng này và **nâng F-022 Beat marker** lên Should v2 vì là đầu vào bắt buộc — chủ dự án chốt (Q-30).
>
> **Cập nhật 2026-12-05 (Q-30 chốt một phần):** F-070 ở **v2** (đã chốt). F-071 (âm lượng nhạc theo cảnh) vào **M3** — khi chưa có F-070, F-071 tự nhận loại cảnh (F-071 mục 2). **Chưa chốt** (giữ mở trong Q-30): gộp F-040 vào F-070 và nâng F-022 lên Should — backlog giữ nguyên F-022 Could v2, F-040 Could v3.
> Quy tắc có nguồn là skill ("hard rules from his feedback"); số liệu khác ghi "đề xuất BA".

## Bối cảnh
- Chủ dự án quay vlog du lịch/ăn uống và video review/DIY bằng camera hành trình cầm tay, dựng **9:16 1080×1920**, **không có chữ trên màn hình**: nói trước camera + cảnh b-roll góc nhìn thứ nhất, nhạc chạy suốt.
- Dạng **vlog (5–15 phút)**: teaser 10–17 giây các cảnh đẹp nhất → câu chuyện theo thứ tự thời gian (khối nói chuyện, mỗi khối theo sau 1–3 cảnh b-roll trọn nhịp) → kết ("cảm ơn"). Ít lời (ăn uống đặt máy cố định): cảnh tốc độ thật ~8 giây + **timelapse** các đoạn tĩnh dài.
- Dạng **review/DIY (~4 phút)**: teaser kết quả → mở hộp + giải thích → chỉ **bước cuối** của tháo lắp (ghép được 2 clip) → so sánh cũ/mới → phần làm tay dài nén bằng **"magic jump cut"** (các bước nối nhau, 3 nhịp mỗi bước) hoặc đoạn tua 10x → lắp → dùng thử → "ok, cảm ơn mọi người". Review có transition ghép nhẹ **0,47 giây trên mọi điểm cắt** (F-024).

## Thuật ngữ
- **Loại cảnh:** `teaser`, `nói chuyện`, `b-roll`, `magic` (jump cut theo nhịp), `timelapse`, `phim` (cảnh quay màn hình rạp/clip có bản quyền ngắn — giữ tiếng gốc).
- **Nhịp (beat):** mốc phách của bài nhạc do F-022 phát hiện. Bài có tempo > 150 BPM được tính **một nửa** số phách.
- **Hàng nhạc theo phần:** mỗi phần (teaser, câu chuyện…) có danh sách bài phát nối tiếp; hết bài thì chuyển bài kế **tại một điểm cắt**, hết danh sách thì quay vòng.

## User stories
- Là editor vlog, tôi muốn chọn thư mục footage, đánh dấu đoạn dùng và loại cảnh, để app dựng sẵn bản cắt khớp nhịp nhạc.
- Là editor, tôi muốn sau khi tôi sửa video, bấm "chỉnh nhạc lại cho khớp" để nhạc và mức âm được dựng lại mà không mất phần tôi đã sửa.

## Acceptance criteria (Given/When/Then)
1. **Đầu vào**
   - Chọn thư mục/clip (tới 100 clip, 1080p/4K); app sắp clip theo **thời điểm quay** (metadata hoặc tên file).
   - Clip có cờ xoay (quay dọc) hiển thị đúng chiều; clip 4:3 tự phóng (≈ 1,333) để lấp 9:16; clip quay ngang không cờ xoay → gợi ý xoay 90° + phóng 1,778 (người dùng xác nhận).
   - Người dùng tạo **kịch bản cắt**: danh sách đoạn (clip, điểm vào/ra, loại cảnh), phần nhạc, bài cho teaser; app gợi ý ban đầu (đoạn có lời = nói chuyện theo F-036, còn lại = b-roll), người dùng sửa.
2. **Teaser**: tổng **10–17 giây**; mỗi cảnh **2–4 nhịp**; nhạc mức 1,0; âm clip 15%.
3. **Cắt theo nhịp**
   - Mọi điểm cắt giữa hai cảnh rơi **đúng một nhịp** của bài đang phát (lệch ≤ **1 khung**).
   - Cảnh montage/b-roll dài **2–3 nhịp** mặc định (**không** dưới 2 nhịp — "1 nhịp quá ngắn"); trong câu chuyện, b-roll sau khối nói chuyện dài **≥ 3 nhịp**, làm tròn tới nhịp gần nhất với độ dài người dùng đặt.
   - Khối **nói chuyện**: điểm vào/ra được dời tới **khoảng nghỉ** gần nhất trong ±0,7 giây (điểm năng lượng thấp nhất), rồi điểm ra kéo tới **nhịp kế tiếp** — không cắt giữa từ (kiểm như F-063 mục 5: 0 chữ bị cắt).
   - Không kéo cảnh quá hết clip nguồn: nếu nhịp đích vượt nguồn, lùi về nhịp gần nhất còn trong nguồn.
4. **Timelapse**: đoạn đánh dấu timelapse được nén vào **8 nhịp** bằng tốc độ hằng số (thường 30–55x — F-009 "vừa với thời lượng"); âm clip **giữ 70%**.
5. **Magic jump cut**: chuỗi bước (ví dụ mở da → bỏ da → đặt mút mới → bọc da xong), mỗi bước **3 nhịp** (cấu hình 2–4), nhạc mức 1,0.
6. **Nhạc**
   - Chỉ chọn bài trong Nhạc của tôi (F-058) **không** bị cấm; mỗi phần một hàng bài; chuyển bài tại điểm cắt khi bài hiện tại còn < 1,5 giây trước nhịp cuối (đề xuất từ skill); bài mới bắt đầu ở **nhịp đầu tiên** của bài.
   - Mức âm theo loại cảnh và đường chuyển mượt: **F-071**. Chuẩn hoá loudness từng bài: **F-072**.
   - Nhạc mở đầu: tăng từ 0 lên mức trong **0,6 giây**; kết thúc: giữ mức tới 3–4 giây cuối rồi giảm về 0 (F-021).
7. **Transition cho review**: tuỳ chọn "transition trên mọi điểm cắt" (mặc định tắt; preset review: ghép mờ 0,47 giây — F-024).
8. **Kết quả**: một dự án 9:16 thường (F-001) với track video + track nhạc; báo tổng thời lượng và thời lượng theo loại cảnh; độ dài mục tiêu do người dùng nhập — lệch > 10% thì báo.
9. **Chỉnh nhạc lại sau khi sửa video ("remusic")**
   - Given người dùng đã sửa video (xoá/thêm/kéo dài cảnh, đổi tốc độ), When chọn "chỉnh nhạc lại cho khớp", Then app **giữ nguyên** mọi cảnh video, âm lượng clip và chỉnh sửa của người dùng, chỉ dựng lại track nhạc: hàng bài theo phần, đoạn teaser giữ bài teaser tới mốc kết thúc teaser, chuyển bài tại điểm cắt, và đường âm lượng nhạc (F-071).
   - Loại cảnh được phân lại tự động: cảnh tốc độ > 1,5x = timelapse; cảnh nằm trong teaser = teaser; cảnh có lời (F-036) chiếm > 30% thời lượng = nói chuyện; cảnh "magic" dài > 3 giây = nói chuyện; còn lại theo kịch bản gốc hoặc b-roll.
   - 1 bước undo; hoàn tất ≤ **10 giây** cho vlog 15 phút desktop tham chiếu (đề xuất BA).
10. Mọi xử lý offline; không dùng hiệu ứng/tài nguyên của sản phẩm khác.

## Quy tắc nghiệp vụ & giới hạn
- Vlog của chủ dự án **không có chữ trên màn hình**, **giọng nằm trong clip** (không tách sang track riêng, **không khử ồn**) — app không tự thêm phụ đề/khử ồn cho loại dựng này.
- Cảnh quay rạp chiếu/clip có bản quyền ngắn được dùng **kèm tiếng gốc** (loại `phim`, nhạc dưới 15%); bỏ phần máy quay bị nghiêng.

## Trường hợp biên & lỗi
- Không có beat (bài không nhịp rõ): báo, cho cắt theo độ dài cố định.
- Clip gió/ồn khiến nhận dạng sai: người dùng đổi loại cảnh tay.
- Thiếu bài trong hàng: quay vòng hàng bài của phần.

## Phụ thuộc
- F-022 (beat marker — đề xuất nâng Should v2), F-009 (tốc độ tới 100x), F-014, F-018, F-021, F-024, F-036 (nhận lời nói), F-058 (nhạc, danh sách cấm), F-071, F-072. Thay thế/gộp F-040.

## Câu hỏi mở
- *(Đã chốt 2026-12-05)* Q-30 phần giai đoạn: F-070 v2, F-071 M3, F-072 v2.
- Q-30 (phần còn mở, chưa chốt): **gộp F-040 vào F-070**? **nâng F-022 beat marker lên Should**? (F-022 là đầu vào bắt buộc của F-070.)
