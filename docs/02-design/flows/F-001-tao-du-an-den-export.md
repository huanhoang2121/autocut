# Luồng: Tạo dự án → nhập nguồn (tệp / link) → dựng → export
Mã liên quan: **F-001**, **F-002**, **F-003**, **F-062**, **F-023** (kèm F-005, F-007, F-008 ở bước dựng)
Màn hình: `screens/home.html`, `screens/editor.html`, `screens/export.html`

## 1. Sơ đồ tổng
```mermaid
flowchart TD
    A[Màn hình Dự án<br/>home] -->|Dự án mới<br/>Ctrl+N| B{Chọn tỉ lệ<br/>9:16 mặc định}
    A -->|Dán link<br/>Ctrl+L| L1[Phân tích link F-062]
    A -->|Mở dự án| E
    A -->|Kéo thả tệp vào cửa sổ| B
    B --> E0[Màn hình dựng<br/>trạng thái rỗng]
    E0 -->|Nhập tệp Ctrl+I / kéo thả| I1[Import F-002<br/>tiến độ x/N]
    E0 -->|Dán link| L1
    I1 -->|có tệp lỗi| I2[Danh sách tệp lỗi + lý do<br/>tệp hợp lệ vẫn vào]
    I1 --> E[Màn hình dựng<br/>clip trên track chính]
    I2 --> E
    L1 -->|lỗi từng link| L0[Mục lỗi, lý do cụ thể]
    L1 --> L2[Hộp thoại: chất lượng,<br/>xác nhận quyền sử dụng]
    L2 -->|Tải| L3[Hàng đợi tải<br/>chạy nền]
    L3 -->|mất mạng| L4[Chờ mạng<br/>tự thử lại 5s/15s/45s]
    L4 --> L3
    L3 -->|nguồn đã thay đổi| L5[Cập nhật thành phần tải<br/>≤ 2 thao tác]
    L5 --> L3
    L3 -->|xong| L6{Sau khi tải}
    L6 -->|Tạo dự án mới| B
    L6 -->|Thêm vào dự án đang mở| E
    L6 -->|Chỉ lưu| A
    L6 -.->|Tự dựng talkshow F-063<br/>chỉ máy tính · màn hình đợt sau| A
    A -->|Nhập gói… / thả tệp gói| P1[Nhập gói dự án F-073<br/>xem flows/F-073-goi-du-an.md]
    P1 --> E
    A -->|⋯ Xuất gói dự án| P2[Xuất gói F-073]
    E -->|dựng: cắt S, kéo thả, zoom...| E
    E -->|Export Ctrl+E| X1[Hộp thoại Export<br/>+ kiểm tra trước khi xuất]
    X1 -->|có cảnh báo| X2[Xử lý: mở duyệt / chờ tách /<br/>xuất tiếp]
    X2 --> X1
    X1 -->|Xuất| X3[Đang xuất %, còn lại, Huỷ]
    X3 -->|xong| X4[Thành công: mở tệp,<br/>mở thư mục, chia sẻ, quay lại]
    X3 -->|lỗi| X5[Lỗi dễ hiểu + Thử lại]
    X3 -->|Huỷ + xác nhận| E
```

## 2. Các bước chi tiết

### 2.1 Tạo dự án (F-001, F-003)
1. Ở `home`, bấm **Dự án mới** (desktop: thẻ đầu lưới; mobile: nút nổi "＋" lớn). Thẻ hiện 4 nút tỉ lệ, **9:16 được chọn sẵn** (Q-F003-1 còn mở: có nhớ lần trước không — xem `open-questions.md`).
2. Chọn tỉ lệ → dự án tạo với tên `Dự án dd-MM-yyyy HH:mm`, mở thẳng màn hình dựng (≤ 1 s). Tên sửa được ngay trên thanh tiêu đề (click tên / F2).
3. Desktop: kéo thả tệp vào cửa sổ `home` = tạo dự án 9:16 + import luôn các tệp. Thả **tệp gói dự án** = nhập gói (F-073).
4. *(Đợt 3 — F-051 mục 4c)* **Creator**: ô "Creator" dưới 4 nút tỉ lệ (mobile: hàng trong sheet Dự án mới), mặc định "Không gắn", nhớ lần trước; mọi cách tạo dự án (tỉ lệ, Ctrl+N, thả tệp, từ link) dùng giá trị đang hiện. Đổi sau ở Thông tin dự án. Chi tiết: `F-051-creator-va-preset-tu-tuc.md`.

