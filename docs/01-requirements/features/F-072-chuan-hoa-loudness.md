# F-072 Chuẩn hoá độ lớn (loudness) giọng nói và nhạc nền
Ưu tiên: Should | Giai đoạn: **v2** *(chủ dự án chốt 2026-12-05 — Q-30)* | Trạng thái: Ready

> Ghi chú: tính năng mới 2026-12-04 từ skill vlog của chủ dự án; dữ liệu cho Q-F014-2. Mức đích là **mức chủ dự án đang dùng**. Đo loudness theo chuẩn tích phân (LUFS) có báo đỉnh (dBFS).

## User stories
- Là editor vlog, tôi muốn mọi clip nói chuyện to đều nhau và mọi bài nhạc cùng độ lớn, không phải chỉnh tay từng clip.

## Acceptance criteria (Given/When/Then)
1. **Giọng nói (clip nói chuyện)**
   - Given chọn clip (hoặc "mọi clip nói chuyện"), When chuẩn hoá giọng, Then app đo loudness phần **đang dùng** của clip và đặt âm lượng clip (F-014) = **−18 LUFS − mức đo**, giới hạn trong **−8 … +12 dB**, và không để đỉnh vượt **+3 dBFS** trước chống clipping (theo skill; chủ dự án đẩy mọi clip nói lên +12 dB).
   - Sau áp dụng, clip đo lại đạt **−18 ± 1 LUFS** khi không bị chặn bởi giới hạn; clip bị chặn hiển thị "đã đạt giới hạn +12 dB".
   - **Không** khử ồn, **không** tách giọng sang track riêng (quy tắc của chủ dự án).
2. **Nhạc nền**
   - Mỗi bài trong Nhạc của tôi (F-058) được đo loudness một lần khi thêm (lưu kèm mục). Khi dùng làm nhạc nền, hệ số khuếch đại = min(1,0; 10^((−12 − mức đo)/20)) để đưa bài về **≈ −12 LUFS** (chỉ giảm, không tăng); mức theo cảnh (F-071) nhân thêm sau đó.
3. **Hiệu năng**: đo một clip 60 giây ≤ **2 giây**; 50 clip chạy nền song song, có tiến độ (desktop tham chiếu, đề xuất BA).
4. 1 bước undo cho mỗi lần áp dụng; người dùng chỉnh tay sau đó được.
5. Mức đích (−18 / −12 LUFS) và giới hạn (+12 dB) sửa được trong cài đặt/hồ sơ creator.
6. **Chuẩn hoá bản trộn khi xuất (cho mạng xã hội)** *(bổ sung 2026-12-17 — **tham khảo tính năng** từ một dự án mã nguồn mở cùng loại; **Đã chốt 2026-12-17 theo đề xuất (Q-F072-1): v2, mặc định tắt**)*
   - **Đối chiếu thông số:** mục 1–2 đo **từng clip trước khi trộn** (giọng −18 LUFS, nhạc −12 LUFS rồi nhân mức theo cảnh F-071) — đây là cân bằng **bên trong** video. Đích **−14 LUFS** là độ to **của cả file xuất** (tích phân toàn bài, sau khi trộn) — mức thường dùng cho video đăng mạng xã hội. Hai thông số **không mâu thuẫn**, áp nối tiếp: cân từng clip (mục 1–2) → trộn → chuẩn hoá bản trộn (mục 6). Bản trộn giọng −18 + nhạc 0,2 thường ra khoảng −17 … −15 LUFS, nên bước này chủ yếu **tăng nhẹ** cả bài.
   - Tuỳ chọn trong hộp xuất (F-023, F-074): **"Chuẩn hoá độ to: Tắt / −14 LUFS (mạng xã hội) / Tuỳ chỉnh (−23 … −9 LUFS)"**; mặc định **Tắt** (Đã chốt 2026-12-17 — Q-F072-1); preset xuất của hồ sơ creator đặt được.
   - Given bật −14 LUFS, When xuất, Then file xuất đo được **−14 ± 1 LUFS** tích phân và **true peak ≤ −1 dBTP** (đề xuất BA; khác mức ≤ 0 dBTP chung của PRD NFR-12 vì nhiều nền tảng nén lại tiếng sau khi tải lên); cân bằng giữa giọng và nhạc **không đổi** (chỉ một hệ số chung + giới hạn đỉnh).
   - Bản quá nhỏ cần tăng > **+12 dB** → chỉ tăng tới +12 dB và báo; video không có tiếng → bỏ qua.
   - Xuất lô (F-074): mỗi clip con chuẩn hoá riêng.
   - Thời gian thêm do đo: ≤ **10%** thời gian xuất (đề xuất BA).

## Quy tắc nghiệp vụ & giới hạn
- ~~Chuẩn hoá cả bản trộn khi export: ngoài phạm vi (chưa có yêu cầu).~~ *(2026-12-17: có ở mục 6 — tuỳ chọn khi xuất, mặc định tắt.)*
- Offline.

## Trường hợp biên & lỗi
- Clip gần như im lặng (< −50 LUFS): không tăng, báo "không đủ tín hiệu".
- Clip có đỉnh rất cao (tiếng va đập): giới hạn đỉnh khống chế mức tăng.

## Phụ thuộc
- F-014 (âm lượng tới +12 dB), F-058, F-018, F-071, F-070.

## Câu hỏi mở
- **Q-F072-1 — Đã chốt 2026-12-17 (theo đề xuất):** giữ v2, mặc định tắt, bật theo hồ sơ creator/hộp xuất. Câu gốc: Chuẩn hoá bản trộn khi xuất (mục 6): bật mặc định −14 LUFS cho mọi lần xuất/highlight, hay để tắt và bật theo hồ sơ creator? Có muốn kéo riêng mục 6 lên M3 (phần này độc lập, không cần mục 1–2)? Đề xuất BA: giữ v2, mặc định tắt; nếu team đang bị nền tảng hạ/nâng tiếng thì kéo M3 và bật mặc định cho preset highlight.
- *(Đã chốt 2026-12-05)* Q-30: F-072 ở **v2**. Lưu ý: F-071 vào M3 trước F-072 — ở M3, F-071 áp mức nhạc lên âm lượng hiện có của bài (chưa chuẩn hoá −12 LUFS), xem F-071.
