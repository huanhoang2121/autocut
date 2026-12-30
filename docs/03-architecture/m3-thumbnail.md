# M3 — Trình sửa thumbnail thủ công (F-066)

Yêu cầu: `docs/01-requirements/features/F-066-trinh-sua-thumbnail.md` · Luồng: `docs/02-design/flows/F-066-thumbnail.md`

## 1. Cách làm
- **Vẽ bằng canvas của Flutter**, một hàm vẽ duy nhất (`ThumbPainter`) cho màn hình sửa, ô xem nhỏ, so sánh và xuất ảnh: ảnh xuất ra luôn khớp màn hình. Engine không biết gì về thumbnail.
- Engine chỉ góp: khung gốc đúng khung (`ac_thumbnails_start`, `accurate`), khung đã dựng (preview xuất ra CPU), danh sách font, dò từ cấm.
- **Ảnh khung hình được lưu thành PNG** trong dự án khi lấy; mất file nguồn thì thumbnail vẫn mở và xuất được.

## 2. Lưu trữ
```
<dự án>/thumbnails/thumbnails.json     bộ thumbnail (formatVersion 1), ghi file tạm rồi đổi tên
<dự án>/thumbnails/img_<id>.png        ảnh của các lớp và nền
<AppData>/thumbnail_templates/<id>/    mẫu do người dùng lưu: template.json + ảnh cố định (logo, nền)
```
- Tự lưu 0,4 s sau mỗi thay đổi, và ngay khi đóng. File đang bị chương trình khác giữ thì tự thử lại (báo người dùng từ lần thứ 4). Ảnh không còn dùng được dọn khi mở bộ thumbnail (lúc đó chưa có undo).
- File hỏng hoặc của bản mới hơn: không ghi đè; giữ bản hỏng thành `thumbnails.json.bad`, bản mới hơn thì chỉ báo.
- Nhân bản dự án (`ac_project_duplicate`) chép cả thư mục. Gói `.acpkg` mang theo ở `project/thumbnails/<tên>` (không bắt buộc: gói cũ, app cũ vẫn đọc được). Chỉ nhận `thumbnails.json` và `img_[A-Za-z0-9_-]+.png`, ≤ 64 MB/file, ≤ 400 file.

## 3. Mô hình
Phương án: `{id, name, size:[w,h], background, layers[], subclipId?, exportAs}`; `chosenId` ở cấp bộ.
Lớp chung: `{id, type:image|text|shape, x, y, scale, rot, flipX, flipY, opacity, hidden, locked}`.
- `x, y` = tâm lớp theo phần của canvas (lớp chữ: `x` là mép căn, `y` là giữa khối đo từ đỉnh chữ hoa dòng đầu tới chân chữ dòng cuối, không tính dấu). Đổi kích thước canvas giữ nguyên %.
- Cỡ chữ, viền, bóng tính bằng px của canvas có cạnh ngắn 720; canvas khác nhân theo cạnh ngắn / 720.
- Ảnh: `file, w, h, crop[l,t,r,b], fit:cover|contain`, `source{kind:raw|built|file, locator, timeFl}`. `scale` 1 = vừa phủ kín (cover) hoặc vừa lọt (contain) canvas.
- Chữ: `text, font, size, upper, fill, wordFills{chỉ số từ: màu}, outline, shadow, block, plate, align, lineHeight, spacing, curve, sameWidth, maxWidth`. Màu = một màu, hoặc chuyển 2 màu có góc.
- Màu từng từ đi theo từ: sửa chữ thì phần đầu và phần đuôi không đổi giữ màu của mình.
- `sameWidth`: mọi dòng cùng bề rộng với dòng dài nhất. `maxWidth`: khối chữ rộng hơn thì thu cỡ (mẫu C: câu dài chữ nhỏ hơn).

## 4. Mẫu có sẵn
`talk_night_v1` (A), `daily_live_v1` (B), `outdoor_v1` (C), và 3 khung trống. Số đo theo F-066 mục 7. Mẫu A, B có ô "người đã xoá nền": nhận PNG trong suốt; chưa có thì dùng khung hình thường. Áp mẫu giữ chữ và ảnh đang có, 1 bước undo.

## 5. Xuất
PNG do Flutter mã hoá. JPG: bộ mã hoá baseline 4:4:4 viết riêng trong Dart (FFmpeg của app không có encoder JPEG, không thêm gói ngoài), chạy ở isolate khác; vượt giới hạn thì tìm chất lượng cao nhất còn vừa, không dưới 70. Ghi file tạm rồi đổi tên, không bao giờ ghi đè.

## 5a. Tốc độ lấy khung
Laptop tham chiếu Windows, nguồn 1080p60 H.264 dài 36 phút, keyframe cách 4–7 s: khung gốc 1,3–2 s (trước khi engine dùng tới 8 luồng cho khung chính xác: 2–4 s). Mục tiêu ≤ 1 s của F-066 mục 2 chưa đạt với nguồn keyframe thưa; hướng tiếp: bỏ qua khung không tham chiếu khi còn xa đích.

## 6. Chưa làm ở đợt này
Xoá nền người (mục 13, v2), nhận biết mặt (mục 12), nhập/xuất mẫu ra file, chọn nhiều lớp, logo từ hồ sơ creator (F-046), "Làm thumbnail" từ hàng đợi tải (F-062 chưa có).
