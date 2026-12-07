# Luồng: Âm lượng nhạc nền theo cảnh (ducking dưới lời nói, keyframe sửa được)
Mã liên quan: **F-071** (Should, MVP M3 — chốt Q-30 ngày 2026-12-05) · F-036 (nhận dạng lời nói để tìm cảnh nói) · F-014 (âm lượng clip) · F-018 (track nhạc nền) · F-051 4c / F-063 (bảng mức theo creator) · F-070, F-072, F-030 (v2 — chưa có)
Màn hình: `screens/music.html` phần E (E1, EM1, EC1–EC3) · `screens/settings.html` C3 (bảng mức mặc định chung), C4/B4 (bảng theo creator)

> Ngày: 2026-12-05 · Người viết: Designer

## 1. Quyết định thiết kế
| # | Nội dung | Quyết định |
|---|---|---|
| 1 | Lối vào | Chọn clip trên track nhạc nền → chuột phải / tab Âm thanh của ClipInspector / thanh công cụ đáy mobile ("Âm lượng" › "Theo cảnh") → panel phải (mobile: sheet) chuyển sang chế độ **Âm lượng theo cảnh**. Không thêm phím tắt. |
| 2 | Hiển thị loại cảnh | **Dải Cảnh** cao 28 phía trên track chính (chỉ hiện khi chế độ này mở hoặc khi đang chọn clip nhạc đã áp). Nhãn chữ "Nói · 0,2" + vạch màu trên + tam giác ◤ khi đặt tay. |
| 3 | Đặt tay loại cảnh (cách duy nhất có Teaser/Phim ở M3) | Ô "Cảnh ở playhead" trong panel — đổi = đặt tay cho đoạn cảnh chứa playhead; có "Về tự nhận". Nhấp đoạn trên dải Cảnh = chọn đoạn. |
| 4 | Kết quả | Đường keyframe trên clip nhạc (điểm kéo được); mỗi lần áp/áp lại = 1 bước hoàn tác. Điểm sửa tay có viền khác (vòng rỗng) để "Áp lại" biết hỏi giữ/ghi đè. |
| 5 | Bảng mức | Chỉ xem trong panel, ghi nguồn (bảng creator → mặc định chung) + "Sửa ›" tới đúng nơi. Sửa ở Cài đặt › Nhạc (chung) hoặc Hồ sơ creator ("Tuỳ chỉnh…"). |

## 2. Sơ đồ
```mermaid
flowchart TD
    A[Chọn clip nhạc nền] --> B[Âm lượng theo cảnh…]
    B --> C{Đã có nhận dạng lời nói<br/>cho các clip track chính?}
    C -->|chưa| C1[Giải thích + Áp mức theo cảnh<br/>nhận dạng chạy nền, Huỷ được]
    C -->|có| D
    C1 --> D[Tự nhận cảnh: lời nói → Dưới lời nói<br/>tốc độ > 1,5x → Timelapse · còn lại → B-roll<br/>lời nói < 1 s cách nhau < 2 s → gộp]
    D --> E[Tạo keyframe theo bảng mức<br/>giảm 1,0 s trước cảnh nói · tăng 1,0 s sau điểm cắt<br/>mở đầu 0 → mức trong 0,6 s · 1 bước undo]
    E --> F[Chỉnh: kéo điểm · Alt+nhấp thêm điểm · Del xoá<br/>đặt tay loại cảnh]
    F -->|mức dưới lời nói < 0,1| W[Cảnh báo, không chặn]
    F -->|timeline đổi| R[Banner: Cảnh đã thay đổi · Áp lại]
    R --> R1{Có điểm sửa tay?}
    R1 -->|có| R2[Giữ điểm sửa tay / Ghi đè tất cả / Huỷ]
    R1 -->|không| E
    R2 --> E
```

## 3. Trạng thái
| Chỗ | Rỗng | Đang tải | Lỗi / biên |
|---|---|---|---|
| Panel | Chưa áp: mô tả + nút "Áp mức theo cảnh" | "Đang tìm đoạn nói… 40%" + Huỷ; vẫn dựng được | Không nhận ra lời nói ở clip có tiếng (gió): gợi ý "Đặt cảnh tay"; thiếu mô hình nhận dạng: như F-036 |
| Dải Cảnh | Không có clip trên track chính: ẩn | Đoạn đang nhận dạng: sọc chạy (giảm chuyển động → nhãn tĩnh) | — |
| Đường keyframe | Clip chưa áp: không vẽ | — | Mức < 0,1 (dưới lời nói): điểm viền cam + cảnh báo |

## 4. Responsive
Máy tính: panel phải 320 + dải Cảnh trên timeline. Vừa: panel đẩy 320 như ClipInspector. Điện thoại: sheet đỉnh 504 pt (không che track nhạc), điểm keyframe 8 pt với vùng chạm 44 pt + kính lúp; nút −/＋ chỉnh 0,05 mỗi bước.
