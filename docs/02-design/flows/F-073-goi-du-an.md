# Luồng: Xuất / nhập gói dự án (chuyển dự án kèm media giữa các máy)
Mã liên quan: **F-073** (Must, M3, cả 4 nền tảng) · F-001 (danh sách dự án, thiếu tệp/liên kết lại, phiên bản định dạng) · F-063 mục 19 (sửa tiếp trên điện thoại dự án tự dựng) · F-051 mục 4c (hồ sơ creator đi kèm gói)
Màn hình: `screens/project-package.html` (chính), `screens/home.html` (lối vào), `screens/settings.html` (Hồ sơ creator)

> Ngày: 2026-12-05 · Người viết: Designer · Dựa trên F-073 bản "Đã chốt 2026-12-05 (Q-F073-1 … 4)". Số liệu hiệu năng còn là đề xuất BA (Q-F073-5) — không ảnh hưởng bố cục.

## 1. Lối vào
| Thao tác | Máy tính (Windows, macOS) | Điện thoại (iOS, Android) |
|---|---|---|
| Xuất gói | Menu ⋯ / chuột phải thẻ dự án › **Xuất gói dự án…** · Màn hình dựng: tên dự án ▾ › Thông tin dự án › **Xuất gói dự án…** | Nhấn giữ thẻ dự án › **Xuất gói dự án** · Màn hình dựng: ⓘ › Thông tin dự án › Xuất gói |
| Nhập gói | Nút **⇩ Nhập gói…** ở đầu màn hình Dự án · **thả tệp gói** vào cửa sổ Dự án · mở tệp gói từ hệ điều hành (nhấp đúp) | ⋯ ở đầu màn hình Dự án › **Nhập gói dự án…** · mở/chia sẻ tệp gói tới app từ Tệp, ổ đám mây, AirDrop… |

Không thêm phím tắt mới (bộ phím đã duyệt giữ nguyên).

## 2. Sơ đồ — xuất gói
```mermaid
flowchart TD
    A[Thẻ dự án ⋯ / Thông tin dự án] -->|Xuất gói dự án| B{Dự án đang mở<br/>có thay đổi chưa lưu?}
    B -->|có| B1[Tự lưu trước]
    B -->|không| C
    B1 --> C[Hộp thoại Xuất gói<br/>Loại: Đầy đủ chọn sẵn / Chỉ đoạn được dùng<br/>mỗi loại có dung lượng ước tính]
    C --> D[Kiểm tra trước khi xuất<br/>tính lại khi đổi loại / nơi lưu]
    D -->|thiếu tệp| D1[Cảnh báo + Liên kết lại…<br/>Xuất = Tiếp tục, gói ghi 'thiếu tệp']
    D -->|nơi lưu thiếu chỗ<br/>< ước tính + 5%| D2[Chặn: cần / còn<br/>Chọn nơi khác · Dùng Chỉ đoạn được dùng]
    D -->|ổ giới hạn 4 GB/tệp| D3[Chặn: nêu lý do<br/>Chọn nơi khác · Chỉ đoạn được dùng]
    D -->|dự án đang dùng media một phần| D4[Chỉ còn loại Chỉ đoạn được dùng<br/>+ thông báo gói ghi 'media một phần']
    D1 --> E
    D --> E[Xuất gói]
    E --> F[Tiến độ %, GB, còn lại, bước<br/>≥ 1 lần/giây]
    F -->|Huỷ| F1[Dừng ≤ 2 s, xoá tệp dở<br/>dự án không đổi]
    F -->|Chạy nền - máy tính| F2[Trung tâm tác vụ<br/>vẫn dùng app]
    F -->|app vào nền bị dừng - điện thoại| F3[Xoá tệp dở<br/>'Bị gián đoạn · Xuất lại']
    F -->|hết dung lượng giữa chừng| F4[Dừng, xoá tệp dở, báo]
    F -->|xong + kiểm tra nhanh đạt · bật Kiểm kỹ thì đọc lại toàn bộ| G[Đổi sang tên cuối cùng<br/>trùng tên → thêm ' (2)']
    G --> H[Xong: tên, đường dẫn, dung lượng thật<br/>Máy tính: Mở thư mục · Điện thoại: Chia sẻ tệp… / Hiện trong Tệp]
```

