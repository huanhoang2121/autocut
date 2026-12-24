# BUG-001 — Nguồn audio mono bị nhỏ đi 3 dB khi xuất (và khi phát)

| Mục | Nội dung |
|---|---|
| Mức độ | **Minor** (đề xuất nâng Major nếu BA xác nhận "100% = giữ nguyên mức nguồn" áp cho cả nguồn mono — micro talkshow thường thu mono) |
| Tính năng | F-014 Âm thanh clip (AC 1), F-023 Export |
| Test case | TC-F-014-01 (mức tuyệt đối), liên quan TC-F-014-14 (so trộn tham chiếu) |
| Môi trường | Windows 11 26300, i5-1135G7 / Iris Xe, engine `build/windows-msvc-release-ffmpeg` (commit 9d3c550), FFmpeg 9.1 LGPL |
| Ngày | 2026-12-10 |
| Trạng thái | **Đã đóng** 2026-12-24 — sửa ở commit `abaf9be` (2026-12-16) |

## Kiểm lại (2026-12-24)
- Code: `engine/src/audio/audio_reader.cpp` đặt ma trận trộn 1,0 vào cả hai kênh cho nguồn mono (`swr_set_matrix`).
- Test chạy trên bản dựng debug + FFmpeg ngày 2026-12-24, đều pass: `AudioReader.MonoUpmixKeepsTheLevelOnBothChannels` (đường đọc dùng chung cho xem trước và xuất), `ExportTest.MonoSourceKeepsItsLevelOnBothChannels` — nguồn mono đỉnh −12 dBFS, file xuất đo được −12,00 dBFS ở cả hai kênh.
- Chưa đo lại bằng `volumedetect` trên bản Release như lần báo lỗi.

## Bước tái hiện
1. Tạo file sine 1 kHz **mono** 48 kHz (`sine_m20.wav`; volumedetect nguồn: mean −41,1 dBFS, max −38,1 dBFS).
2. Dự án 16:9 30fps: track chính = video không tiếng 5 s; track audio = `sine_m20.wav`, âm lượng 100%.
3. Xuất 1080p (`encoder: system`) → đo `ffmpeg -af volumedetect`.

## Kết quả thực tế
| Âm lượng | mean / max (dBFS) | So với 100% |
|---|---|---|
| 100% | −44,1 / −40,7 | — (**thấp hơn nguồn ≈ 3 dB**) |
| 50% | −50,1 / −46,6 | −6,0 dB ✓ |
| 200% | −38,1 / −34,5 | +6,0 dB ✓ |
| 400% | −32,1 / −28,6 | +12,0 dB ✓ |
| 0% / tắt tiếng | −91 / −91 | im lặng ✓ |

Mức tương đối đúng tuyệt đối; chỉ có mức nền bị hạ ≈ 3 dB với nguồn mono.

## Kết quả mong đợi
Âm lượng 100% giữ nguyên mức nguồn: nguồn mono nên ra stereo hai kênh bằng nhau **ở cùng mức** (−38,1 dBFS đỉnh mỗi kênh), giống cách các app dựng phổ biến xử lý mono.

## Nguyên nhân nghi ngờ (cho Dev BE)
`engine/src/audio/audio_reader.cpp` dùng `swr_alloc_set_opts2` mono → stereo với mặc định của libswresample: kênh FC được trộn vào L/R với `center_mix_level` = −3 dB. Có thể đặt ma trận trộn riêng cho mono (1,0 vào cả L và R) hoặc `swr_set_matrix`. Ảnh hưởng cả preview (cùng reader) lẫn export.

## Ghi chú
- Cần BA chốt quy tắc mono → stereo (TC-F-002-28 mới nói 5.1 → stereo).
- Dữ liệu và script tái hiện: scratchpad QA (không đưa vào repo) — có thể viết lại thành test `AudioReader`/`ExportTest` khi Dev sửa.
