# F-014 Âm thanh clip: âm lượng, tắt tiếng, tách audio
Ưu tiên: Must | Giai đoạn: MVP | Trạng thái: Ready

## Bối cảnh
- P1: giảm tiếng gió/ồn ở clip, cân giọng nói với nhạc nền.
- P2: tắt tiếng game quá to, giữ giọng streamer.
- P3: tách audio để dùng file thu âm riêng thay tiếng camera, cân âm lượng giữa người nói.
Áp dụng cho clip video có audio và clip audio (nhạc, voiceover, file thu âm). Fade âm thanh là F-021 (Draft).
Tắt tiếng **một đoạn ngắn bên trong clip** (ví dụ từ chửi tục) là F-051/F-053/F-054; khi tách audio, các vùng tắt tiếng chuyển sang clip audio mới (F-051 mục 7).
Xử lý **nhạc bản quyền** trong âm thanh clip (tắt/thay nhạc theo vùng, tách nhạc khỏi giọng nói, phát hiện đoạn nhạc, giữ người nói bỏ ca sĩ) là F-055–F-061; thứ tự xử lý âm: tách nhạc (F-056/F-061) → âm lượng clip (F-014) → vùng tắt tiếng/vùng nhạc (F-051/F-055) → trộn track.

## User stories
- Là editor, tôi muốn chỉnh âm lượng từng clip để cân giữa giọng nói và nhạc.
- Là editor, tôi muốn tắt tiếng một clip nhanh mà không mất giá trị âm lượng đã chỉnh.
- Là editor talkshow, tôi muốn tách audio khỏi video để cắt/dịch audio riêng hoặc xoá đi thay bằng file thu âm.

## Acceptance criteria (Given/When/Then)
1. **Âm lượng**
   - Given chọn clip có audio, When chỉnh âm lượng, Then giá trị trong khoảng 0% – **400%** (100% = gốc), bước 1%; có thể nhập theo **dB** (−∞ … **+12 dB**, bước 0,1 dB) và hiển thị cả hai đơn vị; preview phát đúng mức mới ngay khi thả tay (≤ 300 ms).
   - Given âm lượng 400% (≈ +12 dB), Then âm thanh to hơn gốc ≈ +12 dB và không bị vỡ tiếng cứng (cần chống clipping — cách làm do Dev quyết). *(Mở rộng từ 200% ngày 2026-12-04: skill vlog — chủ dự án đẩy **mọi** clip nói chuyện lên +12 dB.)*
   - Given chọn nhiều clip, When chỉnh âm lượng, Then cùng giá trị áp dụng cho tất cả trong 1 bước undo.
   - Sóng âm trên timeline phản ánh mức âm lượng đã chỉnh.
2. **Tắt tiếng**
   - Given clip có âm lượng 70%, When bật tắt tiếng, Then clip im lặng khi phát/export; When bỏ tắt tiếng, Then trở về 70%.
   - Given track chính, When dùng "tắt tiếng toàn bộ track chính", Then mọi clip trên track chính im lặng (dùng khi chỉ dùng nhạc nền hoặc file thu âm riêng).
3. **Tách audio**
   - Given clip video có audio trên track chính hoặc overlay, When tách audio, Then tạo 1 clip audio mới trên track audio có cùng vị trí bắt đầu, thời lượng, tốc độ, âm lượng; clip video trở thành im lặng; hình và tiếng vẫn đồng bộ (lệch 0 khung) ngay sau khi tách.
   - Given đã tách, Then clip audio có thể split/trim/xoá/di chuyển độc lập (F-008, F-005).
   - Given clip video không có audio, Then thao tác tách audio không khả dụng.
   - Given undo sau khi tách, Then clip audio biến mất và clip video lấy lại âm thanh gốc.
4. **Chỉ báo**
   - Clip bị tắt tiếng hoặc âm lượng ≠ 100% có chỉ báo trên timeline.
5. **Export**
   - Given các clip có âm lượng khác nhau chồng nhau theo thời gian, When export, Then audio trộn đúng theo mức âm lượng từng clip, khớp preview.
6. **Làm rõ 2026-12-07 — trả lời báo cáo Tester** (đề xuất BA)
   - **m1 — đơn vị %:** % là hệ số nhân **biên độ** tuyến tính (100% = ×1; 200% ≈ +6,0 dB; 400% ≈ +12,0 dB; dB = 20·log10(%/100)). Hiển thị dB làm tròn 0,1.
   - **m1 — "không vỡ tiếng cứng" / chống clipping:** Given clip được đẩy tới 400% với nguồn đỉnh −6 dBFS, When export, Then bản trộn cuối **không có mẫu nào chạm 0 dBFS** và **true peak ≤ 0 dBTP** (PRD NFR-12); với nguồn đủ nhỏ để không vượt ngưỡng (ví dụ đỉnh −20 dBFS ở 400%), mức tăng đo được là +12 dB ± 0,5 dB (bộ chống clipping không được làm nhỏ tiếng khi không cần).

## Quy tắc nghiệp vụ & giới hạn
- Âm lượng là hằng số trên cả clip ở MVP (thay đổi theo thời gian: keyframe âm lượng F-030, v2).
- Âm lượng tổng của bản trộn khi export: không tự chuẩn hoá (normalize) ở MVP — xem câu hỏi mở.
- Tách audio là phi phá huỷ (không tạo file mới trên thiết bị theo yêu cầu nghiệp vụ; Dev quyết cách lưu).

## Trường hợp biên & lỗi
- Tách audio clip có tốc độ 2x: clip audio mới giữ tốc độ 2x và tuỳ chọn giữ cao độ (F-009).
- Tách audio của clip đã tách: không khả dụng.
- Nhiều nguồn chồng nhau vượt ngưỡng (âm thanh vỡ): xem câu hỏi mở về chỉ báo mức âm.

## Phụ thuộc
- F-005, F-007, F-008, F-009, F-021 (fade), F-023.

## Câu hỏi mở
- Q-F014-1: Có cần đồng hồ đo mức âm (VU meter) và cảnh báo vượt ngưỡng khi preview không?
- Q-F014-2 *(đã có dữ liệu từ skill vlog 2026-12-04)*: mức chủ dự án dùng — giọng ≈ −18 LUFS (tối đa +12 dB), nhạc ≈ −12 LUFS trước khi đặt mức theo cảnh → đặc tả ở **F-072** (v2 — chốt 2026-12-05, Q-30). Chuẩn hoá cả bản trộn khi export: chưa có yêu cầu.
- Q-F014-3 *(đã có dữ liệu)*: ducking có bảng mức đã duyệt và quy tắc chuyển mượt → **F-071** (chủ dự án chốt 2026-12-05: **M3** — Q-30).
- Q-F014-4: P3 có hay làm talkshow nhiều máy quay cần **tự đồng bộ** audio thu riêng với video theo sóng âm không? Nếu có, cần tính năng riêng.
