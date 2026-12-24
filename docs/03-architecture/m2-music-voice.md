# Giao kèo engine – app: nhạc nền (F-018) và thu âm (F-020)

> 2026-12-24 · PM viết để Dev BE và Dev FE làm song song. Làm xong thì Dev BE chép phần chính thức vào `engine-api.md`. Muốn đổi tên hoặc hành vi thì ghi rõ trong báo cáo. Thời gian đều là flick trên timeline, trừ khi nói khác.

## 1. Vai trò clip âm thanh
- `clip.role`: `"music" | "voice" | "other"`; thiếu = `other`. Chỉ có ở clip loại `audio`. Split, nhân bản, clip con, import dự án, gói F-073 giữ nguyên vai trò. Tách tiếng (F-014) tạo `other`.
- `clip.set_role {clipIds, role}` → `{count, skipped}`. Lỗi `bad_role`, `not_audio` (không clip nào là audio).
- Nhận dạng giọng nói và quét từ tục (F-036, F-053) mặc định bỏ clip `music`; gọi đích danh clip thì vẫn chạy.

## 2. Lệnh nhạc (mỗi lệnh 1 bước undo)
| Lệnh | Kết quả | Quy tắc |
|---|---|---|
| `music.add {mediaIds, atFl}` | `{clipIds, trackId, skipped, trimmed}` | F-018 mục 3–5. Một track audio trống cho cả chuỗi, không hở. Bài bắt đầu từ cuối track chính trở đi bị bỏ (`skipped`). Track chính rỗng hoặc `atFl` ≥ cuối video: giữ nguyên độ dài, không bỏ bài nào. Âm lượng 1,0; fade vào 0,6 s; fade ra 3,5 s nếu hết ở cuối video, còn lại 1,0 s |
| `music.fit_end {clipId?}` | `{clipId, durationFl, missingFl}` | Thiếu `clipId` = clip `music` kết thúc muộn nhất. Cắt bớt hoặc kéo dài tới cuối track chính, fade ra 3,5 s. Không đủ bài: kéo hết bài, `missingFl` > 0. Khi kéo dài mà vướng clip sau: dừng ở clip đó |
| `music.replace {clipId, mediaId}` | `{clipId, durationFl}` | Giữ điểm đầu, âm lượng, fade vào, vai trò; phát từ đầu bài, tốc độ 1x; dài tối đa bằng clip cũ; fade ra theo quy tắc của `music.add` |

Lỗi chung: `media_not_found`, `no_audio`, `track_limit`, `no_music`, `no_main_clip` (`fit_end` khi track chính rỗng).

Lặp bài (Should) **không** làm đợt này.

## 3. Nghe thử một file
```c
ac_result ac_audition_play(ac_engine*, const char* locator, int64_t start);  /* thay file đang nghe */
ac_result ac_audition_stop(ac_engine*);
ac_result ac_audition_get(ac_engine*, char** out_json); /* {"playing","positionFl","durationFl"} */
```
Bắt đầu nghe thử thì preview của dự án đang phát được tạm dừng (app gọi). Tiếng ra ≤ 500 ms.

## 4. Thu âm
```c
ac_result ac_audio_inputs(ac_engine*, char** out_json);
/* {"inputs":[{"id","name","isDefault","bluetooth"}],"access":"granted|denied|unknown"} — không mở micro */
ac_result ac_recorder_open(ac_project*, const char* config_json, ac_recorder** out); /* {"deviceId":""} "" = theo hệ thống; mở micro để đo mức */
void      ac_recorder_close(ac_recorder*);                                       /* ngừng micro ngay */
ac_result ac_recorder_start(ac_recorder*, ac_preview*, const char* params_json);
/* {"atFl","playProject":false,"maxFl"} — engine tự cho preview chạy từ atFl và canh lệch trễ */
ac_result ac_recorder_stop(ac_recorder*, char** out_json);
/* {"recordingId","atFl","durationFl","peakDb","reason"} */
ac_result ac_recorder_get(ac_recorder*, ac_recorder_status* out); /* không chặn: state, elapsed, peak_db, reason */
```
- `state`: 0 đo mức, 1 đang thu, 2 đã dừng. `reason`: 0 người dùng, 1 đủ thời lượng, 2 mất micro, 3 hết chỗ, 4 lỗi ghi. Engine tự dừng vì 1–4 thì app thấy qua `get` rồi gọi `stop` để lấy kết quả.
- Lỗi mở: `mic_denied`, `mic_busy`, `no_mic`. Lỗi thu: `too_short` (< 0,5 s, file bị bỏ).
- File WAV 48 kHz mono 16-bit trong thư mục dự án, đi theo dự án khi nhân bản và đóng gói F-073; ghi và cập nhật độ dài trong header ít nhất mỗi 2 giây để khôi phục được khi app tắt đột ngột.
- `playProject:false`: loa im, hình vẫn chạy. Qua cuối video: hình đứng ở khung cuối, vẫn thu.
- `voice.add {recordingId, atFl, name}` → `{clipId, mediaId, trackId}`: media + clip vai trò `voice`, âm lượng 1,0, không fade, track audio trống gần nhất; 1 bước undo. Lỗi `recording_not_found`, `track_limit`.
- `ac_project_get_json(project, "recordings")` → bản thu chưa đặt lên timeline (sau khi app tắt đột ngột): `[{"recordingId","atFl","durationFl"}]`. Bỏ một bản: `ac_recording_discard(ac_project*, const char* recording_id)`. "Bỏ và thu lại" = undo `voice.add` rồi `discard`.

## 5. Kênh AI (F-075)
Có `clip.set_role`, `music.add`, `music.fit_end`, `music.replace`. Bài bị cấm trả lỗi `music_banned` (app kiểm trước khi gửi engine). `voice.add`, thu âm và mở micro **không có** trên kênh AI: trả `not_allowed`.

## 6. Nhạc của tôi — phần tối thiểu cho đợt này (F-058, chỉ trong app)
Nhập file từ máy (chép vào dữ liệu app), danh sách, tìm, yêu thích, gần đây, nghe thử, đổi tên, xoá; đánh dấu cấm và gỡ cấm trên máy này (nhận theo dấu vân tay file). **Chưa làm:** trích nhạc từ clip, xuất/nhập danh sách cấm, đồng bộ.

## 7. Riêng tư khi phát triển và kiểm thử
**Không mở micro thật** trong lúc phát triển, chạy test hay CI. Test dùng thiết bị giả (backend null của miniaudio) hoặc nguồn mẫu tự sinh. Không commit bản thu nào.