## 3. Sơ đồ — nhập gói
```mermaid
flowchart TD
    A[Nhập gói… / thả tệp / mở tệp từ app khác] --> B[Đang kiểm tra gói ≤ 5 s]
    B -->|không phải gói| X1[Tệp không phải gói dự án hợp lệ]
    B -->|formatVersion / định dạng dự án mới hơn| X2[Gói được tạo bằng phiên bản app mới hơn —<br/>cần cập nhật app để mở + phiên bản đã xuất]
    B -->|phần dữ liệu dự án hỏng| X3[Gói bị hỏng hoặc chưa chép xong<br/>không tạo dự án]
    B -->|thiếu quyền đọc tệp - điện thoại| X4[Cần cấp quyền · Mở cài đặt]
    B -->|hợp lệ| C[Xác nhận nhập: tên, loại gói, xuất từ đâu,<br/>số media, dung lượng cần, creator]
    C -->|trống < cần + 1 GB| X5[Chặn: Cần X GB, máy còn Y GB<br/>Mở Lưu trữ · không ghi gì]
    C -->|đã có dự án cùng mã| C1[Báo: sẽ tạo bản mới<br/>tên (nhập dd-MM-yyyy HH:mm)]
    C1 --> D
    C -->|Nhập| D[Tiến độ %, Huỷ]
    D -->|Huỷ / app bị đóng / ổ ngoài rút ra| D1[Dừng ≤ 2 s, xoá mọi thứ đã ghi<br/>không có dự án dở]
    D -->|vài media hỏng| D2{Huỷ hay<br/>Nhập phần còn lại?}
    D2 -->|Nhập phần còn lại| E
    D2 -->|Huỷ| D1
    D --> E[Tổng kết: media, âm thay thế mới / dùng lại,<br/>creator thêm mới, font thiếu]
    E -->|preset creator khác máy| E1[Giữ preset của máy; dự án vẫn dùng preset trong gói<br/>Thay bằng preset trong gói · Lưu thành bản riêng · Để sau]
    E --> F[Mở dự án]
    F -->|thiết bị không hỗ trợ một phần dữ liệu<br/>ví dụ tự dựng talkshow trên điện thoại| F1[Thông báo một lần: Phần chỉ có trên máy tính<br/>xem lại ở Thông tin dự án]
    F -->|gói Chỉ đoạn được dùng| F2[Chip ◐ Media một phần<br/>trim tối đa tới hết phần đệm]
```

## 4. Các bước chi tiết

### 4.1 Hộp thoại Xuất gói (`project-package.html` A1, B1)
1. **Thông tin dự án**: tên, tỉ lệ, số clip, số tệp media sẽ đóng gói, creator, nhãn "dựng bằng Tự dựng talkshow" nếu có.
2. **Loại gói** — `PackageTypeOption` ×2 (radio card): **Đầy đủ** (chọn sẵn, mô tả "Media gốc nguyên vẹn") và **Chỉ đoạn được dùng** (mô tả giới hạn: không trim vượt 2 giây đệm, không chạy lại tự dựng). Mỗi thẻ hiện dung lượng ước tính. Không có "Bản nhẹ" (v2).
3. **Nơi lưu**
   - Máy tính: ô thư mục + "Đổi…", luôn hiện dung lượng trống của nơi lưu (cập nhật khi đổi). Nhớ thư mục lần trước.
   - Điện thoại: sheet kiểm tra theo bộ nhớ máy; bấm **Tạo gói** → trình chọn nơi lưu của hệ thống (Tệp / bộ nhớ) → kiểm tra lại dung lượng nơi đã chọn → ghi. Xong → **Chia sẻ tệp…** (bảng chia sẻ hệ điều hành) hoặc **Hiện trong Tệp / Mở thư mục**. Quyết định: tách "lưu" và "chia sẻ" thành hai bước để kiểm tra dung lượng được trước khi ghi và người dùng luôn còn một bản trên máy.
4. **Tên tệp**: `<tên dự án>_yyyyMMdd-HHmm` (giờ máy); ký tự không hợp lệ trên bất kỳ nền tảng nào thay bằng `_` ngay khi gõ, có dòng nhắc nhỏ khi bị thay. Đuôi tệp `.acpkg` (chốt 2026-12-07). Ô "Kiểm kỹ gói sau khi xuất" (mặc định tắt): xuất xong chỉ kiểm tra nhanh, bật thì đọc lại toàn bộ gói. Nhập xong trên điện thoại: gợi ý xoá tệp gói (`project-package.html` B5).
5. **Kiểm tra trước khi xuất** (cùng kiểu `PreflightItem` với Export):
   | Điều kiện | Mức | Hành động |
   |---|---|---|
   | Clip thiếu tệp | Cảnh báo | "Liên kết lại…"; bấm Xuất gói = **Tiếp tục** (gói ghi clip là "thiếu tệp") |
   | Trống < ước tính + 5% | Chặn | "Chọn nơi khác…" · "Dùng Chỉ đoạn được dùng" (nếu loại kia vừa) |
   | Ổ giới hạn 4 GB/tệp (nếu phát hiện được) | Chặn | như trên; không chia gói |
   | Dự án đang dùng media một phần | Thông tin | thẻ Đầy đủ vô hiệu; gói ghi "media một phần" |
   | Dự án đang mở | Thông tin | "sẽ lưu trước khi đóng gói" |
   | Kèm / không kèm | Thông tin | một dòng liệt kê, không có tuỳ chọn |
6. **Lưu ý riêng tư** một dòng: "Gói chứa toàn bộ media và phụ đề của dự án — cân nhắc nơi bạn gửi tệp. Gói không đặt mật khẩu."
7. **Tiến độ**: máy tính — cùng hộp thoại, có "Chạy nền" (thu về Trung tâm tác vụ, vẫn duyệt/dựng dự án khác); điện thoại — trang toàn màn hình, nhắc giữ app mở. Huỷ không hỏi xác nhận (không mất dữ liệu).

