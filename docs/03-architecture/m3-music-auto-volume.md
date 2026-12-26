# Giao kèo engine – app: tự chỉnh âm lượng nhạc (F-071)

> 2026-12-26 · PM viết để Dev BE và Dev FE làm song song. Thay các bản phác `engine-api.md` §6.5 và §14 (Dev BE chép bản chính thức vào đó khi xong). Muốn đổi tên hoặc hành vi thì ghi rõ trong báo cáo. Thời gian là flick trên timeline, trừ khi nói khác. Mỗi lệnh 1 bước undo. ABI **0.14**, chỉ thêm.

## 0. Hai chế độ, một cơ chế
- `voice` — **"Giảm nhạc khi có giọng"** (F-071 mục 9): có giọng 0,2; còn lại 1,0.
- `scenes` — **"Theo cảnh"** (F-071 mục 1, 8): nói 0,2; b-roll 0,7; timelapse, teaser, montage, magic 1,0; phim 0,15.

Cả hai: phân tích → danh sách cảnh → `music.auto_volume.apply` dựng điểm âm lượng trên clip nhạc. Chỉ đụng clip vai trò `music`.

## 1. Điểm âm lượng
Lưu ở `clip.audio.volumeKeyframes` (thiếu = không có; dự án không dùng thì xuất ra **y hệt** như trước):
```json
{ "enabled": true,
  "points": [ { "id": "k1", "srcFl": 0, "gain": 0.7, "curve": "smooth", "origin": "auto" },
              { "id": "k2", "srcFl": 7056000000, "gain": 0.3, "curve": "smooth", "origin": "user", "autoFl": 7056000000 } ],
  "auto": { "mode": "voice", "levels": {"speech":0.2, "…":1.0}, "signature": "…" } }
```
- `srcFl` là thời gian nguồn (clip lặp: vị trí trên trục trải dài). JSON trả cho app có thêm `timelineFl` và `inside` (nằm trong clip). `id` chỉ duy nhất trong một clip.
- `gain` 0–2, nhân **sau** âm lượng clip. `curve` của đoạn từ điểm này tới điểm sau: `smooth` (smoothstep, mặc định) hoặc `linear`. Trước điểm đầu và sau điểm cuối giữ giá trị gần nhất. Bỏ `hold` của bản phác.
- Điểm nằm ngoài clip **được giữ và vẫn tham gia tính đường**: nhờ vậy split, trim, kéo dài không làm đổi đường. Split: hai nửa cùng giữ đủ danh sách. App chỉ vẽ và đếm điểm `inside`.
- Mọi chỗ dời trục nguồn của clip (`shift_source`, tắt lặp) dời theo các điểm. `music.replace`: điểm giữ **vị trí trên timeline**. Nhân bản, import_range, gói, clip con: mang theo.
- Tính ở mức mẫu, preview và export dùng chung. Dùng được trên mọi clip có tiếng, nhưng app chỉ hiện ở clip nhạc.

| Lệnh | Tham số | Quy tắc |
|---|---|---|
| `clip.volume_kf.add` | `clipId, timelineFl, gain?, curve?` → `{pointId}` | Thiếu `gain` = giá trị đường tại đó. Đã có điểm cách ≤ 1 khung: sửa điểm đó |
| `clip.volume_kf.update` | `clipId, pointId, gain?, timelineFl?, curve?` | Dời không vượt điểm kề (chừa 1 khung), kẹp trong clip. Dùng được giao dịch gộp khi kéo |
| `clip.volume_kf.delete` | `clipId, pointIds[]` | |
| `clip.volume_kf.clear` | `clipIds[]` | Bỏ hẳn `volumeKeyframes` |
| `clip.volume_kf.set_enabled` | `clipIds[], enabled` | Tắt tạm, không mất điểm |

Sửa hoặc dời điểm `auto` → thành `user`, nhớ `autoFl` = `srcFl` ban đầu. Lỗi: `no_audio`, `point_not_found`, `bad_gain`, `no_keyframes`.

`ac_clip_sample_volume_keyframes` như header: app vẽ đường bằng hàm này, không tự tính.

