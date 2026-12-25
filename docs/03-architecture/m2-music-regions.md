# Giao kèo engine – app: phần nhạc còn lại (F-018 lặp, F-055, F-058)

> 2026-12-25 · PM viết để Dev BE và Dev FE làm song song. Làm xong thì Dev BE chép phần chính thức vào `engine-api.md`. Muốn đổi tên hoặc hành vi thì ghi rõ trong báo cáo. Thời gian là flick trên timeline, trừ khi nói khác. Mỗi lệnh 1 bước undo.

## 1. Vùng nhạc (F-055) — mở rộng `regions.*` (engine-api §6.10)
Thêm hai trường vào vùng, vẫn lưu trong `muteRegions`:
- `purpose`: `"word" | "music"`, thiếu = `word`. Vùng `word` chỉ ghi ra trường này khi là `music`, để dự án cũ xuất ra **y hệt**.
- `fadeFl`: chỉ vùng `music`, 0–2,0 s, làm tròn bội 50 ms, mặc định 0,3 s; thời gian timeline, nằm **ngoài** hai mép, không vượt mép clip. Vùng `word` giữ fade 10 ms.

Quy tắc riêng của vùng `music`:
- `mode` chỉ `mute` (mặc định) hoặc `reduce` (`percent` mặc định 10, bội 5); `scope` luôn `all`. Gửi `mode:"sound"` → lỗi `bad_mode`.
- Tối thiểu 0,5 s **trên timeline**: ngắn hơn thì nới đều hai bên, sát mép clip thì nới vào trong, clip ngắn hơn 0,5 s thì phủ cả clip. Kết quả lệnh có `widened` = số vùng đã nới.
- Chồng hoặc chạm vùng `music` khác trên cùng clip → gộp, kiểu và fade theo vùng mới; kết quả có `merged` = số vùng cũ bị gộp. **Không** gộp với vùng `word`.
- Chỗ chồng vùng `word`: lấy mức nhỏ hơn; tiếng thay thế của vùng `word` vẫn phát.
- Không đổi chữ phụ đề thành "piu" (`shownText` chỉ tính vùng `word`).

| Lệnh | Kết quả | Quy tắc |
|---|---|---|
| `regions.add {regions, purpose?, fadeFl?, ..}` | như cũ + `widened`, `merged` | `startFl`/`endFl` ngoài clip thì kẹp vào clip (đã có). Chọn qua 2 clip: app gửi 2 mục |
| `regions.update {.., purpose?, fadeFl?}` | như cũ + `widened`, `merged`, `muted` | Đổi `word` → `music`: kiểu `sound` thành `mute` (`muted` = số vùng bị đổi kiểu), `scope` `all`, fade 0,3 s, nới 0,5 s. Đổi `music` → `word`: giữ kiểu, `scope` `voice`, bỏ fade và liên kết nhạc thay thế |
| `regions.set_music {clipId, regionId, mediaId, loop?}` | `{musicClipId, trackId, startFl, durationFl}` | Đặt hoặc đổi nhạc thay thế. Clip vai trò `music`, từ đầu bài, 1x, 100%, đúng khoảng vùng (tròn khung gần nhất), fade vào/ra = `fadeFl`. Bài ngắn hơn: hết bài thì dừng, trừ khi `loop:true` (mục 2). Track audio trống gần nhất, hết chỗ → `track_limit`. Vùng đã có nhạc: thay ngay trên clip đó, giữ âm lượng, đặt lại khoảng |
| `regions.realign_music {clipId, regionId}` | như trên | Đưa clip nhạc về đúng khoảng vùng, giữ bài, âm lượng, lặp; vướng thì sang track trống |
| `regions.clear_music {clipId, regionId}` | `{removed}` | Xoá clip nhạc thay thế, vùng giữ nguyên |

Liên kết lưu ở vùng: `musicClipId`. Clip nhạc là clip bình thường: sửa, dời, xoá tự do; **không** tự đi theo vùng. Clip nhạc không còn → coi như chưa có nhạc thay thế. Split clip nguồn giữa vùng: các mảnh vùng cùng trỏ một clip nhạc, khoảng để so là hợp các mảnh. Nhân bản clip nguồn: bản sao bỏ liên kết. Clip con, `project.import_range`: ánh xạ sang id mới, không đi theo thì bỏ.

Truy vấn `regions` thêm cho vùng `music` có nhạc: `music: {clipId, mediaId, startFl, endFl, loop, short, drift}`.
- `short`: hết bài trước cuối vùng mà không lặp.
- `drift`: mép đầu lệch > 1 khung, hoặc mép cuối lệch > 1 khung mà không phải do `short`.

