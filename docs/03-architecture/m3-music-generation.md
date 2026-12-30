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
Tìm lần lượt: `AUTOCUT_ACESTEP` (khi phát triển) → `<app>/tools/acestep` → `<dữ liệu app>/acestep`; mô hình ở thư mục con `models`. Chương trình và mô hình có thể nằm ở hai nơi khác nhau. `scripts/build-acestep.ps1` build đúng commit đã ghim; thêm `-Models` để tải mô hình (3,3 GB, kiểm SHA-256). Bản build Windows của app tự chép chương trình, **không** chép mô hình.

## YuE2 (Mac)
Chưa nối vào app. Chủ dự án đã chạy được trên Mac bằng script sửa riêng ở một phiên khác; cần script đó và số đo rồi mới viết lớp `Yue2`. Bản gốc yêu cầu Linux và card NVIDIA 24 GB. Mô hình không được đóng gói trong app (Q-F081-1).

## Chưa làm
- Dùng card đồ hoạ (Vulkan trên Windows, Metal trên Mac): cần thêm bộ công cụ build Vulkan; kỳ vọng giảm thời gian nhiều nhất.
- Build cho macOS, lệnh tạo nhạc cho trợ lý AI (F-075).
