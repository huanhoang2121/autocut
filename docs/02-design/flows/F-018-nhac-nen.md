# Luồng: Nhạc nền
Mã liên quan: **F-018** (Must, M2, Ready) · F-058 (Nhạc của tôi, bài bị cấm) · F-014 (âm lượng) · F-021 (fade) · F-055 (nhạc thay thế theo vùng — khác) · F-053/F-036 (bỏ qua clip nhạc khi quét) · F-071 (tự giảm khi có giọng, M3)
Màn hình: `screens/m2-inspector.html` S4, P4, T1 · thư viện: `screens/music.html` A1
Component: `MusicPicker`, `MusicLibraryList` (có sẵn) · `AudioRoleSelect`, `MusicClipGroup` (mới, 8.8)

> Ngày: 2026-12-24 · Người viết: Designer. Theo đặc tả F-018 ngày 2026-12-24. Điểm BA còn chờ chốt: mặc định 100% + tự cắt + tự fade (Q-F018-1).

## 1. Vị trí
| | Máy tính | Điện thoại |
|---|---|---|
| Thêm | Rail trái › **Nhạc** › chọn một hoặc nhiều bài › "Thêm tại playhead" · kéo bài thả vào track âm · `Shift`+`M` mở panel Nhạc, con trỏ ở ô tìm *(đề xuất, DQ-47)* | Thanh công cụ dưới › **Nhạc** › khay chọn bài › "Thêm" |
| Chỉnh | Panel phải › tab **Âm thanh** › nhóm "Nhạc nền" | Khay › tab **Âm thanh** |

Tệp âm thanh kéo thẳng từ kho media của dự án là audio thường (vai trò "Khác"), không tự trim hay fade; đổi vai trò được.

## 2. Vai trò âm thanh
Clip trên track Âm có thẻ vai trò cạnh tiêu đề panel: **♪ Nhạc · ● Giọng · ∿ Khác** (`AudioRoleSelect`). Dòng phụ khi mở: "Quét từ tục và phụ đề tự động bỏ qua clip Nhạc." Ký hiệu cũng nằm trước tên clip trên timeline.

## 3. Điều khiển
| Điều khiển | Giá trị | Mặc định | Hành vi |
|---|---|---|---|
| **Âm lượng** (F-014) | 0–400%, kèm dB | 100% | |
| **Mức nhanh** (4 ô, 2 × 2) | Chỉ có nhạc 100% · Cảnh không lời 70% · Dưới lời nói 20% · Giữ tiếng gốc 15% | — | Đặt âm lượng cho cả clip. Ô khớp với âm lượng hiện tại thì sáng |
| **Fade** | xem luồng F-021 | Vào 0,6 s; ra 3,5 s nếu hết ở cuối video, 1,0 s nếu hết sớm hơn | Tự đặt khi thêm, sửa được |
| **Khớp cuối video** | Nút | — | Đưa cuối bài **cuối cùng** về cuối video + fade ra 3,5 s. Chỉ bật khi lệch > 1 khung |
| **Lặp tới cuối video** (Should) | Bật / tắt | Tắt | Chỗ lặp trộn 100 ms, clip có vạch ↻ |
| **Thay bài…** | Nút | — | Giữ điểm bắt đầu, âm lượng, fade; dài tối đa bằng bài mới, phát từ đầu bài |
| Âm lượng theo cảnh… | Hàng mờ "Sắp có · M3" | — | F-071 |

Nhiều mức trong một bài (trước khi có F-071): cắt clip nhạc bằng `S` rồi đặt mức từng phần. Dòng phụ dưới mức nhanh nêu cách này.

