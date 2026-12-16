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
