# Dùng kênh điều khiển cho AI (F-075)

## Bật
1. Mở Autocut → **Cài đặt** (thanh bên trái ở màn hình chính) → chọn **Chỉ đọc** hoặc **Đọc và sửa**. Mặc định là Tắt.
2. Bấm **Sao chép** ở dòng của trợ lý anh dùng rồi chạy một lần trong terminal. Với Claude Code:
   ```powershell
   claude mcp add --scope user autocut -- "<thư mục app>\cli\autocut.exe" mcp
   ```
3. Mở dự án, rồi yêu cầu trợ lý sửa bằng lời. Timeline đổi ngay trên màn hình; mỗi lượt sửa là một bước hoàn tác, Ctrl+Z như thường.

Trợ lý AI có thể gửi dữ liệu nó đọc được (tên clip, chữ, ảnh chụp preview) tới dịch vụ của nó. Chỉ kết nối trợ lý tin cậy.

## App sẽ hỏi khi
AI xoá từ 10 clip hoặc hơn 30% thời lượng, đổi tỉ lệ khung hình hoặc fps, liên kết lại media lệch thời lượng, đóng dự án hoặc mở dự án khác. Không trả lời trong 60 giây là từ chối. Xuất video không hỏi, nhưng không bao giờ ghi đè file.

## Từ dòng lệnh
`autocut help` liệt kê mọi lệnh. Thời gian tính bằng giây, kết quả là JSON.

```powershell
autocut status
autocut commands clip.split
autocut exec '{\"cmd\":\"clip.split\",\"atSec\":12.5}'
autocut batch lenh.json --label "Cắt câu hỏi 1"
autocut snapshot --at 1,5 -o D:\Tam
autocut export D:\Video\HL01.mp4 --wait
```

Trong một batch, lệnh sau dùng được kết quả của lệnh trước (đếm từ 0): `{"$ref":"#0.clipId"}`. Một lệnh hỏng thì cả batch bị bỏ.

PowerShell 5.1 làm mất dấu `"` khi truyền JSON cho chương trình ngoài nên phải viết `\"` như trên; từ PowerShell 7 thì viết `"` bình thường. Nhiều lệnh thì dùng `batch` với file (UTF-8).

## Clip con highlight (F-074)
`project_get_state` có danh sách `subclips` (mã HL, title, đầu–cuối, trạng thái xuất). Lệnh: `subclip.add`, `subclip.update`, `subclip.remove`, `subclip.split_part` (chia bản dài thành phần), `subclip.autocut`, `subclip.set_title_font`, `subclip.set_options`. Xuất một clip con thành file riêng: `export_start` với `subclipId`, hoặc:

```powershell
autocut exec '{\"cmd\":\"subclip.autocut\",\"startSec\":12,\"endSec\":75,\"content\":\"Câu hỏi\"}'
autocut export D:\Video\HL01.mp4 --subclip s_1 --quality low --wait
```

## Phụ đề tự động (F-036)
`captions_generate` chạy nền, theo dõi bằng `captions_status` (thêm `srt: true` để đọc chữ), dừng bằng `captions_cancel`. Câu viết hoặc sửa tay được giữ. Lệnh sửa: `captions.add`, `.update`, `.split`, `.merge`, `.replace`, `.set_look`, `.import_srt`, `.clear`.

```powershell
autocut captions --start 10 --end 45 --words 3 --wait
autocut captions-status --srt
```

**Che từ tục.** `profanity_scan` chạy nền, `profanity_status` trả các chỗ tìm thấy (`selected` = chắc chắn; `reason` = cần người xem), rồi che bằng lệnh `regions.add`. Thêm `apply: true` để che luôn các chỗ chắc chắn. Trong vùng che, cả nhạc và tiếng game cũng bị che.

```powershell
autocut profanity --wait
autocut profanity --apply --mode mute --wait
autocut exec '{\"cmd\":\"regions.add\",\"regions\":[{\"clipId\":\"c_1\",\"startSec\":12.4,\"endSec\":12.8,\"count\":2}]}'
```

## Âm lượng nhạc theo giọng nói, theo cảnh (F-071)
Lệnh `music.auto_volume` tìm đoạn nói rồi tự đặt điểm âm lượng trên nhạc nền, trả lời khi xong (video dài, lần đầu có thể mất khoảng một phút). Không hỏi xác nhận, là một bước hoàn tác, không dùng được trong batch.

```powershell
autocut exec '{\"cmd\":\"music.auto_volume\",\"mode\":\"voice\"}'
autocut exec '{\"cmd\":\"music.auto_volume\",\"mode\":\"scenes\",\"clipIds\":[\"c_4\"],\"userPoints\":\"keep\"}'
```

- `mode`: `voice` = chỉ giảm nhạc khi có giọng; `scenes` = theo loại cảnh. Thiếu `clipIds` = mọi clip nhạc, trừ nhạc thay trong vùng tắt tiếng.
- Mức lấy từ **Cài đặt → Mức nhạc theo cảnh** của app và nhân với âm lượng clip; clip đang khác 100% thì thêm `resetVolume: true`.
- Đã có điểm sửa tay mà không nói rõ thì trả lỗi `user_points_exist`; gọi lại với `userPoints` là `keep` (giữ) hoặc `overwrite` (ghi đè).
- `noSpeech: true` = không thấy đoạn nói nào, nhạc vẫn được đặt mức.
- `unheard` = các clip mất tệp hoặc không đọc được, coi như im lặng: nối lại media rồi chạy lại.
- Sửa video xong thì chạy lại; app không tự áp lại.

Đặt loại cảnh bằng tay (chỉ có tác dụng với `scenes`): `scene.set_kind`, `scene.clear_kind`. Loại cảnh: `speech`, `broll`, `timelapse`, `teaser`, `montage`, `magic`, `film`.

Sửa từng điểm: `clip.volume_kf.add`, `.update`, `.delete`, `.clear`, `.set_enabled`. Mã điểm nằm trong `volumeKeyframes` của clip, đọc bằng `timeline_query` với `detail: "full"`.

```powershell
autocut exec '{\"cmd\":\"scene.set_kind\",\"startSec\":0,\"endSec\":8,\"kind\":\"teaser\"}'
autocut exec '{\"cmd\":\"clip.volume_kf.add\",\"clipId\":\"c_4\",\"timelineSec\":12.5,\"gain\":0.4}'
```
