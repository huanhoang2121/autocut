# ADR-003: Render GPU cho preview/export đa nền tảng và hiển thị trong Flutter

- Trạng thái: **Đề xuất — cần spike S2 trước khi chốt**
- Ngày: 2026-12-04 · Người viết: Dev BE
- Liên quan: overview.md §3.4–3.5, ADR-002 (HW decode), engine-api.md §5, spike S2

## Bối cảnh
- NFR-02/F-007/F-064: 1080p30, ≤ 3 lớp video (gồm lớp vùng F-064 có bo góc/viền) + nền mờ + ≤ 5 text, rớt ≤ 5% trên cả 4 thiết bị tham chiếu (yếu nhất: Iris Xe của i5-1135G7, GPU của Galaxy S20 FE — **đã xác nhận bản Exynos 990, GPU Mali-G77 MP11** (2026-12-04)).
- Đặc điểm Exynos 990 / Mali-G77 MP11 cần tính đến (ghi chú kỹ thuật, kiểm chứng trong S2):
  - GPU kiến trúc **tile-based (TBDR)**: chi phí chính là băng thông bộ nhớ khi load/store render target giữa các pass → mỗi pass phải `glInvalidateFramebuffer`/clear thay vì load, tránh đọc ngược khung, gộp pass khi có thể, blur ở 1/4 độ phân giải (đã có).
  - Hỗ trợ OpenGL ES 3.2 và Vulkan 1.1 (phiên bản driver theo bản cập nhật One UI — kiểm trên máy team). Flutter Impeller trên Android dùng Vulkan nếu driver đạt yêu cầu, ngược lại về GLES; engine vẽ qua `Surface` nên không phụ thuộc Flutter chọn backend nào.
  - Exynos 990 được biết là **nóng và giảm xung khi tải kéo dài** → chỉ tiêu preview phải đo cả sau 10 phút phát liên tục, không chỉ 60 s đầu.
  - Giải mã phần cứng qua bộ Samsung MFC (MediaCodec); nhập khung bằng `AHardwareBuffer` → `EGLImage` → `GL_TEXTURE_EXTERNAL_OES` — hành vi OES/EGLImage của driver Mali phải kiểm (màu, xoay, đồng bộ fence).
- Kéo/scale trên preview ≥ 30 fps (F-013, F-064); preview khớp export (F-007 mục 6) → cùng mã render cho cả hai.
- Đầu vào từ decoder phần cứng có dạng riêng từng nền tảng (ADR-002 §2); muốn zero-copy thì phần nhập khung phải dùng API gốc.
- Flutter hiển thị nội dung native qua **Texture widget** (`TextureRegistry`): mỗi nền tảng có cơ chế riêng:
  - Android: `TextureRegistry.SurfaceProducer` (Flutter ≥ 3.22; hoạt động với cả Impeller Vulkan và Skia GL) → app nhận `Surface` để vẽ vào (đẩy — push).
  - iOS/macOS: giao thức `FlutterTexture`, Flutter gọi `copyPixelBuffer` lấy `CVPixelBuffer` (kéo — pull); IOSurface-backed → không sao chép.
  - Windows: `FlutterDesktopGpuSurfaceDescriptor` kiểu `kFlutterDesktopGpuSurfaceTypeDxgiSharedHandle` (D3D11 shared handle; Flutter Windows chạy ANGLE trên D3D11) hoặc kiểu pixel buffer (CPU) dự phòng.

## Phương án

| Tiêu chí | A. OpenGL ES 3 mọi nơi (ANGLE trên Windows/macOS/iOS) | B. API gốc từng nền tảng: Metal (Apple) / D3D11 (Windows) / GLES 3 (Android), qua lớp trừu tượng mỏng | C. Vulkan + MoltenVK (Apple) + Vulkan Windows | D. Thư viện trừu tượng lớn (bgfx, Diligent, Dawn/wgpu-native WebGPU) |
|---|---|---|---|---|
| Zero-copy HW decode | Windows: cần `EGL_ANGLE_d3d_texture_client_buffer`; Apple: `EGL_ANGLE_iosurface_client_buffer` — được nhưng phức tạp | Tự nhiên: D3D11 NV12 tex, CVMetalTextureCache, EGLImage/OES | Windows: interop D3D11↔Vulkan (external memory) phức tạp; Apple qua MoltenVK + IOSurface | Tuỳ thư viện; thường phải vá để nhập texture ngoài |
| Xuất ra texture Flutter | Windows thuận (ANGLE cùng D3D11); Apple phải đi qua IOSurface | Thuận trên cả 3 | Windows/Apple phải chuyển đổi | Tuỳ |
| Số backend phải duy trì | 1 (+ ANGLE ~ vài MB mỗi nền tảng) | 3 backend mỏng | 1 (+ MoltenVK) | 0 tự viết, nhưng phụ thuộc lớn |
| Tương lai trên Apple | GL đã deprecated trên Apple (vẫn chạy qua ANGLE-Metal) | Metal là gốc | MoltenVK là lớp dịch | |
| Android 9 máy yếu | GLES 3.0 phổ biến | GLES 3.0 phổ biến | Vulkan 1.0/1.1 driver Android 9 có lỗi vặt tuỳ máy | |
| Kích thước/độ phức tạp build | Cao (ANGLE) | Thấp | Trung bình | Trung bình–cao |
| Shader | GLSL ES | Viết 1 lần, biên dịch chéo (SPIR-V → MSL/HLSL/GLSL ES) | GLSL → SPIR-V | Ngôn ngữ riêng (bgfx shaderc, WGSL) |