### 2.2 Nhập tệp (F-002)
1. Màn hình dựng rỗng hiện **vùng thả lớn** giữa timeline: "Kéo tệp vào đây hoặc **Nhập tệp** (Ctrl+I) · **Dán link** (Ctrl+L)". Mobile: hai nút lớn "Thư viện ảnh" và "Tệp" + "Dán link".
2. Chọn tối đa 200 tệp. Thứ tự chọn = thứ tự trên track chính.
3. Tiến độ trong `TaskCenter` + dải mỏng trên panel Media: "Đang nhập 12/50 · Huỷ". Clip xuất hiện dần, ảnh thu nhỏ/sóng âm tải dần (skeleton + "Đang tạo sóng âm…").
4. Tệp lỗi: snackbar "3 tệp không nhập được · Xem" → popover danh sách tên tệp + lý do ("định dạng không hỗ trợ", "tệp hỏng", "tệp được bảo vệ").

### 2.3 Nhập từ link (F-062)
1. Ô `LinkInput` có ở: `home` (thẻ "Nhập từ link"), panel Media của màn hình dựng, phím Ctrl/⌘+L. Dán nhiều dòng (≤ 20 link).
2. Mỗi link thành một `DownloadItem` "Đang phân tích…" (≤ 5 s). Link lỗi hiện lý do ngay trong mục, không chặn link khác.
3. Link hợp lệ đầu tiên mở `LinkAnalyzeDialog` (nhiều link: dialog có danh sách bên trái, áp thiết lập chung cho tất cả):
   - Ảnh, tiêu đề, kênh, thời lượng, ngày đăng.
   - Chất lượng (mặc định cao nhất ≤ 1080p) kèm dung lượng ước tính; "Chỉ âm thanh"; "Tải kèm phụ đề tiếng Việt có sẵn" (ẩn nếu nguồn không có).
   - **Xác nhận quyền sử dụng** (nếu kênh chưa là "kênh của team"): ô tick bắt buộc + câu chữ nguyên văn F-062 mục 2; tick phụ "Đánh dấu kênh này là kênh của team". Nút **Tải** vô hiệu tới khi tick.
   - "Sau khi tải xong": Tạo dự án mới (mặc định lần đầu) / Thêm vào dự án đang mở / Chỉ lưu / **Tự dựng talkshow** (*đợt 3: F-063 M3, chỉ máy tính — desktop bật, màn hình tự dựng thiết kế đợt sau; điện thoại hiện vô hiệu kèm "Tự dựng talkshow chỉ có trên máy tính (Windows, macOS)", `home.html` C3*). Nhớ lựa chọn lần trước.
   - Cảnh báo dung lượng trống nếu < ước tính × 1,2.
4. Hàng đợi: panel "Tải về" bên phải `home` (desktop) / tab "Tải về" (mobile) / `TaskCenter` (màn hình dựng). Kéo để đổi thứ tự; tạm dừng/tiếp tục/huỷ (hỏi xác nhận).
5. Link đã tải trước đó cùng chất lượng: dialog hỏi "Dùng lại tệp đã có" (mặc định) / "Tải lại".

### 2.4 Dựng
Xem `screens/editor.html` và `screens/README.md`. Tự lưu ≤ 5 s, chỉ báo trên thanh tiêu đề: "Đã lưu · vừa xong" / "Đang lưu…" / lỗi "Không đủ bộ nhớ để lưu" (màu `danger`, không chặn).

