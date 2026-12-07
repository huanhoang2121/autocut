# ADR-008: Waveform đa mức (F-005) và tìm biên từ theo năng lượng âm (F-054)

- Trạng thái: **Đề xuất** (thuật toán thuần DSP, rủi ro thấp; ngưỡng hiệu chỉnh trên bộ mẫu Q-14)
- Ngày: 2026-12-04 · Người viết: Dev BE
- Liên quan: F-005 (sóng âm), F-051, F-054, F-053 (tinh chỉnh mép), F-037 (khoảng lặng), design-system §2.2–2.3, §12

## Bối cảnh
- F-005: zoom tối đa ≤ 5 ms/cột (thiết kế chọn 16 px/khung desktop ≈ 2 ms/px ở 30 fps); khoảng lặng 50 ms (≤ −40 dBFS giữa hai từ −20…−6 dBFS) phải nhìn thấy; tính lại theo zoom ≤ 500 ms; 10 phút ≤ 10 s desktop / ≤ 20 s mobile; nguồn 4 giờ: phần đang nhìn ≤ 3 s, phần còn lại ở nền; lưu lại để không tạo lại; 200 clip vẫn ≥ 30 fps UI.
- Design-system §12: FE vẽ bằng `CustomPainter` theo **dữ liệu đỉnh từ engine**.
- F-054: click → vùng trong ≤ 300 ms; quy tắc biên: khoảng lặng (thấp hơn đỉnh ≥ 15 dB, kéo dài ≥ 40 ms) → điểm trũng (sâu ≥ 6 dB) → ước lượng 400 ms; đệm 20 ms; 80 ms–1,5 s; độ chính xác ±50 ms (90%) / ±80 ms (70%).

## Phần 1 — Waveform đa mức

### Phương án
| | A. Engine trả ảnh waveform đã vẽ (bitmap) | B. Engine trả mảng đỉnh theo mức (pyramid), FE vẽ | C. FE tự decode audio |
|---|---|---|---|
| Phản ánh âm lượng/tắt tiếng/vùng (F-005) | Phải vẽ lại ở engine mỗi lần đổi | FE nhân hệ số, tô vùng ngay — rẻ | — |
| Khớp design-system (FE vẽ CustomPainter) | Không | **Có** | — |
| Bộ nhớ | Lớn | Nhỏ | — |
| Vi phạm ranh giới (FE gọi FFmpeg) | | | **Có** → loại |

### Quyết định
**B. Pyramid đỉnh theo ô (tile)**, tính và lưu bởi engine:

- **Tín hiệu nguồn**: decode audio của luồng đầu tiên (F-002) → trộn về mono (tổng các kênh / số kênh, F-005 "gộp 1 sóng âm"; F-054 "tổng hai kênh") → 48 kHz.
- **Mức 0**: 1 bucket = **64 mẫu @48 kHz ≈ 1,33 ms** (mịn hơn yêu cầu 2 ms/px). Mỗi bucket lưu:
  - `peak`: `uint16` = round(max|x| × 65535) — dùng để vẽ (design: vẽ đối xứng quanh trục giữa → chỉ cần |x| đỉnh).
  - `rms`: `uint16` — dùng cho phát hiện khoảng lặng F-037 và chỉ báo năng lượng mà không decode lại.
- **Mức k** (k = 1…7): gộp 4 bucket mức k−1 (`peak = max`, `rms = sqrt(mean(rms²))`) → 1,33 ms, 5,3 ms, 21 ms, 85 ms, 341 ms, 1,4 s, 5,5 s, 22 s mỗi bucket. FE chọn mức có bucket ≤ thời lượng/px gần nhất, rồi lấy max trong px.
- **Dung lượng** (tính toán, không phải đo): mức 0 = 48 000 × 3600 / 64 ≈ 2,7 triệu bucket/giờ × 4 byte ≈ 10,8 MB/giờ; cả pyramid ≈ +33% → ~14,4 MB/giờ, nguồn 4 giờ ~58 MB. Chấp nhận được cho cache; mobile có thể bỏ `rms` ở mức 0 nếu cần.
- **Ô (tile)**: mỗi tile = 8192 bucket ở một mức (mức 0 ≈ 10,9 s). File `waveform.acwf` = header (phiên bản, tần số, số bucket, bảng tile + bitmap tile đã xong) + dữ liệu. Ghi tile xong mới đánh dấu hợp lệ → tạo dở/huỷ giữa chừng vẫn dùng được phần đã có.
- **Ưu tiên**: `ac_waveform_prioritize(start, end)` (vùng đang nhìn) → tile đó đi trước (F-005: 4 giờ, phần đang nhìn ≤ 3 s). Tạo vùng nhìn thấy cần seek + decode cục bộ; phần còn lại quét tuần tự (đọc file một lượt, chỉ decode audio, bỏ gói video — chi phí chủ yếu là I/O đọc file).
- **Không phụ thuộc chỉnh sửa**: dữ liệu là của **media nguồn**; FE tự áp âm lượng clip (nhân hệ số), tắt tiếng clip, trim (chỉ vẽ phần dùng), tốc độ (co giãn trục thời gian), vùng tắt tiếng (vẽ "sau xử lý"). Với phạm vi "Chỉ giọng", engine cung cấp thêm waveform của **stem không-giọng** cho đoạn đã tách (`ac_waveform_open` với tham số stem — M2/M3) để FE vẽ "nhạc/game còn lại" (design-system §2.3).
- **Đọc từ FE**: `ac_waveform_read(level, first, count, uint16* peaks_out, uint8* ready_out)` vào buffer FE cấp phát (không cấp phát qua FFI mỗi khung); hàm leaf, chỉ đọc bộ nhớ map sẵn.