Ứng viên cài đặt cho phương án B:
- **sokol_gfx** (zlib, một header C): đúng 3 backend Metal / D3D11 / GLES3, hỗ trợ bọc texture native có sẵn (Metal texture, D3D11 texture, GL texture id) và có `sokol-shdc` biên dịch chéo shader → rất khớp. Giới hạn cần kiểm: `GL_TEXTURE_EXTERNAL_OES` (Android) có lẽ không hỗ trợ sẵn — **cần kiểm chứng**; nếu không, thêm một pass chuyển đổi YUV→RGBA viết bằng GLES thuần ngoài sokol.
- Tự viết lớp `gfx` tối thiểu (~2–3k dòng/backend) nếu sokol vướng.

## Quyết định đề xuất
**Phương án B**: lớp `gfx` mỏng nội bộ với 3 backend **Metal (macOS+iOS), D3D11 (Windows), OpenGL ES 3.0 (Android)**; ứng viên cài đặt đầu tiên là **sokol_gfx + sokol-shdc**, quyết định giữ/thay sau spike S2. Vulkan trên Android để sau MVP (chỉ xét nếu GLES không đạt NFR-02 trên S20 FE Exynos/Mali-G77; driver Vulkan Mali trên Android 9–13 có lỗi vặt tuỳ bản → GLES 3 vẫn là đường chính).

Kiến trúc render:

```mermaid
flowchart LR
  subgraph IN["platform/interop (API gốc)"]
    W["Win: ID3D11Texture2D NV12<br/>→ SRV 2 plane"]
    A["Apple: CVPixelBuffer<br/>→ CVMetalTexture Y + CbCr"]
    D["Android: AHardwareBuffer/SurfaceTexture<br/>→ EGLImage → OES"]
    S["SW: AVFrame → upload"]
  end
  IN --> CONV["Pass 1: YUV→RGB tuyến tính<br/>(ma trận BT.601/709 + full/limited range,<br/>xoay theo metadata)"]
  CONV --> COMP["Pass 2: compositor<br/>crop/lật/scale/xoay/vị trí (F-013)<br/>lớp vùng + bo góc + viền (F-064)<br/>nền màu/mờ (F-004)"]
  COMP --> TXT["Pass 3: text/phụ đề<br/>(atlas glyph HarfBuzz/FreeType)"]
  TXT --> OUTP["Output"]
  OUTP --> PV["Preview: texture Flutter<br/>(IOSurface / DXGI shared / Surface)"]
  OUTP --> EX["Export: encoder HW<br/>(CVPixelBuffer / D3D11 → MF / input Surface)"]
```

- Màu: làm việc trong không gian sRGB/BT.709 8-bit cho MVP (SDR). HDR 10-bit → tone-map về SDR chờ Q-F002-2.
- Nền mờ (F-004/F-064): blur 2 pass tách (Kawase/Gaussian) trên ảnh thu nhỏ 1/4 → rẻ.
- Bo góc, viền: SDF hình chữ nhật bo góc trong fragment shader (khử răng cưa).
- Text: HarfBuzz shaping + FreeType raster → atlas; cache theo (font, cỡ, glyph); viền/bóng bằng SDF hoặc raster nhiều lớp (F-015).
- Kích thước preview: render ở độ phân giải **ô preview thực** (không phải 1080p) khi phát; khi dừng có thể render đủ độ nét; hạ 1/2, 1/4 khi tụt khung.

### Hiển thị trong Flutter (plugin `autocut_native`, Dev FE sở hữu)

| Nền tảng | Cách gắn | API engine dùng |
|---|---|---|
| Android | Plugin tạo `SurfaceProducer`, lấy `Surface` → JNI `ANativeWindow_fromSurface` → `ac_preview_set_output(ANDROID_NATIVE_WINDOW)`; engine tạo EGL window surface và `eglSwapBuffers` mỗi khung; xử lý callback surface bị huỷ/tạo lại (app vào nền) | push |
| iOS/macOS | Plugin cài `FlutterTexture`; `copyPixelBuffer` gọi `ac_preview_acquire_frame` (trả `CVPixelBufferRef` đã retain); engine báo khung mới qua frame callback native → plugin gọi `textureFrameAvailable` | pull |
| Windows | Plugin đăng ký `FlutterDesktopGpuSurfaceDescriptor` (DXGI shared handle); callback lấy descriptor gọi `ac_preview_acquire_frame` (trả `HANDLE` + kích thước); engine tạo texture `D3D11_RESOURCE_MISC_SHARED` (hoặc keyed mutex) trên **adapter giống Flutter** | pull |
| Dự phòng mọi nền tảng | `ac_preview_read_pixels` (RGBA CPU) → Flutter pixel buffer texture | chậm, chỉ dùng khi interop lỗi |

