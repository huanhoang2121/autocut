# Luồng: Tắt tiếng từ tục (thủ công + tự động + tự học + phụ đề "piu")
Mã liên quan: **F-051** (vùng), **F-054** (thủ công bằng click), **F-052** (danh sách từ cấm), **F-053** (quét tự động), **F-065** (tự học), **F-036 mục 7** (che chữ phụ đề "piu"), F-056 (tách giọng cho phạm vi Chỉ giọng)
Màn hình: `screens/editor.html` (timeline, panel thuộc tính vùng), `screens/mute-review.html` (duyệt kết quả quét, gợi ý học, danh sách từ cấm)

## 1. Bức tranh chung
```mermaid
flowchart LR
    subgraph Nguồn tạo vùng
      M[Thủ công F-054<br/>click / M tại playhead]
      Q[Quét tự động F-053]
    end
    D[(Danh sách từ cấm F-052<br/>mặc định · người dùng · học được)]
    L[(Gợi ý học F-065)]
    R[Vùng tắt tiếng F-051<br/>âm thay thế piu · chỉ giọng]
    S[Phụ đề F-036<br/>chữ thay bằng piu]
    D --> Q
    Q -->|duyệt + áp dụng| R
    M --> R
    M -->|chỗ chưa khớp từ cấm| L
    L -->|người dùng duyệt| D
    R -->|từ nằm ≥ 50% trong vùng| S
    R --> X[Preview / Export]
```

## 2. Luồng A — Tắt tiếng thủ công (F-054)
```mermaid
flowchart TD
    A0[Đang nghe, phát hiện từ tục] --> A1{Cách vào}
    A1 -->|Desktop: phím B hoặc nút<br/>Tắt tiếng từ| A2[Công cụ Tắt tiếng bật<br/>con trỏ hình chữ thập + gợi ý]
    A1 -->|Phím M / nút lớn mobile<br/>Tắt tiếng tại playhead| A4
    A2 -->|click lên sóng âm| A3{Click trúng vùng có sẵn?}
    A3 -->|có| A3a[Chọn vùng đó, không tạo mới]
    A3 -->|không| A4[Phân tích quanh điểm click ≤ 300 ms]
    A4 -->|khoảng lặng| A5[Snackbar: Không có âm tại vị trí này<br/>gợi ý click phần sóng cao hơn]
    A4 -->|tìm được biên| A6[Vùng mới, đang chọn<br/>âm thay thế piu x1 · chỉ giọng]
    A4 -->|không thấy biên| A7[Vùng ước lượng 400 ms<br/>gạch chéo + ≈]
    A6 --> A8[Tự nghe thử ±1 s<br/>tắt được trong cài đặt]
    A7 --> A8
    A8 --> A9{Ổn chưa?}
    A9 -->|thiếu âm tiết| A10["[ / ] mở rộng trái/phải · N+1"]
    A10 --> A8
    A9 -->|lệch mép| A11[Kéo mép / Alt+mũi tên ±10 ms]
    A11 --> A8
    A9 -->|sai| A12[Delete / Ctrl+Z]
    A9 -->|ổn| A13[Tiếp tục nghe / click chỗ khác]
    A6 -.->|nền, không hỏi| T[Tách giọng vùng ± 2 s<br/>sọc chạy trên vùng]
    T -.->|thất bại| T2[Dự phòng: toàn bộ âm clip<br/>huy hiệu ! + Thử tách lại]
    A6 -.->|chỗ chưa khớp từ cấm| LRN[Ghi nhận ứng viên học F-065<br/>huỷ nếu xoá/undo trong 10 s]
```

Chi tiết:
1. **Vào công cụ**: phím `B`, nút "Tắt tiếng từ" trên thanh công cụ timeline (desktop), nút "Tắt tiếng" ở thanh công cụ đáy (mobile). Khi bật: thanh công cụ hiện trạng thái chọn, dòng gợi ý dưới thước "Click lên sóng âm tại từ cần tắt · M: tắt tại playhead · Esc: thoát". Click ngoài sóng âm vẫn di chuyển playhead (không tạo vùng nhầm).
2. **Desktop không cần đổi công cụ**: `M` tạo vùng tại playhead theo quy tắc chọn clip F-054 mục 1; chuột phải sóng âm → "Tắt tiếng tại đây".
3. **Mobile**: cách chính xác nhất là kéo timeline để đặt từ dưới playhead cố định rồi bấm nút lớn **"Tắt tiếng tại playhead"** (48 pt, nằm ngay trên thanh công cụ khi công cụ bật). Chạm trực tiếp lên sóng âm vẫn được. Nếu 1 điểm chạm > 100 ms âm thanh: tạo vùng bình thường + snackbar "Phóng to để chính xác hơn · Phóng to" (nút phóng to tới mức 1 điểm ≈ 20 ms quanh vùng vừa tạo).
4. **Đang phát mà click**: dừng phát, tạo vùng, tự nghe thử (đề xuất, chờ Q-F054-2).
5. **Sau khi tạo**: vùng ở trạng thái chọn, panel thuộc tính (desktop) / bottom sheet thu gọn (mobile) hiện: kiểu xử lý, âm thay thế, N, phạm vi + trạng thái tách giọng, mở rộng trái/phải, nghe thử, giữ Q nghe gốc, xoá.
6. **Tự học**: không có hộp thoại. Chỉ báo duy nhất là huy hiệu số trên mục "Từ cấm" ở rail trái và dòng nhỏ trong panel thuộc tính vùng: "Sẽ gợi ý thêm vào danh sách từ cấm" (tắt được ở cài đặt).