### 2.5 Export (F-023)
1. Bấm **Xuất** (nút accent góc phải thanh tiêu đề) hoặc Ctrl/⌘+E. Vô hiệu khi dự án dài 0 (tooltip "Thêm clip vào track chính để xuất").
2. `ExportDialog`: tên tệp, thư mục (desktop), độ phân giải 720p/**1080p**/2K/4K, fps (mặc định = fps dự án), chất lượng Thấp/**Khuyến nghị**/Cao, kích thước khung, dung lượng ước tính. Mục không hỗ trợ trên máy bị vô hiệu + lý do.
3. **Kiểm tra trước khi xuất** (preflight, cùng dialog) — gom mọi câu hỏi mà đặc tả yêu cầu hỏi khi export vào **một chỗ**, thay vì nhiều hộp thoại nối nhau:
   | Điều kiện | Mức | Hành động trong dòng |
   |---|---|---|
   | Clip thiếu tệp (F-001 mục 6) | Cảnh báo | "Liên kết lại" · mặc định xuất khung đen + im lặng |
   | Đề xuất từ tục "đã chọn" chưa áp dụng (F-053 mục 10) | Cảnh báo | "Mở duyệt" · "Bỏ qua nhắc" |
   | Vùng Chỉ giọng chưa tách xong (F-051 mục 10) | Cảnh báo | Chọn: **Chờ tách xong rồi xuất** (mặc định) / Xuất với Toàn bộ âm clip tại các vùng đó |
   | Hiệu ứng tách nhạc chưa xử lý xong (F-056 mục 10) | Cảnh báo | Chọn: **Chờ xử lý xong** (mặc định) / Xuất với âm gốc (cảnh báo nhạc bản quyền còn) |
   | Nhạc thay thế lệch vùng (F-055) | Thông tin | "Xem vùng" |
   | Mọi thứ ổn | OK | "12 vùng tắt tiếng, 2 vùng nhạc sẽ được áp dụng" |
4. **Xuất** → dialog chuyển sang tiến độ: %, thời gian còn lại (hiện sau 5%), giai đoạn ("Chờ tách giọng 2 vùng…" → "Đang xuất"). Huỷ → xác nhận → dừng ≤ 2 s. Desktop: "Máy sẽ không ngủ trong lúc xuất". Trong lúc xuất, timeline khoá chỉnh sửa (hiển thị lớp mờ + "Đang xuất — chỉnh sửa tạm khoá"), preview vẫn xem được.
5. Thành công: Mở tệp · Mở thư mục (desktop) · Chia sẻ (hệ điều hành) · Quay lại dựng. Mobile: "Đã lưu vào Thư viện ảnh".

## 3. Trạng thái rỗng / đang tải / lỗi

| Chỗ | Rỗng | Đang tải | Lỗi |
|---|---|---|---|
| Danh sách dự án | Minh hoạ + "Chưa có dự án nào" + 2 nút: **Dự án mới**, **Nhập từ link** | Skeleton thẻ (≤ 2 s với 200 dự án) | Dự án hỏng: thẻ hiện "Đã khôi phục bản lưu gần nhất"; dự án từ phiên bản app mới hơn: thẻ khoá "Cần cập nhật app" |
| Tìm dự án | "Không có dự án khớp '…'" + nút xoá tìm | — | — |
| Màn hình dựng mới | Vùng thả lớn giữa timeline + preview đen có dòng "Thêm media để bắt đầu" | Clip skeleton trên track chính trong lúc import | Danh sách tệp lỗi (2.2) |
| Kho media | "Chưa có media" + Nhập tệp / Dán link | Ô skeleton; ô đang tạo ảnh thu nhỏ có vòng quay nhỏ | Ô lỗi: viền `danger`, lý do |
| Hàng đợi tải | "Chưa có mục tải nào. Dán link video của kênh team để bắt đầu." | Mục "Đang phân tích…", thanh tiến độ | Lý do cụ thể theo F-062 mục 1; "Nguồn đã thay đổi" có nút **Cập nhật**; "Chờ mạng · thử lại sau 15 s" |
| Mở dự án thiếu tệp | — | — | Banner trên timeline "2 clip thiếu tệp · Liên kết lại"; clip gạch chéo `danger`; preview khung "Thiếu tệp: VOD-03-12.mkv" |
| Export | Nút vô hiệu khi thời lượng 0 | Tiến độ | Hết dung lượng / lỗi mã hoá: thông điệp + Thử lại; trước khi xuất cảnh báo nếu dung lượng < ước tính × 1,5 |
| Mobile chuyển nền khi tải/xuất | — | Thông báo hệ thống tiến độ (nếu hệ điều hành cho phép) | Quay lại: "Đã tạm dừng khi ứng dụng chạy nền · Tiếp tục" |
