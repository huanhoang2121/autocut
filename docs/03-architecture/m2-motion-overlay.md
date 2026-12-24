# Giao kèo engine – app: chữ động (F-016) và hình chồng (F-031)

> 2026-12-24 · PM viết để Dev BE và Dev FE làm song song. Làm xong thì Dev BE chép phần chính thức vào `engine-api.md`. Muốn đổi tên hoặc hành vi thì ghi rõ trong báo cáo. Thời gian là flick, trừ khi nói khác. Mỗi lệnh 1 bước undo.

## 1. Chữ động
Lưu ở **clip** (không nằm trong `text`, nên sao chép kiểu chữ không mang theo): `clip.motion = {"in": M, "out": M}`, thiếu bên nào = không có chuyển động. `M = {"kind", "dir"?, "durationFl"}`.
- `kind`: `fade | slide | zoom | type`. `dir` (chỉ `slide`): `up | down | left | right`, mặc định `up`, là hướng chữ **đi**.
- `durationFl`: 0,1–2,0 s, làm tròn bội 0,05 s; mặc định 0,3 s, `type` 1,0 s. Công thức và thứ tự ký tự: F-016 quy tắc 1, 4, 5, 6.
- `kind` lạ (bản app mới hơn): giữ nguyên dữ liệu, chữ đứng yên.
- `get_json` thêm trường **tính ra** (không lưu) `activeFl` trong mỗi `M`: thời lượng đang chạy sau khi co vì clip ngắn.

| Lệnh | Kết quả | Quy tắc |
|---|---|---|
| `text.set_motion {clipIds, in?, out?}` | `{count, skipped, limited:[{clipId, side, durationFl}]}` | Thiếu `in`/`out` = giữ nguyên bên đó; `null` = bỏ. Trong `M` gửi lên, `durationFl` thiếu = giữ số đang có nếu cùng `kind`, khác `kind` = mặc định. Vào + ra dài hơn clip: giới hạn bên vừa đặt, ghi vào `limited`; còn dưới 0,1 s thì lỗi `clip_too_short`. Chỉ clip trên track `text`; clip khác tính vào `skipped`, không clip nào hợp lệ → `not_text` |
| `text.apply_motion_to_track {fromClipId}` | `{count, limited}` | Chép cả vào và ra (kể cả "không") cho mọi clip chữ cùng track |

Split: phần đầu giữ `in`, phần sau giữ `out`. Trim giữ số đã đặt. Nhân bản, `project.import_range`, gói F-073 giữ nguyên. `subclip.autocut` tạo hoặc làm lại tiêu đề thì bỏ `motion`.

**Xem thử:**
```c
/* Phát [start, end) một lần rồi dừng và hiện lại khung `return_to`. mute != 0: không ra tiếng.
   Lệnh play/pause/seek khác trong lúc phát thì huỷ xem thử và không nhảy về. */
ac_result ac_preview_play_range(ac_preview*, int64_t start, int64_t end, int64_t return_to, int32_t mute);
```
Khung đầu ra ≤ 300 ms. Playhead mà app hiện (và lưu) không đổi trong lúc xem thử. **Rê chuột để diễn thử khi chưa áp: không làm đợt này**, bấm là áp và diễn thử một lần.

## 2. Độ đục, bo góc, viền
| Lệnh | Quy tắc |
|---|---|
| `clip.set_opacity {clipIds, opacity}` | 0–1, làm tròn 0,01; clip hình ở mọi track. Lưu `clip.opacity`, thiếu = 1. Clip có bố cục F-064: mờ **cả khối** như một hình. Nền canvas (kể cả nền mờ lấy từ clip) không mờ theo |
| `clip.set_frame {clipIds, radius?, border?, borderColor?}` | 0–200 px, 0–20 px, `#RRGGBB`; px canvas 1080p, không đổi theo cỡ hay crop. Lưu `clip.frame`. Trường thiếu = giữ nguyên. Clip track chính hoặc có bố cục F-064: tính vào `skipped` |

Kết quả chung `{count, skipped}`. Lỗi: `not_visual`, `not_overlay` (`set_frame` không clip nào hợp lệ), `bad_value`.

## 3. Hình chồng
| Lệnh | Kết quả | Quy tắc |
|---|---|---|
| `overlay.add {mediaId, atFl, trackId?, durationFl?}` | `{clipId, trackId, startFl}` | Video: cả độ dài; ảnh: 3,0 s. Cỡ 35% (`scale` 0,35, `fit`), góc phải trên, cách mép 40 px. Thiếu `trackId`: track overlay **trên cùng** nếu trống ở khoảng đó; không thì tạo track mới trên cùng; đủ 10 track thì track cao nhất còn trống; hết chỗ → `track_limit`. Có `trackId` mà vướng: như thiếu |
| `overlay.place {clipIds, anchor}` | `{count, skipped}` | `tl t tr l c r bl b br`; cách mép 40 px theo khung bao sau crop và xoay |
| `overlay.reorder {clipId, to}` | `{clipId, trackId, layer, layers}` | `up down top bottom`. Lớp = các clip overlay **chồng thời gian** với clip này. `up` = vượt đúng một lớp ngay trên. Thời điểm không đổi; thứ tự trên hình giữa các clip khác không đổi. Cần thì chèn track mới; track overlay thành trống vì lệnh này thì bỏ. Đã ở cuối đường: không lỗi, không tạo bước undo |
| `overlay.cover {clipId}` | `{clipId, trackId, durationFl}` | Chỉ ảnh: từ 0 tới cuối track chính, giữ lớp; vướng clip khác cùng track thì sang track mới sát trên. Lỗi `not_image`, `no_main_clip` |

Lỗi chung: `media_not_found`, `media_no_video` (tệp chỉ có tiếng), `track_limit`, `not_overlay`. Clip kéo từ track chính lên (`clip.move`) giữ cỡ và vị trí như đang có. Alpha của PNG/WebP không để viền đen hoặc trắng khi thu nhỏ. Tiếng của video chồng: 100%.

App tự tính "Lớp 2 / 3", "lệch cuối video" (> 1 khung) và "ngoài khung" từ dữ liệu dự án, cùng định nghĩa lớp như trên.

## 4. Kênh AI (F-075)
Cho phép cả 8 lệnh, không cần xác nhận. `project_view` có `motion`, `opacity`, `frame`.

## 5. Tương thích
ABI 0.10 (chỉ thêm). `ac_preview_play_range` không có trong DLL cũ: app áp kiểu nhưng không diễn thử. Dự án không dùng các trường mới phải xuất ra **y hệt** như trước (golden hash không đổi).