## 3. Luồng B — Quét tự động, duyệt, áp dụng (F-053, F-052)
```mermaid
flowchart TD
    B0[Nút Quét từ tục<br/>Ctrl+Shift+B / menu clip] --> B1{Danh sách từ cấm<br/>có mục bật?}
    B1 -->|không| B1e[Báo Danh sách từ cấm đang trống<br/>→ Mở danh sách]
    B1 -->|có| B2{Mô hình nhận dạng<br/>đã có?}
    B2 -->|chưa| B2a[Hỏi tải mô hình, hiện dung lượng<br/>lần duy nhất cần mạng]
    B2a --> B3
    B2 -->|có| B3[ScanSetupDialog<br/>phạm vi: clip đang chọn / toàn dự án<br/>danh sách clip, bỏ nhạc nền mặc định]
    B3 --> B4{Đã nhận dạng trước?<br/>F-036 hoặc lần quét cũ}
    B4 -->|có| B5[Chỉ so khớp lại ≤ 3 s]
    B4 -->|chưa / một phần| B6[Nhận dạng nền: %, còn lại, Huỷ<br/>vẫn dựng được]
    B6 -->|Huỷ| B6x[Không tạo đề xuất, dự án không đổi]
    B6 --> B7
    B5 --> B7[Panel Duyệt từ tục mở<br/>đề xuất hiện trên sóng âm]
    B7 -->|không có chỗ nào| B7e[Không tìm thấy từ tục<br/>gợi ý F-054]
    B7 --> B8[Duyệt: ↑↓ đi mục, Enter nghe gốc,<br/>Shift+Enter nghe đã xử lý, X chọn/bỏ]
    B8 -->|chỉnh mép đề xuất| B8a[Kéo mép trên timeline]
    B8 -->|đổi thiết lập đợt này| B8b[Kiểu · âm · phạm vi]
    B8 --> B9[Áp dụng N chỗ · Ctrl+Enter<br/>1 bước undo]
    B9 --> B10[Vùng nét liền thay đề xuất nét đứt<br/>tách giọng chạy nền]
    B9 --> B11[Phụ đề cập nhật piu ≤ 1 s]
    B9 --> B12[Chỗ không chọn = đã bỏ qua<br/>lần sau không tự chọn]
```

Chi tiết duyệt (xem `mute-review.html`):
- Thứ tự: theo thời gian. Bộ lọc chip: **Tất cả · Đã chọn · Cần xem · Đã áp dụng · Bỏ qua**, phụ: **Khớp chữ · Khớp phát âm**.
- "Cần xem" luôn có lý do bằng lời: "Từ dễ bắt nhầm", "Nghe chưa chắc chắn", "Khớp theo phát âm (học được)". Không hiển thị con số độ tin cậy.
- Chọn hàng → playhead nhảy, timeline cuộn để mục nằm giữa, tự phát bản gốc ±1 s (tắt được bằng nút loa trên đầu panel cho người muốn duyệt im lặng).
- Đồng bộ hai chiều: click đề xuất trên timeline → hàng tương ứng được focus và cuộn tới.
- Chân panel luôn hiện: tổng chỗ đã chọn, thiết lập áp dụng (Âm thay thế "Piu" · Chỉ giọng · Đổi), nút **Áp dụng 19 chỗ**.
- *(Đợt 3 — F-051 mục 4c)* Thiết lập áp dụng lấy theo thứ tự **đổi cho đợt này → preset creator của dự án → mặc định chung**; dòng nhỏ dưới thiết lập ghi nguồn ("Theo preset creator Kênh Talkshow B"…). Popover "Đổi cho đợt này" có "Về như đề xuất". Cùng dòng nguồn ở RegionInspector khi vừa tạo vùng bằng click (bước 5 luồng A). Xem `F-051-creator-va-preset-tu-tuc.md`.
- Sau khi áp dụng, panel vẫn mở được từ mục "Kiểm duyệt" trên rail trái tới khi quét lại hoặc "Xoá kết quả quét".
- Đổi danh sách từ cấm khi panel đang mở: banner "Danh sách từ cấm đã thay đổi · So khớp lại".