## 4. Sơ đồ
```mermaid
flowchart TD
    A[Mở Nhạc · Shift+M] --> B[Tìm, nghe thử]
    B --> C{Chọn mấy bài?}
    C -->|1| D[Đặt tại playhead, track Âm trống gần nhất]
    C -->|nhiều| E[Xếp nối tiếp theo thứ tự chọn<br/>chỗ nối: ra 1,0 s, vào 0,6 s]
    D --> F{Dài hơn phần video còn lại?}
    E --> F
    F -->|có| F1[Cắt ở cuối video, fade ra 3,5 s<br/>bài bắt đầu sau cuối video: bỏ qua + báo số bài]
    F -->|không| F2[Dừng ở cuối bài, fade ra 1,0 s]
    F1 --> G[Clip được chọn, tab Âm thanh · 1 bước hoàn tác]
    F2 --> G
    G --> H[Chọn mức nhanh]
    H --> I{Sau này video đổi độ dài?}
    I -->|lệch > 1 khung| J[Chip báo lệch trên clip + panel<br/>Khớp cuối video]
```

Thứ tự chọn nhiều bài hiện số ①②③ trong ô chọn; nút đổi thành "Thêm 3 bài nối tiếp".

## 5. Trạng thái
| Tình huống | Hiển thị |
|---|---|
| Thư viện trống | "Chưa có nhạc. Nhập tệp hoặc trích từ một video." + 2 nút |
| Tìm không thấy | "Không có bài nào tên “…”" + "Xoá tìm" |
| Nhạc dài hơn video | Phần dư vẽ sọc mờ; chip `warning` "↦ dài hơn 15,0 s"; panel: "Nhạc dài hơn video 15,0 giây" + **Khớp cuối video** |
| Nhạc hụt | Panel: "Nhạc hết trước video 12,0 giây" + **Khớp cuối video**; bài không đủ thì kéo hết bài và báo "Đã kéo hết bài, còn thiếu 4,0 giây" |
| Thêm nhiều, có bài thừa | "Đã thêm 1 bài, bỏ qua 2 bài vì đã hết video · Hoàn tác" |
| Bài bị cấm | Không có trong danh sách. Chọn tệp trùng: "“Tên bài” đang bị cấm dùng. Chưa thêm vào dự án." + "Xem nhật ký" |
| Dự án đang dùng bài vừa bị cấm | Clip viền `danger` nét đứt + chip "⊘ Bị cấm"; panel có "Thay bài…"; cảnh báo khi xuất |
| Tệp lỗi | Câu lỗi F-002, không tạo clip; bài khác vẫn thêm. Nhạc hệ thống trên iPhone: "Tệp được bảo vệ, không dùng được" |
| Tệp còn trên iCloud | Hàng có tiến độ tải + Huỷ |
| Đủ 10 track âm | "Đã đủ 10 track âm thanh tại vị trí này." |
| Lần đầu | Lưu ý bản quyền nguyên văn F-058 mục 5 |
| **Nhiều clip** | Âm lượng, mức nhanh, fade, vai trò áp cho tất cả ("—" khi khác nhau); Khớp, Lặp, Thay bài ẩn |

## 6. Phím
`Shift`+`M` *(đề xuất)*. Trong danh sách bài: `↑`/`↓` di chuyển, `Space` nghe thử/dừng, `X` đánh dấu nhiều bài (cùng nghĩa với panel Duyệt), `Enter` thêm tại playhead, `Esc` về timeline.

## 7. Điện thoại
Khay "Nhạc" cao 60% (preview vẫn thấy): ô tìm, chip Gần đây · Yêu thích · Tất cả, hàng 52 pt (nút nghe và ô chọn 44 pt), nút đáy **Thêm tại playhead** 48 pt. Thêm xong khay đổi sang tab Âm thanh, thấy ngay: âm lượng, 4 mức nhanh, fade. Cuộn: Khớp cuối video, Lặp, Thay bài.

## 8. Ghi chú thiết kế
Mặc định 100% có thể đè giọng cho tới khi chọn mức. Vì vậy ngay sau khi thêm, panel cuộn sẵn tới Mức nhanh và có dòng "Đoạn có lời nói? Chọn Dưới lời nói 20%."