## 2. Loại cảnh đặt tay
Khác bản phác: lưu ở **clip track chính** theo thời gian nguồn, `clip.sceneKinds: [{srcInFl, srcOutFl, kind}]`, để đi theo nội dung khi sửa video.
- `scene.set_kind {startFl, endFl, kind}`: `speech | broll | timelapse | teaser | montage | magic | film`; đè phần chồng, chia theo clip. `scene.clear_kind {startFl, endFl}`. Lỗi `bad_kind`, `bad_range`, `no_main_clip`.
- Không tự áp lại.

## 3. Phân tích: `ac_music_scene_analyze_start(project, params_json, out_task)`
`params`: `{"mode":"voice"|"scenes"}`. Bỏ các tham số khác của bản phác. Có tiến độ, huỷ được, không khoá việc sửa.

Kết quả: `{"signature","speechSource":"transcript"|"vad"|"mixed"|"none","scenes":[{"startFl","endFl","kind","source":"auto"|"user"}],"cutsFl":[…]}`; cảnh phủ kín 0 → cuối track chính, không chồng. Chế độ `voice` chỉ trả `speech` và `broll`, bỏ qua loại đặt tay.

**Giọng nói** lấy từ mọi clip **nghe được** không phải nhạc, trên mọi track (clip chính, tiếng tách, thu âm). Không tính: clip hoặc track tắt tiếng, âm lượng 0, video đã tách tiếng, phần nằm trong vùng nhạc F-055 (`purpose:"music"`).
- Đoạn nguồn đã có transcript trong kho → dùng từ trong đó: bỏ câu ảo giác, bỏ đoạn chỉ gồm từ đệm (à, ừ, ờ, ừm, ơ, hừm, ha…). Từ cách nhau ≤ 0,5 s là một đoạn.
- Chưa có → **phát hiện giọng nói bằng mô hình VAD đã kèm app**. Không tự chạy nhận dạng lời. Kết quả VAD lưu theo dấu vân tay tệp, lần sau dùng lại, chỉ quét phần chưa có.
- Không có mô hình và không có transcript cho phần cần quét → lỗi task `model_missing`.
- Tốc độ clip > 1,5x: tiếng clip đó không tính là giọng; chế độ `scenes` là `timelapse`.
- Gộp: hai đoạn giọng cách nhau < **3,0 s** thành một (giảm 1,0 s + tăng 1,0 s + ít nhất 1,0 s ở mức cao). Đoạn đứng riêng < 0,25 s thì bỏ.
- Loại đặt tay thắng tự nhận.

`signature` = băm những gì quyết định kết quả (clip nghe được không phải nhạc: tệp, đoạn nguồn, vị trí, tốc độ, tắt tiếng, vùng nhạc; loại đặt tay; chế độ). Không gồm âm lượng khác 0 hay chữ, hình.

Mục tiêu tốc độ: 1 giờ tiếng ≤ 60 s trên máy này lần đầu, lần sau ≤ 1 s. Đo và ghi số thật.

## 4. Áp: `music.auto_volume.apply`
```json
{"cmd":"music.auto_volume.apply","clipIds":["…"],"mode":"voice","signature":"…","scenes":[…],"cutsFl":[…],
 "levels":{"speech":0.2,"broll":1.0,"timelapse":1.0,"teaser":1.0,"montage":1.0,"magic":1.0,"film":1.0},
 "resetVolume":true, "userPoints":"keep"|"overwrite"}
```
→ `{"count", "points", "keptUserPoints", "clamped"}`
- `clipIds` thiếu = mọi clip nhạc, **trừ** nhạc thay thế của vùng F-055 (`skipped` = số bị bỏ). Gọi đích danh thì áp.
- `signature` khác hiện tại → `AC_ERR_INVALID_STATE` `scenes_outdated`: app phân tích lại.
- Có điểm `user` mà thiếu `userPoints` → `AC_ERR_INVALID_STATE` `user_points_exist`, kết quả `{"userPoints": n}`.
- `resetVolume: true`: đưa âm lượng clip về 1,0 trong cùng bước undo.
- Mức `speech` < 0,1 → kẹp 0,1, `clamped: true`. Các mức khác 0–2.

