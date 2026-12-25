# Giao kèo engine – app: gói dự án `.acpkg`, đợt 1 (F-073)

> 2026-12-25 · PM viết để Dev BE và Dev FE làm song song. Nền là `engine-api.md` §13, `autocut_engine.h` (mục package) và ADR-010; file này chỉ ghi phạm vi đợt 1 và những chỗ **bổ sung hoặc thay** bản đó. Làm xong Dev BE chép phần chính thức vào `engine-api.md`. Đổi tên hoặc hành vi thì ghi rõ trong báo cáo.

## 1. Phạm vi
- **Có:** loại "Đầy đủ": ước tính, xuất, "Kiểm kỹ", kiểm tra gói, nhập, nhập phần còn lại khi vài media hỏng, xoá dự án kèm media đã nhập. Windows và macOS dùng chung mã; không có hàm riêng Windows ngoài chỗ đã có nhánh cho nền tảng khác.
- **Chưa:** "Chỉ đoạn được dùng" (đợt 2), kèm kết quả tách giọng, `fd:` của Android, hồ sơ creator và âm thay thế tự import (app chưa có hai thứ này), chọn thư mục kho media, mở gói bằng nhấp đúp từ hệ điều hành.
- `kind:"used_ranges"` ở hàm xuất → `AC_ERR_NOT_IMPLEMENTED`. Ước tính **không** trả khoá `kinds.used_ranges`; app thấy thiếu khoá thì hiện thẻ đó vô hiệu "Chưa có ở bản này". Gói `used_ranges` hoặc `partialMedia:true` khi nhập → `AC_ERR_VERSION_TOO_NEW`.

## 2. Thư mục
- Dự án mới tạo ở `projectsDir` do app truyền (bắt buộc ở `inspect` và `import`; là thư mục app đang liệt kê dự án). Tên thư mục con là id dự án mới; engine trả `projectDir`.
- Kho media: `<app_data>/media-store/<xxh3>/<tên gốc đã làm sạch>`. Vùng tạm: `<app_data>/staging/<id>/`.
- **Không có `refs.json`.** Media nào đang được dùng thì tính bằng cách đọc mọi dự án trong thư mục cha của dự án bị xoá và `<app_data>/projects`, gồm cả bản `.prev`. Có dự án không đọc được → coi như nó dùng tất cả: **không xoá** media nào, kết quả báo lý do.
- Chỉ xoá file nằm trong `media-store`; không bao giờ xoá theo locator trỏ ra ngoài.

## 3. Xuất
`estimate` thêm vào `project`: `systemFonts: ["Tên font", ..]` (font trên máy mà lớp chữ đang dùng, không trùng) và `mediaBytes`. Media trùng đường dẫn chỉ đóng gói một lần. Media không clip nào dùng vẫn đóng gói ở loại "Đầy đủ" nếu dự án còn giữ.

Dùng trạng thái **đã lưu** gần nhất; app gọi `ac_project_save_now` trước. File media bị đổi hoặc ngắn đi trong lúc chép → thất bại `AC_ERR_IO` `"source_changed"`, không ra gói sai.

**"Kiểm kỹ" (thay mô tả cũ "sai thì xoá file"):**
- Đọc lại khi file còn tên `.part`; tiến độ `phase:"verify"`.
- Huỷ trong lúc kiểm: **giữ gói**, đổi sang tên cuối, `TASK_COMPLETED` với `verified:"skipped"`.
- Sai lệch: đổi tên thành `<tên>_HONG.acpkg` (không ghi đè), `TASK_FAILED` `AC_ERR_CORRUPT_FILE` `"verify_mismatch"`, json `{"path", "entries":[tên mục]}`.

Huỷ trước đó: xoá `.part`, `TASK_CANCELLED`. Đích trùng với một file media của dự án → `AC_ERR_INVALID_ARGUMENT`.

