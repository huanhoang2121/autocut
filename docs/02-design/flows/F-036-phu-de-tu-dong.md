# Luồng: Phụ đề tự động tiếng Việt
Mã liên quan: **F-036** (kèm F-015 style chữ, F-051/F-052/F-053 che "piu", F-023 in phụ đề / xuất SRT, F-062 phụ đề tải kèm)
Màn hình: `screens/subtitles.html`

## 1. Sơ đồ
```mermaid
flowchart TD
    S0{Điểm vào} -->|Nút Phụ đề tự động<br/>Ctrl+Shift+T| S1
    S0 -->|Rail trái: Phụ đề → Tạo tự động| S1
    S0 -->|Menu clip: Phụ đề tự động clip này| S1
    S0 -->|Nhập SRT| N1[Chọn tệp SRT UTF-8]
    S1{Mô hình nhận dạng có sẵn?} -->|chưa| S1a[Hỏi tải mô hình + dung lượng]
    S1a --> S2
    S1 -->|có| S2[Hộp thoại tạo phụ đề<br/>phạm vi, clip, số ký tự/dòng, số dòng]
    S2 --> S3{Đã có phụ đề trong phạm vi?}
    S3 -->|có| S3a[Hỏi: Thay thế phụ đề trong phạm vi / Huỷ]
    S3a -->|Thay thế| S4
    S3 -->|không| S4{Đã có kết quả nhận dạng?<br/>từ F-053}
    S4 -->|có| S5[Tạo phụ đề ≤ 3 s]
    S4 -->|chưa| S6[Nhận dạng nền<br/>%, còn lại, Huỷ, vẫn dựng được]
    S6 --> S5
    S5 --> S7[Track Phụ đề trên cùng timeline +<br/>panel Phụ đề mở danh sách đoạn]
    S5 -->|có vùng từ cấm| S7p[Từ trong vùng hiện piu]
    S7 --> S8[Sửa: chữ, tách Ctrl+K, gộp Ctrl+J,<br/>kéo mép trên timeline, thêm/xoá đoạn]
    S7 --> S9[Style: font, cỡ, màu, viền, bóng,<br/>nền, vị trí - áp mọi đoạn]
    S7 --> S10[Tìm & thay thế]
    S7 --> S11[Từ cần xem: Che + tắt tiếng]
    S8 --> S12[Xuất SRT / Export video in phụ đề]
    N1 -->|lỗi dòng| N2[Bỏ qua dòng lỗi, báo số dòng]
    N1 --> S7
```

## 2. Các bước
1. **Hộp thoại tạo**: phạm vi Clip đang chọn / Toàn bộ dự án; danh sách clip có âm (bỏ sẵn nhạc nền, nhạc thay thế, clip tắt tiếng; tick để thêm); "Ký tự tối đa mỗi dòng" (mặc định 20 với 9:16, 42 với tỉ lệ khác — Q-F036-1), "Số dòng" 1/2 (9:16 mặc định 1); dòng thông tin "Các đoạn đã nhận dạng khi quét từ tục sẽ được dùng lại" nếu có; ước tính thời gian. Nút **Tạo phụ đề**.
2. **Tiến độ**: không chặn. Panel Phụ đề hiện thanh tiến độ + Huỷ; các đoạn xuất hiện dần theo clip. TaskCenter có mục tương ứng.
3. **Panel Phụ đề** (desktop: thay panel trái, rộng 420 khi mở — kéo được; mobile: trang toàn màn hình có preview thu nhỏ ở trên):
   - Mỗi hàng: số, đầu → cuối (`mm:ss.mmm`, click để chỉnh), ô chữ, bộ đếm `18/20` (đỏ khi vượt, không chặn), các từ đã che hiển thị "piu" gạch chân hồng, từ cần xem gạch chấm cam.
   - Hàng đang phát tô `accentSoft`; Enter lưu và sang hàng sau, tự phát hàng sau từ đầu — editor gõ liên tục không rời bàn phím.
   - Thanh trên panel: Tạo tự động · Nhập SRT · Xuất SRT · Tìm & thay · ⋯ (Xoá toàn bộ phụ đề, Cài đặt che chữ).
4. **Style**: panel phải (desktop) / tab "Kiểu" (mobile). Preset lưu dùng lại (Should). Kéo phụ đề trên preview để đổi vị trí; vạch dẫn hút vào giữa ngang và vị trí mặc định (15% đáy với 9:16).
5. **Trên timeline**: track "Phụ đề" (màu `trackSubtitle`) luôn trên cùng; đoạn hiện chữ rút gọn; kéo mép đoạn (hút theo khung, không chồng sang đoạn bên); chọn đoạn ↔ hàng trong panel đồng bộ.
6. **Xuất SRT**: hộp thoại nhỏ: tên tệp (= tên dự án), tuỳ chọn "Xuất bản chưa che" (mặc định tắt, có cảnh báo).

## 3. Trạng thái rỗng / đang tải / lỗi
| Chỗ | Rỗng | Đang tải | Lỗi |
|---|---|---|---|
| Panel Phụ đề | "Chưa có phụ đề" + **Tạo phụ đề tự động** (Ctrl+Shift+T) + Nhập SRT + "Thêm đoạn tại playhead" | Thanh tiến độ, hàng skeleton | Thiếu bộ nhớ cho mô hình: "Không đủ bộ nhớ. Thử tạo cho từng clip." · Mobile chạy nền: "Đã tạm dừng · Tiếp tục" |
| Kết quả | "Không tìm thấy lời nói trong phạm vi đã chọn." | — | Clip bị sửa khi đang chạy: "Clip đã thay đổi — kết quả của clip này bị loại · Chạy lại" |
| Nhập SRT | — | — | "Tệp không phải UTF-8 hoặc không đọc được. Phụ đề không thay đổi." · "Đã nhập 412 đoạn, bỏ qua 3 dòng lỗi (dòng 18, 77, 203)" |
| Font tự nhập thiếu glyph | — | — | Cảnh báo trong panel Kiểu: "Font này thiếu một số chữ tiếng Việt (ặ, ỹ…)" |
| Hàng vượt giới hạn ký tự | — | — | Bộ đếm `danger`, gợi ý "Tách đoạn (Ctrl+K)" |
