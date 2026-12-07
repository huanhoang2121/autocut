# Luồng: Bố cục nhiều vùng từ một clip gốc
Mã liên quan: **F-064** (Q-19 đã trả lời: diễn giải đúng, tối đa **5 vùng**/clip, facecam tròn và bố cục thay đổi theo thời gian → v2). Liên quan F-013, F-003, F-004, F-006, F-008.
Màn hình: `screens/layout.html`

## 1. Sơ đồ
```mermaid
flowchart TD
    L0{Điểm vào} -->|Chọn clip → nút Bố cục / Ctrl+B| L1
    L0 -->|Chuột phải clip → Bố cục…| L1
    L0 -->|Mobile: chọn clip → thanh đáy Bố cục| L1
    L1{Clip có crop F-013?} -->|có| L1a[Hỏi: crop sẽ được thay bằng bố cục vùng<br/>vùng đầu = vùng crop cũ]
    L1a --> L2
    L1 -->|không| L2[Chế độ Bố cục<br/>trái: khung nguồn đầy đủ · phải: canvas dự án]
    L2 --> L3{Bắt đầu từ}
    L3 -->|Preset của creator| P1[Áp preset → vùng + lớp có sẵn]
    L3 -->|Mẫu bố cục| T1[Chọn mẫu Trên–dưới 1:1 / 1:2 / PiP góc / Toàn khung]
    L3 -->|Tự vẽ| D1[Phím R / nút Vẽ vùng → kéo trên khung nguồn]
    T1 --> T2[Gán vùng vào ô: kéo vùng từ danh sách thả vào ô<br/>mặc định theo thứ tự vùng]
    D1 --> D2[Đặt tên: Facecam, Game, Chat…<br/>màu nhận diện tự gán]
    D2 --> D3[Kéo vùng từ danh sách / khung nguồn thả vào canvas<br/>tạo lớp tại chỗ thả]
    T2 --> E1
    D3 --> E1[Chỉnh lớp: vị trí, scale 10–500%, bo góc, viền,<br/>thứ tự, ẩn, lật ngang]
    P1 --> E1
    E1 -->|quá 5 vùng| X1[Nút Vẽ vùng vô hiệu: Tối đa 5 vùng mỗi clip]
    E1 --> S1{Lưu preset?}
    S1 -->|có| S2[Tên + creator → Lưu preset]
    S1 -->|không| F1[Xong Enter]
    S2 --> F1
    F1 --> M1{Áp cho clip khác?}
    M1 -->|Có| M2[Chọn clip đích: đang chọn / mọi clip video<br/>báo số clip bị bỏ qua · 1 bước undo]
    M1 -->|Không| END[Về màn hình dựng]
    M2 --> END
```

## 2. Bố cục làm việc
- **Desktop (≥ 1024)**: hai khung **cạnh nhau** — trái "Khung nguồn" (tỉ lệ nguồn, ví dụ 16:9, phủ tối ngoài vùng), phải "Canvas 9:16" (kết quả). Panel trái: Mẫu bố cục + Preset. Panel phải: danh sách vùng + thuộc tính lớp đang chọn. Timeline vẫn hiện (thu gọn 160 px) để tua tìm khung hình có facecam rõ — mọi lớp luôn hiện cùng khung nguồn.
- **Mobile (< 600)**: một khung tại một thời điểm, chuyển bằng segmented **Nguồn | Canvas** trên đầu; danh sách vùng là dải chip ngang (chạm để chọn, nhấn giữ rồi kéo lên canvas — khi kéo, khung tự chuyển sang Canvas sau 400 ms giữ ở mép trên). Mẫu/preset nằm trong bottom sheet "Mẫu & preset".
- **Vừa (600–1023)**: hai khung xếp trên–dưới nếu cao hơn rộng, cạnh nhau nếu ngang.

## 3. Kích thước ô của mẫu (Designer chốt, canvas 1080 × 1920)
| Mẫu | Ô A | Ô B | Ghi chú |
|---|---|---|---|
| Trên–dưới 1:1 | x 0, y 0, 1080 × 960 | x 0, y 960, 1080 × 960 | Không khe; bo góc 0 |
| Trên–dưới 1:2 | x 0, y 0, 1080 × 640 | x 0, y 640, 1080 × 1280 | Facecam trên |
| PiP góc | rộng 35% = 378 × 378 (1:1, đổi theo vùng), x 40, y 40 (góc trên-trái; đổi góc bằng 4 nút) | Toàn khung 1080 × 1920 (lấp đầy) | Ô A bo góc mặc định 24 px, viền 4 px trắng |
| Toàn khung | 1080 × 1920 lấp đầy | — | |
| 16:9 – PiP góc | 35% rộng = 672 × 378, x 40, y 40 | 1920 × 1080 | |
| 16:9 – Toàn khung | 1920 × 1080 | — | |
Vùng khác tỉ lệ ô: mặc định **lấp đầy ô**; nút ô "Vừa ô" / "Khoá vùng theo ô".

## 4. Trạng thái rỗng / đang tải / lỗi
| Chỗ | Rỗng | Đang tải | Lỗi / giới hạn |
|---|---|---|---|
| Danh sách vùng | "Chưa có vùng. Kéo trên khung nguồn để khoanh (R), hoặc chọn mẫu/preset." | — | Đủ 5 vùng: nút Vẽ vô hiệu + tooltip |
| Canvas | Hiện clip theo fit/fill F-003 + gợi ý "Thả vùng vào đây" khi đang kéo | Khung chưa giải mã: skeleton | Lớp ra ngoài khung: viền cam nét đứt phần ngoài |
| Preset | "Chưa có preset cho creator này. Lưu bố cục hiện tại thành preset." | — | Tên trùng trong creator; nguồn khác tỉ lệ: "Bố cục có thể lệch"; preset khác tỉ lệ dự án: hỏi đổi tỉ lệ / áp tương đối; nhập tệp có preset > 5 vùng: từ chối preset đó |
| Áp nhiều clip | — | (≤ 2 s cho 100 clip, không cần tiến độ) | "Đã áp cho 8 clip · bỏ qua 2 clip không phải video/ảnh · Hoàn tác" |
| Vùng quá nhỏ | — | — | Dừng ở 5% khung nguồn, nhãn kích thước chuyển cam |
