# Media mẫu cho test BE-2

Tự tạo (không có nội dung bên thứ ba), bằng FFmpeg LGPL 9.1 (`C:\dev\ffmpeg\9.1\lgpl\bin`):

| File | Cách tạo |
|---|---|
| `h264_aac_320x180_2s.mp4` | Hình mẫu từ `out_h264hw.mp4` (test pattern DevOps) + sóng sin; `-t 2 -vf scale=320:180 -c:v h264_mf -b:v 300k -g 15 -c:a aac -b:a 64k` → 60 khung 30 fps, keyframe 0/0.5/1.0/1.5 s, moov ở cuối file |
| `h264_rot90_1s.mp4` | 1 s đầu của file trên, `-display_rotation 90 -an -c copy` (probe `rotation` = 270) |
| `tone_pcm_1s.wav` | Sóng sin 440/660 Hz stereo 48 kHz, `-c:a pcm_s16le -t 1` |
| `tone_flac_1s.mka` | Như trên, `-c:a flac -f matroska -t 1` |
| `still_64x48.png` | Ảnh RGB 64x48 sinh bằng Python (zlib) |
| `tone_mono_m12dbfs_2s.wav` | Sóng sin 1 kHz **mono** 48 kHz, đỉnh −12 dBFS (biên độ 0,2512), PCM s16, 2 s, layout không khai báo — sinh bằng Python (`wave`); test BUG-001 (upmix mono → stereo giữ 0 dB) |
| `h264_bframes_2s.mp4` | `testsrc2` 320x180 30 fps + sóng sin 440 Hz, GOP mở 20 khung, 3 B-frame, B-pyramid; tiếng AAC. Test gói "Chỉ đoạn được dùng" (F-073) |
| `hevc_opengop_2s.mp4` | Như trên nhưng HEVC, GOP mở 20 khung, 4 B-frame |

Hai file cuối tạo bằng một bản FFmpeg đầy đủ có x264/x265 cài sẵn trên máy phát triển, vì bản LGPL của dự án không mã hoá được B-frame và GOP mở. Chỉ dùng làm dữ liệu test; app không kèm và không liên kết x264/x265.

```
IN="-f lavfi -i testsrc2=s=320x180:r=30:d=2 -f lavfi -i sine=440:r=48000:d=2"
ffmpeg $IN -vf format=yuv420p -c:v libx264 -preset slow -crf 30 -x264-params "keyint=20:min-keyint=20:scenecut=0:bframes=3:b-pyramid=normal:open-gop=1" -c:a aac -b:a 48k h264_bframes_2s.mp4
ffmpeg $IN -vf format=yuv420p -c:v libx265 -preset medium -crf 32 -x265-params "keyint=20:min-keyint=20:scenecut=0:bframes=4:open-gop=1" -c:a aac -b:a 48k -tag:v hvc1 hevc_opengop_2s.mp4
```