Xoá clip nhạc thay thế, xoá clip nguồn: không kéo theo bên kia.

Lỗi mới: `bad_mode`, `not_music_region` (`set_music`, `realign_music`, `clear_music` trên vùng `word`), `no_region_music` (`realign`, `clear` khi chưa có nhạc).

## 2. Lặp bài (F-018 mục 10, F-055 mục 5)
Lưu `clip.loop: true` (thiếu = không), chỉ clip vai trò `music`.
- **Trục nguồn trải dài:** bài dài `D`, trộn `X` = 100 ms, chu kỳ `P = D − X`. Với clip lặp, `srcInFl`/`srcOutFl` là vị trí `v` trên trục này và được vượt `D`. Tiếng tại `v`: `k = floor(v / P)`, `u = v − kP`. Khi `k ≥ 1` và `u < X`: trộn đuôi bài (`P + u`, nhỏ dần) với đầu bài (`u`, to dần) theo cos/sin; còn lại phát `u`. Lần đầu (`k = 0`) không trộn.
- Vì thế split, trim, dời, tốc độ, fade, vùng che chạy như cũ; trim phải không còn bị chặn ở cuối bài. App vẽ sóng âm và vạch ↻ (tại `v = kP`) bằng cùng công thức. **Tính bằng mẫu 48 kHz ở engine**, sai lệch vẽ < 1 ms không sao.
- Bài dưới 1,0 s không lặp được: `too_short_to_loop`.

| Lệnh | Kết quả | Quy tắc |
|---|---|---|
| `music.set_loop {clipId, loop}` | `{clipId, durationFl, loop}` | **Bật:** kéo tới cuối track chính (nhạc thay thế của vùng: tới cuối vùng); đã dài hơn hoặc vướng clip sau thì dừng đúng quy tắc của `music.fit_end`; không bao giờ làm ngắn đi. **Tắt:** clip lùi về phần của **một** lượt bài (`srcIn` đưa về lượt đầu, dài tối đa tới hết bài). Fade ra tính lại theo F-018 mục 4; nhạc thay thế giữ fade của vùng |

- `music.fit_end` trên clip lặp: luôn kéo được tới cuối, `missingFl` 0. `music.replace` giữ `loop` (bài mới quá ngắn → tắt lặp) và khi lặp thì giữ nguyên độ dài clip.
- Nhận dạng giọng khi gọi đích danh clip lặp: chỉ nghe lượt đầu.
- Đổi vai trò khác `music` trên clip lặp: lỗi `loop_needs_music`, không tự cắt.

## 3. Trích tiếng từ clip hoặc tệp (F-058 mục 1)
```c
/* params: {"locator","startFl","endFl","fadeInFl":0,"fadeOutFl":0,"outPath"} — thời gian nguồn.
   Kết quả task: {"path","durationFl","sampleRate","channels","bytes","fingerprint"} */
ac_result ac_audio_extract_start(ac_engine*, const char* params_json, ac_task_id* out_task);
```
- Track tiếng mặc định, tốc độ 1x, không áp gì của dự án. Giữ sample rate và số kênh của nguồn, **không mất mát** so với tiếng đã giải mã: **FLAC** nếu bản FFmpeg của app có bộ mã hoá, không thì WAV. App đưa `outPath` **không có đuôi**, engine thêm đuôi và trả `path`.
- Đoạn 1,0 s – 60 phút (`bad_range`); fade 0–5,0 s. Mép đúng ≤ 10 ms, theo thời gian tiếng của nguồn. Dừng ở cuối nguồn thì lấy tới đó.
- Có tiến độ, huỷ được. Ghi tệp tạm rồi mới đổi tên; huỷ, lỗi hoặc hết đĩa (`AC_ERR_DISK_FULL` hay mã tương đương đang có) không để lại tệp. Nguồn không tiếng: `no_audio`. Không ghi đè tệp có sẵn.
- Mục tiêu: 5 phút tiếng ≤ 10 s; đoạn cuối của nguồn 4 giờ phải nhảy thẳng tới, không giải mã từ đầu.

## 4. Nhật ký nguồn và danh sách cấm (F-058 mục 6–8) — chỉ trong app
**Bản ghi** (khoá: dấu vân tay; hoặc tên + nghệ sĩ đã gọn khoảng trắng, chữ thường, bỏ dấu): `title, artist, fingerprints[], source {name, url}, downloadedAt?, status "normal"|"banned"|"unbanned", platform?, claimedAt?, note?, changedAt, changedBy, device, history[]`. Mục lịch sử: `at, by, device, status, platform?, claimedAt?, reason?`; chỉ thêm.