**Dựng điểm** (hàm thuần, mọi số là hằng số):
- Giảm: bắt đầu 1,0 s trước điểm vào, tới mức thấp **đúng** điểm vào. Tăng: bắt đầu ở điểm cắt đầu tiên trong vòng 1,0 s sau khi hết giọng, không có thì ngay khi hết giọng; tới mức cao sau 1,0 s. Áp cho mọi cặp mức khác nhau, không riêng `speech`.
- Cảnh quá ngắn cho cả hai đoạn chuyển: không vượt quá, không chồng điểm; ưu tiên giữ mức **thấp** đúng chỗ có giọng.
- Clip nhạc bắt đầu giữa cảnh: vào đúng mức cảnh đó.
- **Đầu và cuối clip dùng fade F-021, không tạo điểm về 0.** Đầu chưa có fade thì đặt fade theo F-018 mục 4 (vào 0,6 s; ra 1,0 s hoặc 3,5 s ở cuối video), trừ chỗ nối liền cùng bài do split.
- `keep`: giữ điểm `user`; bỏ điểm tự dựng cách ≤ 100 ms so với `srcFl` hoặc `autoFl` của điểm `user`. Điểm người dùng đã xoá sẽ có lại.
- Không bước nhảy > 1 dB giữa hai mẫu.

## 5. Truy vấn `music_volume` (`ac_project_query`)
`{"clips":[{"clipId","enabled","points","userPoints","mode","levels","stale"}]}`, chỉ clip nhạc có `volumeKeyframes`. `stale` = `signature` lúc áp khác hiện tại, hoặc clip nhạc đã dời, đổi tốc độ, kéo dài ra ngoài phần đã áp. Phải nhanh: gọi sau mỗi lần sửa.

## 6. App
Theo `flows/F-071-…md`, `screens/music.html` phần E, `editor.html` D2, `settings.html` C3; khác ở các điểm sau:
- Nhóm "Nhạc nền" của tab Âm thanh có hai lối: công tắc **"Giảm nhạc khi có giọng"** (bật = phân tích + áp ngay; tắt = xoá điểm, có undo) và **"Âm lượng theo cảnh…"** mở panel. Menu chuột phải của clip nhạc có cả hai.
- Panel có chọn chế độ, bảng mức + "Sửa ›", cảnh ở playhead (chỉ chế độ `scenes`), điểm đang chọn (thời điểm, mức, dB, xoá), Áp lại, Xoá toàn bộ điểm.
- Bảng mức lưu ở cài đặt chung của app, theo từng chế độ, có "Về mặc định". Chưa có bảng theo creator.
- Âm lượng clip ≠ 100% khi áp lần đầu: hỏi **Đưa về 100%** (chọn sẵn) / **Giữ** (F-018 quy tắc 8).
- Câu báo khi chưa có nhận dạng: "Đang tìm đoạn nói… 40%" + Huỷ; vẫn dựng được. Kết quả tới sau khi người dùng đã sửa: `scenes_outdated` → tự phân tích lại, tối đa 2 lần rồi báo.
- Không có giọng nào: vẫn áp, báo "Không thấy đoạn nói nào".
- `stale` → banner "Cảnh đã thay đổi · Áp lại". Không tự áp lại.
- Kéo điểm: 1 lần kéo = 1 undo; có vùng chạm đủ to; Alt+nhấp thêm điểm; Del xoá điểm **đang chọn**, không xoá clip.
- DLL cũ hơn 0.14: các lối vào vô hiệu kèm "cần cập nhật app".

**Kênh AI (F-075):** cho phép không cần xác nhận `clip.volume_kf.*`, `scene.*`, và lệnh mức app `music.auto_volume {clipIds?, mode, resetVolume?, userPoints?}` (phân tích + áp, trả kết quả khi xong; không dùng trong batch). Lệnh `music.auto_volume.apply` thô không mở ra kênh.

## 7. Kiểm
Engine: mọi quy tắc trên bằng hàm thuần; đo mức trên file xuất (sine) theo TC-F-071-01, 04…12, 14…19, sai ≤ 0,5 dB và ≤ 20 ms; preview = export; dự án cũ giữ golden hash. App: test với engine giả và với engine thật. Không commit clip hay tiếng của team.
