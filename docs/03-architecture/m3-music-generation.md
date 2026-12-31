# M3 — Tạo nhạc nền từ mô tả (F-081)

> 2026-12-30 · Yêu cầu: `docs/01-requirements/features/F-081-tao-nhac-tu-mo-ta.md`

## Cách chạy
- App gọi bộ tạo nhạc như **tiến trình riêng** (giống yt-dlp, ADR-007): dừng là trả hết bộ nhớ, bộ tạo nhạc hỏng không kéo app theo. Engine C++ không đổi.
- `MusicGenerator` (`app/lib/features/music_gen/data/music_generator.dart`) là ranh giới: `check()` cho biết máy có chạy được không, `generate()` trả file âm thanh. Mỗi mô hình là một lớp.
- `MusicGenController` thuộc cả app (đóng cửa sổ không dừng), mỗi lúc một bài. File WAV xong đi qua `ac_audio_extract` có sẵn để thành AAC và có vân tay, rồi vào Nhạc của tôi với `origin: made`.

## ACE-Step 1.5 (Windows; Mac dùng cùng mã)
`acestep.cpp` là bản C++/ggml, không cần Python. Hai chương trình chạy nối nhau trong `<dữ liệu app>/music-gen/<lần>`:

1. `ace-lm` soạn khung bài (5 mã cho mỗi giây nhạc).
2. `ace-synth` tạo âm thanh (8 bước), rồi giải mã thành WAV 48 kHz stereo.

Điều rút ra khi đo:
- **`--max-seq` phải vừa đủ** (`5 × số giây + 700`). Mặc định 8192 làm bước soạn chậm gần 3 lần.
- Điền sẵn nhịp, giọng, loại nhịp thì bộ soạn không phải tự nghĩ ra (bớt khoảng 40 giây).
- **Không hiểu tiếng Việt:** mô tả "nhạc vlog du lịch biển vui tươi, có guitar và tiếng sóng" bị nhận thành ngôn ngữ khác và ra "neo-soul, funk". Vì vậy có bảng từ Việt → Anh trong `music_request.dart`.
- `lyrics: "[Instrumental]"` là câu mô hình được dạy cho nhạc không lời.
- Build phải bật `GGML_LLAMAFILE`: bước giải mã nhanh hơn khoảng 1,6 lần.
- Độ dài ra lệch nhẹ: xin 30 giây được 29,6 giây.

- **Bước giải mã chia khối 512** (`--vae-chunk`): mặc định 1024 cần hơn 5 GB; khối 256 cần 1,4 GB nhưng tính lại phần chồng nhau nên chậm gấp đôi. Âm thanh giống bản không chia (lệch −69 dB).

### Card đồ hoạ (Vulkan)
Chương trình tự chọn card nếu có `ggml-vulkan.dll` và driver Vulkan. Nếu một bước lỗi khi đang dùng card, app chạy lại bước đó bằng `--device CPU` và dùng bộ xử lý tới khi tắt app.

Đo trên Iris Xe (card liền của i5-1135G7), RAM 16 GB:

| Bước | Bài 30 giây | Bài 3 phút (khối 256) |
|---|---|---|
| Soạn khung | 15 giây | 55 giây |
| Tạo âm thanh, 8 bước | 21–30 giây | 196 giây |
| Giải mã | 24 giây (khối 256: 48 giây) | 226 giây |
| Bộ nhớ cao nhất | 2,0 GB (khối 256: 1,4 GB) | 1,5 GB |
| Cả quá trình, gọi qua `AceStep` của app | **76 giây** (chỉ bộ xử lý: 310 giây) | 497 giây (chạy bằng lệnh) |

Âm thanh từ card gần giống từ bộ xử lý (cùng hạt giống: cùng độ to −13,3 LUFS).

### Số đo — i5-1135G7, RAM 16 GB, chỉ bộ xử lý, bài 30 giây
Máy đang chạy việc khác và tự giảm xung còn khoảng 45–65% lúc đo, nên máy rảnh có thể nhanh hơn.

| Bước | Thời gian |
|---|---|
| Soạn khung | 44 giây |
| Tạo âm thanh, 8 bước | 117 giây |
| Giải mã | 155 giây (chưa bật LLAMAFILE: 247 giây) |
| Cả `ace-synth`, gồm nạp mô hình | 305 giây |
| Bộ nhớ cao nhất | 2,6 GB |
| **Cả quá trình trong app** (kiểu Lo-fi, gồm lưu vào Nhạc của tôi) | **310 giây**, tức hơn 10 giây cho mỗi giây nhạc |

App nhớ tốc độ của lần chạy gần nhất để ước tính cho lần sau.

### Nơi đặt file
Tìm lần lượt: `AUTOCUT_ACESTEP` (khi phát triển) → `<app>/tools/acestep` → `<dữ liệu app>/acestep`; mô hình ở thư mục con `models`. Chương trình và mô hình có thể nằm ở hai nơi khác nhau. `scripts/build-acestep.ps1` build đúng commit đã ghim; phần Vulkan cần Vulkan SDK 1.4 (không có thì chỉ build bản dùng bộ xử lý và cảnh báo); thêm `-Models` để tải mô hình (3,3 GB, kiểm SHA-256). Bản build Windows của app tự chép chương trình, **không** chép mô hình.

## YuE2 (Mac)
Lớp `Yue2` (`data/yue2.dart`). App ưu tiên YuE2 trên Mac nếu đã cài, không thì dùng ACE-Step. **Chưa chạy thử từ app trên Mac**; mới test bằng chương trình giả.

- **Cài:** repo YuE commit `1116bea`, Python 3.12, torch 2.14.1, `yue2-infer` 0.1.6, mô hình YuE2-3B và YuE2-Vae trong `models/`. Script gốc chỉ nhận card NVIDIA nên cần bản sửa `work/instrumental_mac.py` (bỏ kiểm tra CUDA, `memory_budget_gib=12`, mặc định `mps`).
- **Nối vào app:** đặt repo, hoặc liên kết tới nó, tại `<dữ liệu app>/yue2` (khi phát triển: `AUTOCUT_YUE2`).
- **Điều kiện:** chip Apple, RAM 16 GB.
- **Độ dài không đặt chính xác được.** App viết bản nhạc trước (`--prepare-only`), đọc `nominal_duration_seconds`; lệch quá 1,3 lần thì viết lại, tối đa 3 lần, rồi mới tạo tiếng từ bản gần nhất. Cửa sổ tạo nhạc nói rõ độ dài chỉ gần đúng.
- **Tiến độ** ước tính theo thời gian vì script không báo gì.
- Script không kiểm tra còn sót tiếng hát hay không.
- Mô hình không được đóng gói trong app (Q-F081-1).
- App macOS đã tắt App Sandbox (2026-12-31) để chạy được Python nằm ngoài app. **Còn vướng:** bản macOS của app chưa có engine kèm theo (A1–A3 trong `docs/05-devops/macos-ios-gap.md`), nên chưa thử được cả luồng trên Mac.

Số đo từ phiên chạy trên Mac M4 16 GB:

| | |
|---|---|
| Viết bản nhạc | 40–130 giây mỗi lần |
| Tạo tiếng | 4–6,6 lần độ dài nhạc (69,7 giây nhạc mất 279 giây; 195,9 giây mất 990 giây) |
| Bộ nhớ cao nhất, bài 90,8 giây | 10,1 GB |

## Chưa làm
- Metal trên Mac; card NVIDIA và AMD chưa thử (dùng chung đường Vulkan).
- Build cho macOS, lệnh tạo nhạc cho trợ lý AI (F-075).
