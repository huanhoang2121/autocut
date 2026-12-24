# F-009 Tốc độ clip (hằng số)
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

> **Cập nhật 2026-12-04 (từ skill vlog của chủ dự án):** chủ dự án làm **timelapse** cho đoạn tĩnh dài (ăn uống quay đặt máy cố định) ở tốc độ **30–55x** (gói đoạn dài vào 8 nhịp nhạc) và đoạn tua **10x** trong video review → mở rộng phạm vi tốc độ tới **100x** (mục 1, Quy tắc). Âm thanh timelapse **giữ lại** (âm lượng 70%), không tắt.

## Bối cảnh
P1 tua nhanh đoạn di chuyển trong vlog, làm **timelapse** đoạn tĩnh dài (30–55x), làm slow-motion đoạn đẹp; P2 làm chậm khoảnh khắc đắt giá trong highlight. MVP chỉ có tốc độ hằng số cho cả clip; tốc độ biến thiên (curve) là F-010 (v2).

## User stories
- Là editor vlog, tôi muốn tăng tốc clip 4x để rút gọn đoạn đi đường.
- Là editor highlight, tôi muốn làm chậm 0,5x khoảnh khắc ghi bàn.
- Là editor, tôi muốn giữ nguyên cao độ giọng khi đổi tốc độ nhẹ để giọng không bị méo.

## Acceptance criteria (Given/When/Then)
1. Given chọn clip video hoặc audio, When đặt tốc độ, Then giá trị nằm trong khoảng 0,1x – 100x; bước chỉnh 0,1x trong khoảng 0,1x – 10x và 1x trong khoảng 10x – 100x; nhập số trực tiếp được; có các giá trị nhanh: 0,25x, 0,5x, 1x, 1,5x, 2x, 4x, 10x, 30x.
   - Có thao tác **"vừa với thời lượng"**: nhập thời lượng đích trên timeline (ví dụ bằng 8 nhịp nhạc — F-070) → app tính tốc độ = thời lượng nguồn đã trim / thời lượng đích (làm tròn 0,001x), trong giới hạn 0,1x–100x.
   - Given clip 10 phút nguồn ở 50x, Then thời lượng trên timeline 12,0 giây (sai số ≤ 1 khung) và preview/export mượt theo NFR-02 (Dev được bỏ khung nguồn khi tốc độ cao).
2. Given clip dài 20,0 giây ở 1x, When đặt 2x, Then thời lượng trên timeline thành 10,0 giây (sai số ≤ 1 khung); các clip sau trên track chính dồn lên tương ứng.
3. Given clip dài 10,0 giây ở 1x, When đặt 0,5x, Then thời lượng thành 20,0 giây; các clip sau dồn ra sau.
4. Given tốc độ ≠ 1x và tuỳ chọn "giữ cao độ" bật (mặc định bật), When phát, Then giọng nói giữ cao độ gốc (không bị "chipmunk"/trầm) trong khoảng 0,5x – 2x; ngoài khoảng này âm thanh được phép méo.
5. Given tuỳ chọn "giữ cao độ" tắt, Then cao độ thay đổi tỉ lệ với tốc độ.
6. Given clip có tốc độ ≠ 1x, Then trên clip hiển thị chỉ báo tốc độ (ví dụ "2.0x").
7. Given clip 60fps nguồn ở 0,5x trong dự án 30fps, When phát/export, Then chuyển động mượt (dùng đủ khung nguồn, không lặp khung). Với nguồn 30fps ở 0,5x, cho phép lặp khung (nội suy khung là ngoài phạm vi MVP).
8. Given đặt tốc độ trên clip ảnh tĩnh hoặc text, Then tuỳ chọn tốc độ không khả dụng.
9. Given đổi tốc độ, Then 1 bước undo; preview cập nhật trong ≤ 300 ms.
10. Given clip có tốc độ 4x, When export, Then thời lượng và hình/tiếng trong file export khớp preview (lệch ≤ 1 khung).
11. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (đề xuất BA)
    - **m1 — "mượt theo NFR-02" ở tốc độ cao (ví dụ 50x):** bỏ khung **nguồn** là có chủ đích, không tính là rớt. Đo theo khung **đầu ra** của timeline: khi phát 1080p30, số khung timeline không được hiển thị đúng hạn **≤ 5%**; mỗi khung timeline hiển thị một khung nguồn **khác** khung trước (không đứng hình), trừ khi nguồn hết khung.
    - **m7 — "chuyển động mượt":** theo PRD NFR-12 và ý ở trên (khung đầu ra).

## Quy tắc nghiệp vụ & giới hạn
- Phạm vi: 0,1x – 100x (bước 0,1x tới 10x; bước 1x trên 10x, hoặc giá trị tính từ "vừa với thời lượng"). Trên 2x âm thanh được phép méo (mục 4) nhưng vẫn phát/export (timelapse giữ âm).
- Tốc độ áp dụng cho cả clip; audio gắn với clip video đổi tốc độ cùng.
- Thời lượng clip mới = thời lượng nguồn đã trim / tốc độ, làm tròn tới khung gần nhất.
- Đổi tốc độ không làm thay đổi điểm cắt trong nguồn (đoạn nguồn giữ nguyên).
- Nếu tăng tốc làm clip < 0,1 giây: chặn ở giá trị tốc độ lớn nhất còn hợp lệ và thông báo.

## Trường hợp biên & lỗi
- Clip có transition hai đầu: transition giữ nguyên thời lượng; nếu clip mới ngắn hơn tổng thời lượng transition thì transition được rút ngắn tự động.
- Đổi tốc độ clip audio đã tách (F-014): độc lập với clip video gốc.
- Văn bản/phụ đề gắn theo thời gian của clip (khi có F-036): câu hỏi mở — có tự co giãn theo không.

## Phụ thuộc
- F-005, F-007, F-008, F-014, F-023.

## Tình trạng cài đặt (2026-12-24, Windows)
**Đã có:** 0,1x–100x bằng mức có sẵn, ô số hoặc thanh trượt; "Vừa với thời lượng"; đổi nhiều clip một lúc; phím Shift+T, menu chuột phải, nhãn tốc độ trên clip. Giữ cao độ trong 0,5x–2x, ngoài khoảng đó cao độ đổi theo tốc độ. Sóng âm, ảnh nhỏ, vùng che từ tục, phụ đề và clip con đi theo tốc độ. Trợ lý AI dùng `clip.set_speed`, `clip.fit_duration`.

**Chưa có / chưa kiểm:** phụ đề tự co giãn khi đổi tốc độ sau khi đã tạo (Q-F009-2); từ 8x hình có thể lệch vài khung nguồn.

**Đo trên clip thật 1080×1920, nền mờ, xuất 720p (laptop Windows):** 1,5x xuất 94 khung/giây, 8x và 30x 17–18 khung/giây; phát ở 8x theo kịp thời gian thực, 30x chạy hết clip. Chưa đo số khung bị bỏ khi phát.

## Câu hỏi mở
- Q-F009-1: Có cần áp dụng tốc độ cho nhiều clip cùng lúc?
- Q-F009-2: Khi đổi tốc độ clip đã có phụ đề tự động (F-036), phụ đề có tự co giãn theo không?