### 4.2 Nhập gói (`project-package.html` A2, B3, C6–C10)
1. Kiểm tra gói chạy ngay khi có tệp (≤ 5 s, vòng quay + "Đang kiểm tra gói…").
2. Hộp xác nhận: tên dự án trong gói, loại gói, "Xuất từ <phiên bản app> · <nền tảng> · <thời điểm>", số media, **dung lượng cần**, creator (đã có / sẽ thêm), dòng dung lượng ✓/✕. Máy tính có thêm "Lưu media vào" (mặc định thư mục app quản lý).
3. Nhập lại dự án đã có trên máy → dòng thông tin "sẽ tạo dự án **mới** <tên> (nhập dd-MM-yyyy HH:mm); dự án đang có giữ nguyên". Không có lựa chọn ghi đè.
4. Tổng kết sau khi nhập: media, âm thay thế mới/dùng lại, creator thêm mới, font thiếu; xung đột preset creator có 3 lựa chọn (thay bằng preset trong gói · lưu thành bản riêng `<tên> (nhập dd-MM)` · để sau). Nút chính **Mở dự án**.
5. Dự án mới xuất hiện đầu danh sách (sửa gần nhất). Gói "Chỉ đoạn được dùng" → thẻ có nhãn **◐ Từ gói**.

### 4.3 Dự án đã nhập khi dựng
- **Thông tin dự án** (`ProjectInfoPopover`, C11): tên, **creator** (đổi được), khung, nguồn gốc ("Nhập từ gói … · ◐ media một phần"), "Phần không hỗ trợ trên máy này (n) ›", nút Xuất gói. Mở từ: máy tính — nút ▾ ngay sau tên dự án trên thanh tiêu đề màn hình dựng (bấm vào chữ tên vẫn là sửa tên như F-001, F2); điện thoại — nút ⓘ trên thanh tiêu đề.
- **Thông báo một lần** khi mở lần đầu trên thiết bị không hỗ trợ một phần dữ liệu (B4) — câu chữ F-073 mục 10: *"Dự án có dữ liệu tự dựng talkshow — chỉ chạy lại/duyệt được trên máy tính (Windows, macOS)"*, liệt kê phần không có và phần vẫn dùng được.
- **Media một phần** (C13): khi trim, phần đệm còn lại vẽ sọc chéo mờ; chạm giới hạn → vạch cam + snackbar *"Gói chỉ chứa một phần media — cần media gốc để làm thao tác này"* (cùng câu khi thêm clip từ phần nguồn không có, chạy lại phân tích). Liên kết lại về tệp gốc (F-001) → chip biến mất.
- **Vùng "Chỉ giọng" dùng dự phòng** (không có kết quả tách trên máy đích): banner trên timeline "n vùng đang tắt toàn bộ âm (máy này không tách được giọng)" — dùng lại trạng thái dự phòng của `MuteRegion`.
- **Font thiếu**: cảnh báo một lần khi mở, liệt kê tên font.
- **Xoá dự án đã nhập** (C12): ô "Xoá luôn media đã nhập cùng gói" **tick sẵn**, ghi dung lượng giải phóng; tệp còn dự án khác dùng được giữ.

## 5. Trạng thái rỗng / đang tải / lỗi
| Chỗ | Rỗng | Đang tải | Lỗi |
|---|---|---|---|
| Hộp thoại xuất | — | Ước tính dung lượng: skeleton số trong thẻ loại gói (≤ 1 s) | Thiếu chỗ / giới hạn 4 GB (chặn) · thiếu tệp (cảnh báo) · hết dung lượng giữa chừng · bị gián đoạn khi chạy nền |
| Kiểm tra gói | — | "Đang kiểm tra gói…" | Không hợp lệ · gói mới hơn (cần cập nhật app) · hỏng phần dự án · thiếu quyền đọc tệp |
| Nhập | — | Tiến độ %, Huỷ | Thiếu chỗ (chặn trước) · hỏng vài media (Huỷ / Nhập phần còn lại) · ổ ngoài bị ngắt (lỗi đọc tệp, đã dọn) · hết dung lượng giữa chừng |
| Danh sách dự án sau khi app bị đóng khi đang nhập | Không có thẻ dở | — | — |
| Dự án đã nhập | — | Ảnh thu nhỏ/sóng âm tạo lại dần ở nền (skeleton) | Clip "thiếu tệp" (gói ghi thiếu / media hỏng) · "không phát được trên thiết bị này" (codec) — khác nhãn "thiếu tệp": viền xám + chữ, gợi ý chuyển đổi trên máy tính |

## 6. Responsive
- **Máy tính (≥ 1024)**: hộp thoại 640 (xuất) / 600 (nhập) giữa màn hình, Enter/Esc.
- **Vừa (600–1023)**: như máy tính, hộp thoại chiếm tối đa 90% chiều rộng.
- **Điện thoại (< 600)**: sheet kéo lên; thẻ loại gói xếp dọc, cao ≥ 64 pt; nút chính 48 pt cố định đáy; tiến độ toàn màn hình.
