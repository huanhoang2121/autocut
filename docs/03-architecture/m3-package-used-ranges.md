# Giao kèo engine – app: gói "Chỉ đoạn được dùng", đợt 2 (F-073 7b)

> 2026-12-26 · PM viết để Dev BE và Dev FE làm song song. Nền là `engine-api.md` §13 và `m3-project-package.md`; file này chỉ ghi phần thêm hoặc đổi, và **thay ADR-010 §6.2–6.5**. Làm xong Dev BE chép phần chính thức vào `engine-api.md` và ghi thay đổi vào ADR-010 §14. Đổi tên hoặc hành vi thì ghi rõ trong báo cáo.

## 1. Cách làm: tệp media một phần
Không cắt thành nhiều file con và không mã hoá lại. Giữ **đúng các byte** của file gốc cần để giải mã những khoảng được dùng, cộng phần đầu/cuối chứa chỉ mục (`moov`, `Cues`...). Engine đọc nó như file gốc có lỗ trống: dấu thời gian, chỉ mục, xoay hình đều là của file gốc, nên lệch 0 khung hình và giải mã ra đúng từng bit.

- Tệp vật lý: `<tên gốc>.acpart` = phần đầu có mã nhận dạng riêng và số phiên bản (cỡ file gốc, bảng vị trí byte đã giữ → vị trí trong tệp, khoảng thời gian có sẵn, vân tay gốc) + các đoạn byte nối liền. Phần đầu tính xong trước khi ghi nên ghi tuần tự được thẳng vào gói.
- Mọi chỗ mở media của engine đi qua `media::open_input`: nhận ra mã nhận dạng thì đọc qua `AVIOContext` riêng. Đọc vào lỗ trống = hết dữ liệu (không trả số 0 giả, không treo, không coi là file hỏng); tua lại vẫn đọc tiếp được. Bộ giải mã đọc trước quá khoảng vẫn phải trả đủ các khung đã nhận.
- Bảng trong `.acpart` là dữ liệu không tin cậy: kiểm tràn số, chồng nhau, thứ tự, ngoài tệp, số đoạn tối đa.

**Dev BE thử ý này trước tiên** với MP4/MOV (H.264 có B-frame, HEVC GOP mở, âm thanh xen kẽ thưa) và MKV có Cues. Nếu có lỗi không vượt qua được thì dừng và báo PM, không tự chuyển sang cách cắt cũ.

## 2. Khoảng giữ lại
- Mọi khoảng nguồn `[srcIn, srcOut)` của clip ở mọi track, và mọi thứ khác mà dựng hình, tiếng, xuất đọc tới (nhạc lặp, nền, ảnh đại diện...). Mở rộng 2 s mỗi bên, kẹp `[0, thời lượng]`, gộp khoảng chạm hoặc chồng. Kết quả là **khoảng có sẵn**, tính bằng flick của file gốc.
- Byte: từ điểm giải mã được đầu tiên trước khoảng tới hết các khung cần cho cuối khoảng (cả khung tham chiếu GOP sau). Chỉ luồng hình và luồng tiếng dự án dùng.
- **Giữ nguyên cả file** khi: ảnh; định dạng không có chỉ mục đáng tin (FLV, TS, MP4 phân mảnh, MKV không Cues, mp3...); hoặc phần giữ lại ≥ 90% file. Không phải lỗi, chỉ báo cho người dùng.
- Media không gì dùng tới: không đóng gói, bỏ khỏi danh sách media của dự án trong gói. Clip thiếu file: như gói Đầy đủ.

## 3. Dữ liệu dự án
- Clip giữ nguyên `srcInFl/srcOutFl`, `durationFl`, `fingerprint` của file gốc. `MediaRef` thêm `"partial": {"ranges": [[startFl, endFl], ...], "originalBytes": n}`; có trong JSON trạng thái dự án gửi app. Khoá này được lưu và đọc lại; `summary.json` thêm `"partialMedia": true` khi dự án còn media một phần.
- **Trim, trượt, đổi tốc độ và mọi lệnh làm khoảng nguồn của clip rộng ra**: kẹp trong khoảng có sẵn chứa clip đó, kết quả lệnh có `"clamped":"partial_media_range"`. Không kẹp được (thêm clip từ phần không có) → `AC_ERR_MEDIA_OFFLINE` `"partial_media_range"`. Thêm media một phần vào timeline mà không nêu khoảng thì dùng khoảng có sẵn đầu tiên. Clip không bao giờ bắc qua lỗ trống.
- Việc quét nguồn (sóng âm, nhận dạng lời, quét từ tục, tách nhạc, thumbnail): chỉ chạy trong khoảng có sẵn, vị trí theo giờ nguồn gốc; phần trống để trống. Không báo lỗi giả, không đọc hết cả lỗ trống.
- `media.relink` về file gốc (vân tay và thời lượng khớp): bỏ `partial`, mọi điểm cắt giữ nguyên, hết giới hạn trim; là một bước undo như cũ. Relink sang một `.acpart` khác: `partial` theo tệp đó.