## Phần 2 — Tìm biên từ theo năng lượng (F-054)

### Thuật toán đề xuất (hàm thuần `analysis::FindWordBounds`)
Đầu vào: mẫu mono 48 kHz của đoạn [click − 1,0 s, click + 1,0 s] (cắt theo mép phần đang dùng của clip), tham số (ngưỡng, đệm). Nếu có stem giọng đã tách cho đoạn này → dùng stem giọng (F-054 cho phép, chính xác hơn khi nền ồn).

1. **Lọc băng thoại**: band-pass 100 Hz–4 kHz (biquad bậc 2 × 2) để giảm ảnh hưởng bass nhạc/tiếng nổ game.
2. **Đường bao năng lượng**: cửa sổ 10 ms, bước 2,5 ms → `E[n]` (dB, sàn −90 dB); làm mượt median 3 + trung bình trượt 15 ms.
3. **Kiểm tra "không có tiếng"** (F-054 mục 6): nếu max E trong ±50 ms quanh click thấp hơn đỉnh của toàn khoảng tìm kiếm ≥ 15 dB, hoặc toàn khoảng < −50 dBFS → trả `NO_SPEECH`.
4. **Đỉnh của từ**: đỉnh cục bộ lớn nhất trong ±60 ms quanh click (leo dốc từ click tới đỉnh gần nhất).
5. **Mỗi bên** (trái, phải), đi từ đỉnh ra ngoài:
   - **Khoảng lặng**: điểm đầu tiên mà E < đỉnh − 15 dB và duy trì ≥ 40 ms → biên = điểm đó (mép trong của khoảng lặng).
   - Nếu không có: **điểm trũng** gần nhất có độ sâu ≥ 6 dB so với min(đỉnh hai bên của nó) → biên = đáy trũng.
   - Nếu không có: đánh dấu bên đó "ước lượng".
6. Nếu cả hai bên đều "ước lượng" → vùng 400 ms căn giữa click, cờ `ESTIMATED`.
7. **Đệm** 20 ms mỗi bên (0–100 ms); **kẹp** độ dài 80 ms–1,5 s (vượt → giữ 1,5 s quanh click, cờ `ESTIMATED`); kẹp theo mép clip.
8. **Mở rộng trái/phải** (F-054 mục 5): chạy lại bước 5 bắt đầu từ biên hiện tại sang âm tiết kế bên (đỉnh tiếp theo).
9. Trả `{start, end, flags, n_syllables=1, confidence}` ở **thời gian nguồn** (F-054: tốc độ ≠ 1x tính theo âm nguồn).

Cùng hàm dùng để **tinh chỉnh mép** từ mốc của ASR (F-053 mục 7, ADR-004): tìm biên năng lượng gần nhất trong ±80 ms quanh mốc ASR.

Phát hiện khoảng lặng cho F-037 (M3) dùng `rms` mức 0 của waveform (không decode lại) với ngưỡng tương đối so với mức nói trung bình của clip.

### Hiệu năng
- Decode ~2 s audio quanh điểm click (seek + decode AAC/MP3/PCM) + DSP trên ~96 000 mẫu: dự kiến nằm trong ngân sách 300 ms trên cả máy yếu, nhưng **seek trong file video dài** (chỉ mục, GOP) có thể chi phối → cache audio PCM gần playhead (ring buffer vài chục giây quanh vùng đang xem) để click không cần seek file. Đo trong M2.
- Chạy như **tác vụ ưu tiên "tương tác"** (không chặn UI), kết quả qua sự kiện.

### Kiểm thử
Unit test với tín hiệu tổng hợp (sin điều biên tạo "âm tiết" có/không khoảng lặng, thêm nhiễu −10 dB), kiểm các trường hợp: khoảng lặng rõ, nói liền, không tiếng, mép clip, clipping liên tục. Đo độ chính xác thật trên bộ mẫu Q-14 có mốc tay (F-054 mục 4); ghi giá trị ngưỡng cuối cùng vào ADR này.

## Hệ quả / rủi ro
| Rủi ro | Giảm thiểu |
|---|---|
| Nền nhạc/game to hơn giọng → biên sai | Dùng stem giọng nếu có; không đặt chỉ tiêu cho nền mạnh (F-054 mục 4) |
| Waveform của nguồn 4 giờ ghi cache lớn trên mobile | Bỏ `rms` mức 0 trên mobile, LRU |
| FE đọc waveform cho 200 clip mỗi khung | Đọc theo tile + cache phía Dart; hàm leaf |

## Việc cần spike
Không cần spike riêng; đo thời gian tạo waveform (10 phút, 4 giờ) trong S1 và đo F-054 khi làm M2.