Engine dùng bộ vòng **3 texture đầu ra** (triple buffering) để render không chờ Flutter đọc xong.

## Hệ quả
- Phải viết/duy trì 3 backend + 3 module interop; bù lại zero-copy và không phụ thuộc ANGLE.
- Shader viết một lần (GLSL kiểu Vulkan cho sokol-shdc) → sinh MSL/HLSL/GLSL ES lúc build.
- Export dùng đúng render graph → khớp preview (sai lệch chỉ do nén).
- Plugin native trong `app/` cần Dev FE làm cùng Dev BE trong S2.

## Rủi ro
| Rủi ro | Giảm thiểu |
|---|---|
| Đồng bộ GPU giữa engine và Flutter (Windows shared texture, Android surface) gây xé hình/nháy | Keyed mutex hoặc fence; triple buffering; kiểm trên Iris Xe |
| Windows nhiều GPU (laptop lai): engine và Flutter khác adapter → shared handle lỗi | Lấy LUID adapter của Flutter (qua plugin) và tạo device trên đúng adapter |
| Android: hành vi OES/EGLImage của driver Mali-G77 (S20 FE Exynos 990) khác Adreno; SurfaceProducer bị huỷ khi vào nền | Xử lý vòng đời surface; test trên S20 FE Exynos; nếu team có thêm máy Adreno thì test chéo |
| Exynos 990 giảm xung do nhiệt khi preview/export kéo dài → rớt khung sau vài phút | Đo 10 phút liên tục; tự hạ độ phân giải render (đã có); theo dõi `PowerManager` thermal status để hạ chất lượng sớm |
| Mali TBDR: pass thừa / load-store render target làm tốn băng thông | Invalidate/clear mỗi pass, gộp pass YUV→RGB + compositor khi có thể; đo bằng công cụ profiler của Arm (Streamline/Mali GPU counters) |
| sokol_gfx không hỗ trợ một tính năng (OES, texture array D3D11 NV12) | Pass nhập khung viết bằng API gốc ngoài sokol; hoặc tự viết `gfx` |
| GPU tích hợp Iris Xe chậm hơn kỳ vọng ở 1440p60 3 lớp (F-064 mục 9) | Giảm độ phân giải preview động; proxy |

## Việc cần spike (S2)
1. Ứng dụng Flutter tối thiểu + plugin hiển thị texture do engine render trên 4 nền tảng (đúng phiên bản Flutter sẽ dùng).
2. Video 1080p30 HW decode → 3 lớp (1 nguồn F-064 + 2 overlay) + nền mờ + 5 text → đo khung rớt 60 s trên 4 máy tham chiếu; riêng S20 FE Exynos thêm phép đo **10 phút liên tục** (giảm xung nhiệt).
3. Độ trễ scrub (khung gần nhất / khung chính xác).
4. Đánh giá sokol_gfx với OES/NV12; quyết định sokol hay tự viết.

## Kết quả spike S2 — phía Windows (BE-6, 2026-12-10)

- **Backend Windows viết thẳng bằng D3D11, không dùng sokol_gfx.** Lý do: các phần khó đều là việc riêng của D3D11 — device trên đúng adapter (LUID của Flutter), texture mảng NV12/P010 của D3D11VA (zero-copy bằng `CopySubresourceRegion` sang texture đọc được trên **cùng device**), handle chia sẻ kiểu cũ cho ANGLE, event query để chờ GPU. Phần compositor còn lại rất nhỏ (1 vertex + 1 pixel shader HLSL biên dịch lúc chạy bằng `d3dcompiler_47.dll` của Windows, quad không cần vertex buffer). Toán bố cục (fit/fill/crop/xoay/lật/xoay luồng) và chọn lớp theo thời gian nằm ở `render/layout` — thuần C++, dùng chung cho Metal/GLES sau này. Quyết định sokol cho Metal/GLES để lại tới spike Apple.
- **Interop Flutter Windows:** `GpuSurfaceTexture` loại `kFlutterDesktopGpuSurfaceTypeDxgiSharedHandle`, kiểu kéo (pull), vòng 3 texture BGRA8 `MISC_SHARED`; đã kiểm bằng test mở handle trên device thứ hai (thay cho ANGLE) và so từng pixel (khớp 100%). Đồng bộ: engine chờ GPU xong trước khi công bố khung, khung host đang giữ không bị ghi đè → không cần keyed mutex. Chưa chạy trong app Flutter thật (chờ plugin FE-3).
- **Số đo** (i5-1135G7/Iris Xe, 1080p → 1920×1080): H.264 HW zero-copy 246 khung/s (p95 3,6 ms), HEVC HW 194 khung/s (p95 16,5 ms); seek ngẫu nhiên HW ≈ 45 ms, SW 250–500 ms → preview dùng HW mặc định; thumbnail khổ nhỏ vẫn SW (BE-5).
- Còn mở: renderer chữ (F-015), lớp "media offline", tự dựng lại khi tài liệu đổi và playback (BE-7), proxy cho 4K/60.