## 4. Ước tính và xuất
- `estimate` thêm `kinds.used_ranges: {bytes, confidence, wholeMedia: [{mediaId, name, reason}]}`; `reason`: `no_index` | `mostly_used` | `unsupported`. Ảnh không liệt kê. Sai số ≤ 10% (thực tế gần như đúng tuyệt đối vì cùng một phép tính). Đọc chỉ mục không quá 2 s cho file 4 giờ.
- `export` nhận `kind:"used_ranges"`; kết quả `kind`, `partialMedia` đúng thật. `reencodedMedia` luôn rỗng. "Kiểm kỹ", huỷ, `source_changed`, tiến độ: như gói Đầy đủ. Hết việc thì media nào giữ nguyên cả file mà mọi media đều vậy → `partialMedia:false`.
- Dự án đang có media một phần: `partialMedia:true`, **không** trả `kinds.full` (app đã có câu báo); `used_ranges` cắt tiếp từ các byte đang có.
- Gói: `kind:"used_ranges"`; media một phần có `"storage":"partial"` trong manifest và project. Giữ `formatVersion` 1; app 0.12 gặp gói này đã báo "cần cập nhật app". Gói Đầy đủ xuất ra không đổi (golden hash).

## 5. Nhập
Như gói Đầy đủ. Tệp `.acpart` vào kho media theo băm của chính nó, không đè hay thay file đầy đủ. `inspect`, `import` trả `kind` và `partialMedia` thật. Khoảng có sẵn trong dự án phải khớp với bảng của tệp, lệch thì media đó coi là hỏng.

## 6. App
- Hộp xuất: bật thẻ "Chỉ đoạn được dùng" khi có `kinds.used_ranges`; dung lượng mỗi loại; các kiểm tra (chỗ trống, giới hạn 4 GB) theo loại đang chọn; nhớ loại đã chọn thì **không**: luôn mở ở "Đầy đủ". Một dòng nêu các media vẫn giữ nguyên cả file. Dự án media một phần: thẻ Đầy đủ vô hiệu, chọn sẵn loại kia, một dòng báo gói sẽ ghi "media một phần".
- Dự án nhập: chip "◐ Media một phần" dưới tên dự án trong màn hình dựng và "◐ Từ gói" trên thẻ dự án (`design-system.md` `PartialMediaChip`, `project-package.html` B4, C13).
- Trim: tay kéo dừng ở giới hạn khoảng có sẵn ngay khi đang kéo; phần đệm còn lại vẽ sọc chéo mờ, chạm giới hạn thì vạch cảnh báo và câu *"Gói chỉ chứa một phần media — cần media gốc để làm thao tác này"*. Câu này cũng hiện cho mọi lệnh trả `clamped` hoặc lỗi `partial_media_range`.
- Fake engine mô phỏng các nhánh trên. Kênh AI: kết quả lệnh có `clamped` thì chuyển nguyên cho AI; không thêm lệnh gói.

## 7. Phiên bản và mục tiêu
ABI **0.13** (không thêm hàm). Buổi live 3 giờ dùng 15 đoạn 2 phút: gói ≤ 20% bản Đầy đủ. Thời gian xuất không lâu hơn gói Đầy đủ. Bộ nhớ không tăng theo cỡ file.

**Test bắt buộc:** giải mã từng khung ở mọi khoảng (đầu, giữa, cuối, phần đệm) từ file gốc và từ `.acpart` → băm giống hệt, cả hình lẫn tiếng; xuất video từ dự án gốc và dự án nhập giống hệt; `.acpart` hỏng hoặc cố ý làm sai không gây sập.