**Tệp xuất:** văn bản UTF-8, đuôi `.txt`, mỗi dòng một đối tượng JSON. Dòng đầu `{"autocut":"music-log","version":1,"exportedAt":"…","by":"…","device":"…"}`, sau đó mỗi dòng một bản ghi. Thời điểm là ISO 8601 UTC tới giây (`2026-12-25T03:04:05Z`), ngày là `YYYY-MM-DD`. Tên mặc định `autocut-nhac-YYYYMMDD.txt`. Trường lạ giữ nguyên khi gộp rồi xuất lại; `version` lớn hơn thì báo cần cập nhật app, dữ liệu không đổi.

**Nhập:** đọc hết và kiểm trước, rồi mới ghi một lần. Không phải UTF-8 hoặc thiếu dòng đầu → báo lỗi, dữ liệu không đổi. Dòng hỏng thì bỏ qua và liệt kê số dòng. Chấp nhận BOM, CRLF, dòng trống.
- Trùng khoá → gộp: trạng thái và các trường theo `changedAt` mới nhất; thiếu `changedAt` = cũ nhất; bằng nhau tới giây mà khác trạng thái → `banned` và đếm là xung đột. Lịch sử hai bên gộp, bỏ mục trùng (thời điểm, người, máy, trạng thái). Vân tay hai bên gộp.
- `changedAt` muộn hơn giờ máy > 24 giờ: vẫn gộp, liệt kê riêng.
- Tổng kết: thêm, cập nhật, mới bị cấm, được gỡ cấm, xung đột, dòng lỗi, thời điểm bất thường. Nhập lại cùng tệp: không đổi gì.
- Dữ liệu cấm đang có trong `library.json` được chuyển sang bản ghi mới, không mất. Hai bài cấm mặc định theo F-058 mục 6, người "Mặc định của app", ngày 2026-12-03.

**Cấm một bài:** ẩn khỏi mọi bộ chọn, xoá tệp khỏi Nhạc của tôi theo cách xoá đang có (giữ khi còn dự án dùng). Hộp cấm ghi rõ tệp sẽ bị xoá khỏi máy này.

## 5. Kênh AI (F-075)
Cho phép, không cần xác nhận: các lệnh `regions.*` mới và `music.set_loop`; bài bị cấm trả `music_banned` cả ở `regions.set_music`. **Không** có trên kênh AI: trích tiếng, cấm, gỡ cấm, xuất và nhập danh sách.

## 6. Tương thích
ABI 0.11 (chỉ thêm). DLL cũ thiếu `ac_audio_extract_start`: nút trích hiện vô hiệu kèm "cần cập nhật app". Dự án không dùng trường mới xuất ra **y hệt** như trước (golden hash không đổi).

## 7. Khác so với bản trên sau khi làm (2026-12-25)
Bản chính thức là `engine-api.md` §6.10, §6.12, §6.15. Những chỗ đã đổi hoặc bổ sung:
- **Gộp vùng có nhạc thay thế:** không clip nhạc nào bị xoá hay dời. Vùng vừa tạo hoặc vừa kéo giữ nhạc của nó; chưa có thì nhận nhạc của vùng bị gộp sớm nhất. Vùng dài ra thì `drift` cho tới khi `realign_music`.
- **`all: true`** của `regions.update`, `regions.remove` chỉ tính vùng `word`. Bỏ mọi vùng nhạc: `regions.remove {all: true, purpose: "music"}`.
- **`clear_music`** trả `removed` là mảng id clip.
- **Tệp trích là FLAC trong MP4, đuôi `.m4a`**: bản FFmpeg của app không đọc và ghi được `.flac` trần. Kết quả có thêm `codec`. Nguồn AAC/MP3/Opus hoặc số thực được làm tròn về 24-bit.
- **`music.fit_end` trên clip lặp** vẫn dừng ở clip kế tiếp, khi đó `missingFl` > 0.
- **Gộp danh sách cấm:** bản ghi `normal` không bao giờ thắng `banned` hoặc `unbanned`, dù mới hơn (thêm bài không được vô tình gỡ cấm). Thêm trường `editedAt` cho lần sửa nguồn, ghi chú. Bài không có nghệ sĩ chỉ khớp theo tên khi một bên thiếu vân tay.
- **Bài bị cấm do nhập danh sách** chỉ bị ẩn, tệp vẫn giữ; cấm bằng tay mới xoá tệp.
- Danh sách trên máy lưu ở `<AppData>/music/log.txt`.
