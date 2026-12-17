# F-077 Tự phóng to nhẹ ở câu nhấn mạnh (punch-in zoom)
Ưu tiên: Should | Giai đoạn: **v2** — **Đã chốt 2026-12-17** (bản "zoom bậc" không cần keyframe; Q-F077-1, Q-41b) | Nền tảng: Windows, macOS, iOS (Android khi có F-036) | Trạng thái: Ready

> **Nguồn (2026-12-17):** **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại (không ghi tên). Chủ dự án đồng ý đưa vào backlog.
>
> **Tách bản đơn giản khỏi F-030:** F-030 (keyframe + easing, zoom chuyển động mượt) vẫn ở v2. F-077 bản đầu chỉ cần **zoom bậc** — một đoạn clip được phóng to cố định (cắt cảnh nhảy, không chuyển động), làm được bằng split + scale của F-008/F-013 sẵn có, **không phụ thuộc F-030**. Kiểu "zoom trượt mượt" chỉ có khi có F-030.
>
> **Lý do v2:** cần F-036 (M3) để biết câu nói; giá trị chủ yếu cho video tự quay một người nói (vlog, talkshow thu sẵn); highlight livestream ít dùng (khung 16:9 nhỏ trong 9:16). Nếu Dev thấy rẻ, có thể kéo vào cuối M3 (Q-F077-1).

## Bối cảnh
- Video nói chuyện một khung hình dễ nhàm; editor thường phóng to 10–20% ở câu quan trọng/câu đùa, rồi trở lại khung gốc, tạo nhịp mà không cần quay nhiều góc. Làm tay: split hai lần + chỉnh scale mỗi chỗ.

## User stories
- Là editor vlog, tôi muốn app tự phóng to nhẹ ở các câu nhấn mạnh để video có nhịp mà không phải split/scale tay từng chỗ.
- Là editor, tôi muốn chỉnh mức zoom, bỏ chỗ không hợp và đặt zoom tay ở câu bất kỳ.

## Acceptance criteria (Given/When/Then)
1. **Tìm câu nhấn mạnh** (offline, dùng F-036 + âm thanh)
   - Dấu hiệu (đề xuất BA, cấu hình được): độ to lời nói của câu cao hơn trung bình 30 giây quanh đó ≥ **3 dB**; câu kết thúc bằng "!" hoặc "?"; có từ nhấn mạnh trong danh sách (mặc định: "quan trọng", "thật sự", "cực kỳ", "nhớ nhé", "chú ý", "đỉnh", "vãi" — chỉnh được); tiếng cười ngay sau câu.
   - Khoảng cách tối thiểu giữa hai chỗ zoom: **8 giây** (đề xuất BA); mật độ mặc định ≈ 1 chỗ / 20–40 giây.
2. **Zoom bậc (bản đầu)**
   - Given một câu nhấn mạnh, When áp dụng, Then đoạn từ đầu câu (− 0,1 s) tới cuối câu (+ 0,3 s) được tách thành đoạn riêng và phóng to **115%** (mặc định; chỉnh được **105–150%**), tâm zoom ở giữa khung hoặc ở **mặt người nói** nếu có F-078; hết đoạn trở về 100%.
   - Ảnh sau zoom không lộ viền/nền (zoom luôn phủ kín khung); nguồn độ phân giải thấp hơn khung xuất × mức zoom → cảnh báo "có thể mờ" (đề xuất BA: khi nguồn bị phóng > 1,5 lần so với 1:1).
   - Kiểu **xen kẽ** (Should): chỗ zoom liên tiếp xen kẽ 100% → 115% → 100%; tuỳ chọn "giữ zoom tới câu sau" để tạo nhịp cắt cảnh.
3. **Zoom trượt** (chỉ khi có F-030): chuyển mượt vào/ra trong 0,2–0,6 s — ngoài phạm vi bản đầu.
4. **Duyệt và sửa**
   - Trước khi áp: danh sách chỗ đề xuất (thời điểm, câu, lý do), xem thử, chọn/bỏ; không có điểm số.
   - Sau khi áp: mỗi chỗ zoom là đoạn clip thường (sửa scale/vị trí như F-013, xoá để bỏ); cả lần áp = **1 bước undo**.
   - **Zoom tay:** chọn một câu trong phụ đề/transcript → "Phóng to câu này" (1 bước undo).
   - Chạy lại khi đã sửa tay → hỏi Giữ chỗ đã sửa / Thay (như F-063 DQ-29).
5. **Không phá các lớp khác:** chữ, phụ đề, logo, bố cục vùng F-064 **không** bị phóng theo (chỉ lớp hình của clip nguồn); dự án dùng bố cục F-064 → zoom áp trong từng vùng hay bỏ qua: đề xuất BA **bỏ qua** dự án F-064 ở bản đầu, báo rõ.

## Quy tắc nghiệp vụ & giới hạn
- Chỉ áp cho clip video có lời nói trên track chính; không áp cho ảnh tĩnh, clip tốc độ ≠ 1x.
- Không gắn điểm số hiển thị.

## Trường hợp biên & lỗi
- Câu nhấn mạnh quá ngắn (< 0,6 s) → không zoom (nháy hình khó chịu).
- Câu dài > 8 s → chỉ zoom 3 s cuối (đề xuất BA).
- Người nói ra khỏi khung khi zoom (không có F-078) → người dùng chỉnh vị trí tay.

## Phụ thuộc
- F-036, F-008 (split), F-013 (scale/vị trí), F-006, F-078 (tâm zoom theo mặt — tuỳ chọn), F-030 (zoom trượt — v2), F-075 (lệnh "bớt zoom"/"tắt zoom" — F-075 mục bổ sung 2026-12-17).

## Câu hỏi mở
- ~~**Q-F077-1:** v2 hay cuối M3? Mức zoom mặc định?~~ **Đã chốt 2026-12-17 (theo đề xuất):** **v2**, mức mặc định **115%** (chỉnh 105–150%).
- **Q-F077-2** *(còn mở — BA chưa có đề xuất; trong lúc chờ, bản đầu bỏ qua dự án dùng bố cục F-064 như mục 5)*: Highlight livestream 9:16 có cần zoom tự động trong khung 16:9 không, hay chỉ cho video tự quay?