## 4. Nhập
- `lineageId`: dự án chưa có trường này thì lineage là **id của chính nó**; engine chỉ ghi `lineageId` vào dự án **được nhập**. Dự án thường xuất ra y hệt như trước (golden hash không đổi). Nhân bản dự án: bỏ `lineageId` (là dự án khác).
- `existingProjects`: dự án trong `projectsDir` có cùng lineage. App tự ghép tên `<tên> (nhập dd-MM-yyyy HH:mm)`, cắt phần tên gốc để cả tên ≤ 100 ký tự.
- Dự án nhập có `importedFrom {packageCreatedAt, writerPlatform, kind, importedAt}`, hiện trong `summary.json` để danh sách dự án đánh dấu được.
- Kết quả `done` thêm `name`, `missingMedia: [{mediaId,name,clipCount}]` (gồm media hỏng khi nhập phần còn lại), `missingFonts: [tên]`.
- Media đã có trong kho cùng băm **và cùng kích thước**: dùng lại, bỏ qua mục đó trong gói (không chép, không kiểm băm).
- Media hỏng hoặc thiếu do gói cắt cụt: xử lý như nhau. Phần dự án hỏng: `AC_ERR_CORRUPT_FILE` `"project_damaged"`, dọn sạch.
- Giá trị trong gói là dữ liệu không tin cậy: tên mục không làm đường dẫn; tên file gốc phải làm sạch (kể cả `..`, `\`, `/`, tên dành riêng, quá dài); locator trong `project.acproj` không phải `pkg:` thì coi là thiếu file, **không** mở đường dẫn đó.
- Vùng tạm có khoá giữ bởi tiến trình đang nhập. Lúc tạo engine: chỉ dọn vùng tạm và `.part` (theo nhật ký `<app_data>/jobs/package-jobs.json`) **không** còn ai giữ khoá.
- Bản dự án mới xuất hiện trong `projectsDir` bằng một lần đổi tên cuối cùng.

## 5. Xoá dự án
`ac_project_query_owned_media` → thêm `"complete": true|false`; `false` khi có dự án không đọc được (khi đó `items` rỗng). `ac_project_delete(dir, 1)` xoá đúng danh sách đó sau khi thư mục dự án đã xoá xong. Media không xoá được: vẫn trả `AC_OK`, ghi log.

## 6. App
- Lối vào: menu thẻ dự án và thông tin dự án/menu trong màn hình dựng → **Xuất gói dự án…**; nút **Nhập gói…** ở màn hình Dự án (đang để trống, `home_screen.dart`) và thả tệp `.acpkg` vào màn hình đó. Theo `flows/F-073-goi-du-an.md`, `screens/project-package.html`.
- Hộp xuất: hai thẻ loại gói, dung lượng ước tính, nơi lưu (nhớ lần trước) + dung lượng trống, tên tệp sửa được, "Kiểm kỹ" (mặc định tắt, nhớ), kiểm tra trước khi xuất, một dòng riêng tư, một dòng font máy khi có.
- Tiến độ có Huỷ và **Chạy nền** (vẫn mở, dựng dự án khác); chỉ một tác vụ gói một lúc ở app. Đóng app khi đang chạy: theo cách app đang làm với xuất video.
- Nhập xong: tổng kết, media/font thiếu, nút **Mở dự án**; danh sách tự làm mới. Media hỏng: **Huỷ** / **Nhập phần còn lại**, nêu số clip.
- Xoá dự án có media trong kho: ô "Xoá luôn media đã nhập cùng gói" tick sẵn, ghi dung lượng; `complete:false` hoặc không có media thì không hiện ô.
- Điện thoại: dùng trình chọn/lưu file đang có; gợi ý xoá tệp gói sau khi nhập thành công. Chia sẻ tệp cần thư viện mới → **không thêm thư viện**, ghi vào báo cáo.
- DLL cũ hoặc `NOT_IMPLEMENTED`: nút vô hiệu kèm "cần cập nhật app". Fake engine mô phỏng đủ các nhánh để test.
- Kênh AI: **không** có lệnh xuất, nhập gói hay xoá media.

## 7. Tương thích và mục tiêu
ABI **0.12** (không thêm hàm, nhưng các hàm package chạy thật và thêm trường JSON). Xuất và nhập ≤ 1,5 lần thời gian chép cùng tệp trên cùng ổ; phần không phải media ≤ 5 s; `inspect` ≤ 5 s; huỷ ≤ 2 s; bộ nhớ không tăng theo cỡ gói.

## 8. Khác so với bản trên sau khi làm (2026-12-26)
Bản chính thức là `engine-api.md` §13. Những chỗ đã đổi hoặc bổ sung:
- `projectsDir` phải cùng ổ với `app_data` (bước cuối là đổi tên): khác ổ → `AC_ERR_INVALID_ARGUMENT` `"other_volume"`.
- Xuất nhận thêm `appVersion`, ghi vào `writer.app`; app truyền phiên bản của mình.
- Huỷ nhập khi chỉ còn các lần đổi tên cuối thì việc nhập vẫn hoàn tất (`TASK_COMPLETED`).
- `ac_package_import_finish(…, 0)` trả `{"state":"discarded"}`; `accept=1` lỗi thì gọi lại được với cùng `stagingId`.
- Đường dẫn font và đường dẫn media của máy nguồn không vào gói.
- Xoá dự án chờ tác vụ gói khác tối đa 30 s; quá hạn thì vẫn xoá dự án, media được giữ.
- App chưa có Trung tâm tác vụ: việc chạy nền hiện ở thanh dưới cùng. Chưa có nút "Liên kết lại…" trong hộp xuất và nút chia sẻ trên điện thoại.