## 4. Luồng C — Tự học từ nhạy cảm (F-065)
```mermaid
flowchart TD
    C0[Ứng viên được ghi nhận từ vùng thủ công] --> C1[Gom theo chữ, đếm số lần gặp]
    C1 --> C2[Chỉ báo không chặn:<br/>huy hiệu trên rail Từ cấm +<br/>banner trong panel Duyệt]
    C2 --> C3[Danh sách gợi ý học]
    C3 -->|Thêm thành mục mới| C4[Sửa chữ, tick dễ bắt nhầm /<br/>khớp không dấu, giữ mẫu âm?]
    C3 -->|Thêm làm biến thể| C5[Chọn mục có sẵn]
    C3 -->|Bỏ qua| C6[Xoá gợi ý + mẫu âm<br/>ghi vào danh sách bỏ qua]
    C3 -->|Để sau| C3
    C4 --> C7[Mục nguồn Học được<br/>dùng ngay ở lần quét / so khớp lại]
    C5 --> C7
    C3 -->|gợi ý chưa nhận ra chữ| C8[Bắt buộc nhập chữ trước khi thêm]
```
- Gợi ý xuất hiện ở 2 nơi: (1) tab **Gợi ý học** trong màn hình Từ cấm, (2) banner đầu panel Duyệt từ tục ("3 từ mới học từ thao tác tắt tay · Xem").
- Duyệt hàng loạt: checkbox từng hàng → "Thêm 3 mục" / "Bỏ qua 3".
- "Dữ liệu đã học" (xem, nghe, xoá từng mẫu / xoá toàn bộ) nằm trong Cài đặt → Từ cấm & dữ liệu học; **đợt 1 chỉ phác trong `mute-review.html`**, màn hình đầy đủ ở đợt 2.

## 5. Luồng D — Phụ đề "piu" (F-036 mục 7)
1. Khi có vùng từ cấm đã áp dụng, mọi từ phụ đề nằm ≥ 50% trong vùng tự đổi thành "piu" (mỗi âm tiết một "piu"), cập nhật ≤ 1 s.
2. Từ khớp danh sách nhưng chưa có vùng → gạch chấm cam trong trình sửa phụ đề + nút "Che + tắt tiếng" (tạo vùng F-051 + che, 1 bước undo).
3. Bỏ che / che thủ công từng từ: Ctrl/⌘+M tại con trỏ hoặc menu chuột phải lên từ.
Xem thêm `flows/F-036-phu-de-tu-dong.md`.

## 6. Trạng thái rỗng / đang tải / lỗi
| Chỗ | Rỗng | Đang tải / xử lý | Lỗi |
|---|---|---|---|
| Công cụ tắt tiếng trên clip không có âm | — | — | Con trỏ "cấm", tooltip "Clip này không có âm thanh" |
| Click vào khoảng lặng | — | — | Snackbar "Không có âm tại vị trí này. Hãy click vào phần sóng âm cao hơn." + rung (mobile) |
| Clip đang tắt tiếng cả clip (F-014) | — | — | Vẫn tạo vùng + snackbar "Clip đang tắt tiếng; vùng có tác dụng khi bật lại" |
| Tách giọng cho vùng | — | Sọc chạy trên vùng + vòng quay; preview dùng tạm Toàn bộ âm clip; TaskCenter "Tách giọng 3 vùng" | Huy hiệu `!`, tooltip lý do (thiết bị không hỗ trợ / thiếu bộ nhớ / tính năng chưa có) + "Thử tách lại"; panel ghi "Phạm vi thực tế: toàn bộ âm (không tách được giọng)" |
| Quét | Danh sách từ cấm trống → dẫn tới danh sách | Panel Duyệt hiện thanh tiến độ %, còn lại, Huỷ; các đề xuất xuất hiện dần theo clip đã xong | Thiếu bộ nhớ: "Thiết bị không đủ bộ nhớ để quét toàn dự án. Thử quét từng clip." · Clip bị sửa khi đang quét: banner "Clip 'VOD 03-12' đã thay đổi — kết quả của clip này bị loại · Quét lại clip" · Mobile chạy nền: "Đã tạm dừng · Tiếp tục" |
| Kết quả quét | "Không tìm thấy từ tục trong phạm vi đã quét. Từ bị sót? Dùng Tắt tiếng từ (B)." | — | — |
| Gợi ý học | "Chưa có gợi ý. App sẽ gợi ý khi bạn tắt tay một từ chưa có trong danh sách." | Gợi ý "Đang nhận dạng chữ…" (≤ 5 s desktop) | Không nhận ra chữ: "Chưa nhận ra chữ — hãy nhập" |
| Danh sách vùng | "Chưa có vùng tắt tiếng. Quét từ tục hoặc dùng Tắt tiếng từ (B)." | — | Âm thay thế tự thêm đã bị xoá: banner "4 vùng chuyển sang âm Piu mặc định" |
