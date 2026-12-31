# Build bản macOS

> Cập nhật: 2026-12-31 · Một app cho cả Mac chip Apple và chip Intel, macOS 12 trở lên.

## 1. Cần có trên máy Mac

- Xcode (mở một lần để nhận điều khoản), Flutter đúng phiên bản trong `app/pubspec.yaml`.
- `brew install cmake ninja nasm`.
- Trống khoảng 15 GB.

## 2. Lệnh

Chạy ở thư mục gốc của repo:

```bash
bash engine/tools/fetch_asr.sh      # mô hình phụ đề tiếng Việt và thư viện chạy nó, khoảng 160 MB
bash scripts/fetch-ytdlp.sh         # trình tải video từ link, 38 MB
bash scripts/build-macos-app.sh     # FFmpeg, engine, app; cả hai loại chip
```

Lần đầu lâu vì phải build FFmpeg và engine hai lần (mỗi loại chip một lần); các lần sau dùng lại FFmpeg.
Chỉ dùng trên chính máy đó thì build một loại chip cho nhanh: `--archs arm64` (chip Apple) hoặc `--archs x86_64` (Intel).

Kết quả:

- `app/build/macos/Build/Products/Release/autocut.app`
- `dist/Autocut-macOS.zip` để gửi cho máy khác trong team.

Sửa code engine rồi thì xoá `engine/build/macos-dist/` trước khi build lại app, nếu không app vẫn dùng engine cũ.

## 3. Cài

Kéo `autocut.app` vào thư mục Applications. App ký tạm (chưa có tài khoản Apple Developer), nên nếu nhận qua mạng, macOS chặn lần mở đầu:
mở app một lần, vào System Settings → Privacy & Security → **Open Anyway**. App vừa build trên chính máy đó thì mở được ngay.

Mỗi lần build là một chữ ký mới, nên macOS có thể hỏi lại quyền micro.

## 4. Trong app có gì

| Chỗ | Nội dung |
|---|---|
| `Contents/Frameworks/autocut_engine.framework` | Engine; trong `Resources/` có font, mô hình phụ đề (`asr/`), giấy phép FFmpeg |
| `Contents/Frameworks/libav*.dylib`, `libsw*.dylib` | FFmpeg 9.1 bản LGPL |
| `Contents/Resources/cli/autocut` | Công cụ dòng lệnh và máy chủ MCP cho trợ lý AI |
| `Contents/Resources/tools/yt-dlp_macos` | Trình tải video |

`scripts/smoke-macos.sh` mở app đã đóng gói, tạo dự án, nhập clip, phát, xuất và nhận dạng giọng nói qua kênh điều khiển. Script chỉ chạy trên máy chưa từng dùng Autocut, để không đụng dữ liệu thật; CI chạy nó mỗi lần push (máy Intel của CI bỏ phần xem trước và xuất vì GPU ảo bị treo).

Dữ liệu của app: `~/Library/Application Support/com.autocut.internal.autocut/Autocut`.
