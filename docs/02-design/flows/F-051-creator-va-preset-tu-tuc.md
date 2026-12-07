# Luồng: Creator của dự án & preset xử lý từ tục theo creator
Mã liên quan: **F-051 mục 4c** (preset theo creator — chốt Q-27, 2026-12-05) · F-053 mục 6 (lựa chọn cho đợt áp dụng) · F-054 · F-001 (thuộc tính dự án) · F-063 (hồ sơ creator) · F-064/F-066 (danh sách creator dùng chung) · F-071 (bảng mức nhạc theo creator) · F-073 (hồ sơ creator đi kèm gói)
Màn hình: `screens/home.html` (chọn creator khi tạo), `screens/project-package.html` C11 (Thông tin dự án), `screens/settings.html` (Hồ sơ creator C4, B4; Tắt tiếng & che chữ A), `screens/mute-review.html` (chân panel + C4)

> Ngày: 2026-12-05 · Người viết: Designer

## 1. Quyết định thiết kế
| # | Câu hỏi | Quyết định | Lý do |
|---|---|---|---|
| 1 | Chọn creator cho dự án ở đâu? | **Khi tạo dự án** (thẻ "Dự án mới" desktop: ô "Creator" dưới 4 nút tỉ lệ; mobile: hàng "Creator" trong sheet Dự án mới) **và** trong **Thông tin dự án** (popover ▾ cạnh tên dự án / nút ⓘ trên mobile). Mặc định "Không gắn"; ô ở màn hình Dự án **nhớ lựa chọn lần trước**. | Một editor thường làm liên tiếp nhiều dự án cho cùng creator → nhớ lần trước bớt thao tác; vẫn sửa được sau mà không cần màn hình cài đặt dự án riêng. |
| 2 | Dự án tạo bởi F-063 / tạo từ link / thả tệp | F-063: tự gắn creator của hồ sơ đã chọn. Tạo từ link / thả tệp / Ctrl+N: dùng giá trị đang hiện ở ô Creator của màn hình Dự án. | Không thêm bước hỏi. |
| 3 | Chỉnh preset từ tục ở đâu? | **Cài đặt › Hồ sơ creator › <creator> › "Xử lý từ tục"** (segmented: Mặc định chung · Âm thay thế · Tắt hẳn · Giảm; kèm tham số âm / mức % khi cần). Mặc định chung vẫn ở **Cài đặt › Tắt tiếng & che chữ** (đổi tên "Kiểu xử lý mặc định chung", có liên kết tới Hồ sơ creator). | Preset là một phần hồ sơ creator (F-051 4c); để cạnh preset bố cục / mẫu thumbnail / bảng mức nhạc của cùng creator. |
| 4 | Người dùng biết vùng mới sẽ có kiểu gì, lấy từ đâu? | Mọi chỗ hiện thiết lập cho vùng mới đều có **dòng nguồn**: "Đổi cho đợt này" / "Theo preset creator <tên>" / "Theo mặc định chung". Có ở chân panel Duyệt từ tục (F-053), RegionInspector khi vừa tạo vùng bằng click (F-054), Thông tin dự án. | Ba tầng ưu tiên dễ gây bất ngờ ("sao lần này lại tắt hẳn?") nếu không ghi nguồn. |
| 5 | Thêm creator | "＋ Thêm creator…" ở danh sách Hồ sơ creator và cuối danh sách chọn creator: chỉ hỏi tên (1–50 ký tự, không trùng). Creator mới có preset = "Mặc định chung". | F-051 4c nói "creator mới tạo có preset trống"; không có chỗ tạo thì không gắn được dự án. Đổi tên / xoá creator vẫn chờ DQ-15. |

## 2. Thứ tự ưu tiên khi tạo vùng mục đích "từ cấm"
```mermaid
flowchart TD
    A[Tạo vùng: áp dụng F-053 / click F-054 / kéo tay] --> B{Đợt áp dụng F-053<br/>có lựa chọn riêng?}
    B -->|có| K1[Dùng lựa chọn của đợt<br/>nguồn: Đổi cho đợt này]
    B -->|không / F-054 / kéo tay| C{Dự án gắn creator<br/>và creator đã đặt preset?}
    C -->|có| K2[Dùng preset creator + tham số kèm<br/>nguồn: Theo preset creator X]
    C -->|không gắn / preset = Mặc định chung| K3[Dùng mặc định chung<br/>khi cài app: Âm thay thế Piu<br/>nguồn: Theo mặc định chung]
    K1 --> P[Phạm vi tắt luôn theo mặc định chung Chỉ giọng<br/>trừ khi đợt áp dụng đổi]
    K2 --> P
    K3 --> P
    P --> S[Phụ đề vẫn che piu với mọi kiểu]
```

## 3. Các bước
### 3.1 Gắn creator
1. Màn hình Dự án → thẻ "Dự án mới": ô **Creator** (AcSelect): "Không gắn" · danh sách creator (logo nhỏ + tên) · "＋ Thêm creator…". Chọn xong bấm tỉ lệ để tạo.
2. Màn hình dựng → ▾ cạnh tên → **Thông tin dự án** → Creator. Đổi creator: snackbar "Vùng tạo từ giờ theo preset của <creator> · vùng đã có giữ nguyên". Không tự đổi vùng cũ (F-051 4c).
3. Thẻ dự án hiện tên creator ở dòng phụ (chỉ hiển thị; lọc/nhóm theo creator vẫn là DQ-11).

### 3.2 Đặt preset
1. Cài đặt › Hồ sơ creator › chọn creator → hàng **Xử lý từ tục**.
2. Chọn "Âm thay thế" → hiện hàng "Âm" (bộ chọn âm, mặc định "theo âm mặc định chung"); chọn "Giảm" → hàng "Mức" (0–50%, bước 5, mặc định theo cài đặt chung).
3. Lưu ngay; mô tả nhắc "Đổi preset không sửa vùng đã có — dùng 'Áp kiểu cho toàn bộ vùng' trong dự án nếu cần".

### 3.3 Đổi cho đợt áp dụng (F-053)
Chân panel Duyệt từ tục → "Đổi cho đợt này" → popover Kiểu + Phạm vi → "Dùng cho đợt này". "Về như đề xuất" bỏ lựa chọn riêng. Chỉ ảnh hưởng đợt đó.

## 4. Trạng thái
| Chỗ | Rỗng | Lỗi / biên |
|---|---|---|
| Danh sách creator | "Chưa có creator. Thêm creator để gắn dự án và đặt preset." + nút | Tên trùng: lỗi dưới ô tên |
| Preset trỏ tới âm tự thêm đã bị xoá | — | Hàng "Âm" hiện "Piu (âm cũ đã bị xoá)" màu cảnh báo; vùng mới dùng Piu (F-051 4a) |
| Dự án nhập từ gói có preset creator khác máy | — | Tổng kết nhập (F-073, `project-package.html` C10): giữ preset máy, dự án dùng preset trong gói; Thay / Lưu bản riêng / Để sau |

## 5. Responsive
Máy tính: ô Creator 28 px trong thẻ Dự án mới; Hồ sơ creator là cột 200 + nội dung trong Cài đặt. Điện thoại: hàng 52 pt mở trang danh sách creator (✓ bên phải); Hồ sơ creator là trang riêng, kiểu xử lý là 4 hàng chọn một (B4).
