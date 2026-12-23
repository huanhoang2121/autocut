# ADR-012: Kênh điều khiển cho trợ lý AI và script — đọc/sửa timeline khi app đang mở

- Trạng thái: **Đã chấp nhận 2026-12-09** (chủ dự án chốt toàn bộ theo đề xuất, có điều chỉnh — mục 0 và mục 13; CLAUDE.md "Quyết định đã chốt (2026-12-09)") — **đã có code 2026-12-23 (Windows)**, khác bản thiết kế ở mục 15
- Ngày: 2026-12-09 (bản đầu: đề xuất; cùng ngày: chấp nhận + đối chiếu F-075) · Người viết: Dev BE
- Liên quan: **F-075** (`docs/01-requirements/features/F-075-kenh-dieu-khien-cho-tro-ly-ai.md` — mục 14 đối chiếu từng AC), F-006 (undo/redo, giao dịch), F-005/F-008 (lệnh timeline), F-023 (export), F-062, F-074; overview §1 (A1–A4), §3.2, §4.2; ADR-001 (ranh giới FFI, wakeup + poll); `engine-api.md` §4 (luồng, sự kiện), §6 (lệnh, `PROJECT_CHANGED`, giao dịch/undo, autosave), §7.2 và §16 (export, job)
- Tài liệu bên ngoài đã tra (2026-12-09): đặc tả MCP bản **2026-07-28** (bản mới nhất) — trang *Transports*, *stdio*, *Streamable HTTP*; gói `dart_mcp` 0.5.2 trên pub.dev

## 0. Quyết định đã chốt 2026-12-09 (chủ dự án) — đọc trước

| # | Nội dung | Ảnh hưởng tới đề xuất ban đầu |
|---|---|---|
| 1 | Server **trong app Flutter**, IPC cục bộ (named pipe / unix socket) + CLI `autocut` làm cầu nối MCP stdio. **Không mở HTTP** ở bản đầu | Giữ nguyên (mục 3, 4) |
| 2 | Xác nhận trong app khi: **xoá ≥ 10 clip hoặc > 30% thời lượng**, đổi tỉ lệ khung/fps, **mở dự án khác** (và đóng dự án). **Xuất video không cần bấm Cho phép** nếu không ghi đè file (trùng tên → `file_exists`) | Bỏ "mọi `export_start` đều xác nhận" (mục 6.4) |
| 3 | Nhiều bước = **một batch nguyên tử** (1 bước undo). **Không** có giao dịch nhiều lượt và **không** khoá thao tác của người dùng | Bỏ `transaction_begin/commit/rollback` có lease và chế độ "AI đang sửa…" — ghi là phương án bị loại (mục 7.3) |
| 4 | Mốc **M2** | Mục 11 |
| 5 | AI **được đọc** phụ đề/transcript và từ tục đã gắn cờ | Không lọc dữ liệu đọc (mục 5) |
| 6 | Có **`media_import`** ngay đợt đầu, **không cần xác nhận** (chỉ đọc file) | Thêm tool (mục 5), bỏ khỏi mức `confirm` |
| 7 | **AI chỉ undo bước do chính client đó tạo** (`undo_not_owned` nếu không) | Mục 7.2, cần nhãn nguồn (mục 9.2) |
| 8 | Kết nối mới **không cần bấm Cho phép** — token là đủ; có **tuỳ chọn bật** "hỏi khi có kết nối mới" trong Cài đặt (mặc định tắt) | Mục 6.2 |
| 9 | Không làm điều khiển từ máy khác và chế độ không giao diện (headless) ở MVP | Mục 2, 11 |

## 1. Bối cảnh

Chủ dự án (2026-12-09) muốn **trợ lý AI chạy trong terminal (như Claude Code) và script tự viết** truy cập được **app Autocut đang mở**: đọc trạng thái dự án/timeline, ra lệnh sửa, undo/redo, nhìn khung hình preview, xuất và theo dõi tiến độ; **giao diện cập nhật ngay**, **không phải đóng app**. Hiện hai skill của chủ dự án phải đóng app edit khác để ghi thẳng file dự án (F-075 "Bối cảnh").

Hiện trạng liên quan (đã cài đặt BE-1/3/4):
- Engine là nguồn sự thật của tài liệu (A1). Mọi thay đổi đi qua `ac_project_execute` (lệnh JSON §6.3), giao dịch `begin/commit/rollback`, `undo/redo`; mỗi thay đổi phát `AC_EVENT_PROJECT_CHANGED` → FE đọc lại đối tượng đổi và vẽ lại.
- Dự án bị **khoá** bởi tiến trình đang mở (`.lock`) → tiến trình khác **không thể** mở cùng dự án để sửa. Lệnh **phải đi vào chính phiên dự án mà app đang giữ**.
- FE có `EngineApi` (`app/lib/core/engine/engine_api.dart`) và `EditorController` giữ trạng thái thao tác (giao dịch kéo đang mở, vùng chọn, playhead).

## 2. Mục tiêu và ngoài phạm vi

| Mục tiêu | Ngoài phạm vi (MVP) |
|---|---|
| Claude Code (và client MCP khác) điều khiển được app đang mở trên **Windows 10+ và macOS 12+** | iOS, Android; điều khiển từ máy khác |
| Script cục bộ dùng CLI `autocut …` với JSON vào/ra, mã thoát rõ | Chế độ không giao diện (CLI tự dựng/xuất khi app không mở) |
| Lệnh AI đi **cùng đường** thao tác tay → cùng quy tắc nghiệp vụ, cùng mã lỗi, cùng undo, cùng `PROJECT_CHANGED` | Trợ lý AI tích hợp trong app (app không kèm LLM) |
| Mặc định **tắt**, chỉ cục bộ, có token, nhật ký, lệnh nguy hiểm cần xác nhận trong app | Phân quyền chi tiết theo từng lệnh/từng client ngoài 3 mức (mục 6.4) |

## 3. Quyết định 1 — Đặt server ở đâu: **trong app Flutter**

### 3.1 So sánh

| Tiêu chí | **A. Trong app Flutter (Dart)** — gọi `EngineApi` trên cùng `ProjectHandle` đang mở | B. Trong engine C++ — engine mở socket, gọi `ac_project_execute` nội bộ |
|---|---|---|
| Ranh giới FE↔BE "chỉ qua API C" | **Giữ nguyên**: server là một bên dùng `EngineApi` như UI | Engine phải biết "client bên ngoài", xác nhận UI, cửa sổ… → rò logic app vào engine |
| A4 "engine không truy cập mạng" | Giữ | Vi phạm (dù chỉ IPC), thêm mã IPC + bảo mật vào engine |
| Thứ tự với thao tác tay | **Một người ghi duy nhất** (UI isolate), biết `EditorController` đang có giao dịch kéo coalesce | Lệnh AI chen vào giao dịch kéo → **bị gộp vào bước undo của người dùng** hoặc `transaction_active`; không biết hộp thoại đang mở |
| Trạng thái chỉ FE biết (vùng chọn, cửa sổ focus, hộp thoại xác nhận, quy ước tên F-074, cài đặt xuất mặc định) | Có sẵn | Phải đẩy xuống engine |
| UI cập nhật realtime | `PROJECT_CHANGED` như thao tác tay | Như A |
| Sở hữu | Dart, **Dev FE** (Dev BE hỗ trợ registry lệnh) | C++, Dev BE |

### 3.2 Chọn A
1. Giữ ranh giới FE↔BE chỉ qua API C (CLAUDE.md, A2): kênh AI là adapter phía Dart gọi đúng các hàm UI đang gọi. Engine không biết có AI.
2. Một người ghi duy nhất → không có lệnh AI rơi vào giữa giao dịch kéo, không có bước undo lẫn lộn.
3. Realtime không cần cơ chế mới: `execute` → `PROJECT_CHANGED` → đọc đối tượng đổi → vẽ lại.
4. Engine giữ A4.

Engine chỉ cần **bổ sung nhỏ, chỉ thêm** (registry lệnh tự mô tả, nhãn nguồn undo, chụp khung không đụng playhead, xác nhận autosave không ghi trạng thái giữa giao dịch) — mục 9.

## 4. Quyết định 2 — Giao thức và transport

### 4.1 Hiện trạng MCP (tra 2026-12-09)
- Bản mới nhất **2026-07-28** **không trạng thái**: bỏ bắt tay `initialize` và phiên (`Mcp-Session-Id`); metadata (phiên bản giao thức, capabilities) đi trong `_meta` từng request; server **không** gửi request ngược cho client (hỏi người dùng đi qua `InputRequiredResult` — MRTR); thông báo thay đổi lâu dài qua `subscriptions/listen`; client phát hiện thời kỳ bằng `server/discover`.
- Transport chuẩn: **stdio** (client khởi chạy server làm tiến trình con; JSON-RPC mỗi dòng một thông điệp) và **Streamable HTTP** (mỗi thông điệp một POST; bản mới bỏ GET stream). Với HTTP: server **MUST** kiểm `Origin` (chống DNS rebinding, sai → 403), **SHOULD** chỉ bind `127.0.0.1` và có xác thực.
- Đặc tả khuyến nghị transport tuỳ biến trên luồng byte tin cậy (Unix socket…) **dùng lại khung stdio**.
- Client hiện có dùng lẫn bản cũ (`2025-11-25`, có `initialize`) và bản mới → server hỗ trợ **cả hai thời kỳ**.
- `dart_mcp` 0.5.2 (labs.dart.dev, BSD-3): tới thời kỳ `initialize`, chỉ stdio; **chưa** có 2026-07-28.

### 4.2 Kiến trúc: **IPC cục bộ của HĐH + CLI cầu nối stdio** (đã chốt)

```mermaid
flowchart LR
  CC["Claude Code / client MCP"] -- "stdio (tiến trình con)" --> BR["autocut mcp<br/>(CLI cầu nối)"]
  SC["Script / terminal"] -- "autocut status/exec/batch/…" --> CLI["autocut (CLI)"]
  BR -- "named pipe (Win) / unix socket (mac)<br/>JSON-RPC 2.0, mỗi dòng 1 thông điệp" --> SRV
  CLI -- "cùng pipe/socket, cùng tool" --> SRV
  subgraph APP["App Autocut đang mở (Flutter)"]
    SRV["AiControlServer<br/>(isolate I/O: pipe, token, parse, schema)"]
    Q["AiCommandQueue<br/>(UI isolate: chờ khi người dùng thao tác dở,<br/>giới hạn tốc độ, xác nhận UI, nhãn undo 'AI (client)')"]
    EA["EngineApi (FFI)"]
    UI["Timeline / Preview"]
    SRV --> Q --> EA
    EA -- "PROJECT_CHANGED" --> UI
  end
  EA --> ENG["Engine C++"]
```

1. **Trong app: một server JSON-RPC duy nhất nói MCP** trên IPC cục bộ, khung stdio (newline-delimited JSON-RPC 2.0, UTF-8):
   - **Windows**: named pipe `\\.\pipe\autocut-ctl-<hash SID>-<pid>`; DACL chỉ SID người dùng hiện tại; `PIPE_REJECT_REMOTE_CLIENTS` (máy khác không nối được — F-075 AC 4); instance đầu bằng `FILE_FLAG_FIRST_PIPE_INSTANCE`; sau khi nối kiểm `GetNamedPipeClientProcessId` → token tiến trình cùng SID.
   - **macOS**: unix socket `~/Library/Application Support/Autocut/ipc/ctl-<pid>.sock` (thư mục `0700`, socket `0600`); kiểm UID đầu kia bằng `getpeereid`.
   - Không mở cổng TCP nào → trình duyệt/DNS rebinding/máy khác không chạm tới.
2. **Khám phá tiến trình (F-075 AC 8, trường hợp hai tiến trình)**: mỗi tiến trình app ghi `<app_data>/ai-control/instances/<pid>.json` (quyền chỉ người dùng; `{pid, endpoint, appVersion, protocol, projects:[{id,name}], focused}`), xoá khi thoát; CLI bỏ qua file có PID đã chết. Mặc định CLI chọn tiến trình đang mở dự án (nhiều → tiến trình có cửa sổ focus gần nhất); `--project <id|tên>` / `--pid` để chọn rõ; `autocut instances` liệt kê.
3. **CLI `autocut`** (một file thực thi Dart AOT, đóng kèm app):
   - `autocut mcp` — **server MCP stdio** cho Claude Code: proxy byte stdio ⇄ pipe/socket + gửi token; mọi logic giao thức ở app. Cấu hình: `claude mcp add autocut -- "<đường dẫn>/autocut" mcp` (Cài đặt hiện sẵn lệnh và đoạn `.mcp.json` mẫu để sao chép — F-075 AC 9).
   - Lệnh cho script (gọi cùng tool bên dưới, in JSON ra stdout): `status`, `instances`, `get [--range 10.5..30]`, `query …`, `exec '<lệnh JSON>' [--label …] [--expect-revision N]`, `batch <file.json | ->` (nhận stdin), `undo|redo`, `seek <giây>`, `play|pause`, `snapshot --at 12.5[,20,…] -o <thư mục>`, `import <đường dẫn…>`, `export start <settings.json>` / `export status|cancel <id>`, `task status|cancel <id>`, `commands [<tên>]` (liệt kê / mô tả một lệnh — trợ giúp), `bench` (dev).
   - Mã thoát: `0` ok; `2` tham số sai; `3` app không chạy / kênh tắt; `4` sai token / bị chặn; `5` bị từ chối (`denied`/`not_allowed`); `6` bận (`user_busy`/`queue_full`/`rate_limited`, có `retryAfterMs`); `7` `revision_conflict`; `1` lỗi lệnh khác.
   - App chưa mở: `autocut mcp` **vẫn khởi động**, trả `tools/list` từ danh mục app ghi sẵn (`<app_data>/ai-control/catalog.json`; chưa có thì danh sách tối thiểu), gọi tool → `app_not_running` kèm hướng dẫn; tự nối khi app mở.
4. **Phiên bản**: server hỗ trợ MCP **2026-07-28** (chính) và **2025-11-25** (thời kỳ `initialize`). Ngoài ra có **phiên bản giao thức Autocut** `autocutProtocol: "1.x"` (trong `app_status`): bản mới chỉ thêm tool/trường; client yêu cầu bản chính không hỗ trợ → `protocol_version` (F-075 AC 47).
5. **Streamable HTTP trên `127.0.0.1`: không làm ở bản đầu (đã chốt).** Nếu sau này cần: bind `127.0.0.1` (không `0.0.0.0`/`::`), cổng ngẫu nhiên ghi trong file khám phá; kiểm `Host` ∈ {`127.0.0.1:<port>`, `localhost:<port>`}; `Origin` có mặt → 403; `Authorization: Bearer` bắt buộc; không CORS; GET/DELETE → 405; kiểm `MCP-Protocol-Version`/`Mcp-Method`/`Mcp-Name` khớp body.

Lý do: cổng TCP là bề mặt tấn công lớn nhất, client chính (Claude Code) chạy tốt với stdio; và Claude Code phải tự khởi chạy server stdio — không "gắn" vào app đã mở được — nên cần CLI cầu nối.

### 4.3 Thư viện MCP phía Dart
**Tự viết lớp giao thức mỏng** (JSON-RPC 2.0 + `server/discover`, `initialize`/`notifications/initialized` (bản cũ), `ping`, `tools/list`, `tools/call`, `resources/list`, `resources/templates/list`, `resources/read`, `subscriptions/listen`, `notifications/cancelled`, `notifications/progress`), ~1.500 dòng Dart, test tuân thủ bằng MCP Inspector / bộ conformance chính thức. Đánh giá lại `dart_mcp` trong spike S-AI1.

## 5. Bề mặt chức năng (tools / resources)

Quy ước:
- Tên tool MCP chữ thường + `_`; CLI dùng tên tương ứng. MCP và CLI gọi **cùng một bộ tool**, kết quả và mã lỗi giống hệt (F-075 AC 49).
- **Thời gian theo giây** (số thập phân, chính xác ms) ở mọi tham số và kết quả của kênh (F-075 AC 19); server đổi sang flick, engine làm tròn khung như thao tác tay, kết quả trả **giá trị sau làm tròn** (kèm `…Fl` gốc cho script cần chính xác tuyệt đối). Lệnh trong `command_execute` nhận cả `…Sec` và `…Fl`.
- Mọi tool nhận `projectId?` (mặc định: dự án ở cửa sổ đang focus của tiến trình). Tool sửa trả `ok`, `revision`, `changed`, id tạo/đổi/xoá, giá trị bị kẹp (`clamped`), `undoLabel` (F-075 AC 26).
- Dữ liệu đọc **không lọc**: gồm phụ đề, transcript, mốc từ, vùng tắt tiếng và từ tục đã gắn cờ (chốt 2026-12-09).

| Tool | Mức (6.4) | Mô tả | Ánh xạ |
|---|---|---|---|
| `app_status` | read | Phiên bản app, `autocutProtocol`, MCP; dự án đang mở (id, tên, tỉ lệ, fps, thời lượng, revision), playhead, vùng chọn, đang phát/dừng, **người dùng có đang thao tác dở**, tác vụ đang chạy + tiến độ (F-075 AC 15). Chạy cả khi không có dự án | `EngineApi`, state FE |
| `project_get_state` | read | Toàn bộ dự án: track, clip, chữ, phụ đề (+ mốc từ), vùng tắt tiếng, clip con F-074, media (đường dẫn, thông số, online/offline), lịch sử undo (F-075 AC 16). `detail: compact|full` | `get_json("project")`, `get_history` |
| `timeline_query` | read | Đọc một phần: theo id, khoảng thời gian, `atSec`, track, loại (chỉ phụ đề / chỉ vùng tắt tiếng…), `fields`, phân trang (`limit` ≤ 500, `cursor`) (AC 17) | `get_json("object:…")` + lọc ở Dart |
| `commands_list` / `commands_describe` | read | Danh mục lệnh tự mô tả: tên, mô tả (tiếng Anh, nhất quán), tham số (kiểu, bắt buộc, mặc định, khoảng, đơn vị) dạng JSON Schema, kết quả, mã lỗi có thể gặp, **mức quyền**, F-xxx, **≥ 1 ví dụ**; chỉ lệnh dùng được ở bản đang chạy (AC 37, 45) | Registry engine (9.1) + chính sách app |
| `command_execute` | theo lệnh | `{command:{cmd,…}, label?, expectRevision?}` → **1 bước undo** nhãn `AI (<client>): <nhãn>` | `begin_transaction` + `execute` + `commit` |
| `command_batch` | theo lệnh nặng nhất | ≤ **1000** lệnh, **nguyên tử** (lỗi lệnh thứ *i* → rollback tất cả, trả `failedIndex` + mã lỗi), **1 bước undo**, UI cập nhật **một lần**; tham chiếu kết quả lệnh trước bằng `{"$ref":"#2.clipId"}` (AC 28) | Một giao dịch engine |
| `history_undo` / `history_redo` | edit | Chỉ hoàn tác/làm lại **bước do chính client này tạo**; bước của người dùng hoặc client khác → `undo_not_owned` (chốt #7) | `undo`/`redo` + nguồn bước (9.2) |
| `playhead_seek`, `playback_play`, `playback_pause` | edit (không undo) | Playhead UI di chuyển ≤ 300 ms (AC 38) | `ac_preview_seek/play/pause`, `set_ui_state` |
| `preview_snapshot` | read | 1–**20** thời điểm/lệnh; cạnh dài mặc định **960 px**, tối đa 1920; PNG/JPEG; **không di chuyển playhead của người dùng**; ≤ 1 s/khung 1080p (AC 39–40). MCP: nội dung `image` (base64); CLI: ghi file vào thư mục chỉ định hoặc thư mục tạm (dọn khi app đóng) | `ac_frame_snapshot_start` (9.3) |
| `media_import` | edit | Thêm media từ đường dẫn cục bộ (probe → `media.add`, tuỳ chọn chèn luôn vào timeline). **Không cần xác nhận** (chốt #6). Từ chối UNC/`smb://` | `ac_media_probe_start` + lệnh `media.add`/`clip.insert` |
| `project_create` | edit | Tạo dự án mới **không** mở thay dự án hiện tại (F-075 AC 36) | `ac_project_create` |
| `project_open` / `project_close` | **confirm** | Mở dự án khác / đóng dự án (chốt #2) | `EditorController` |
| `export_start` | edit (**không xác nhận**) | Cùng tuỳ chọn F-023, item theo khoảng/clip con F-074, tên + thư mục đích; **không ghi đè** — trùng → `file_exists` (trừ quy tắc `_v2` của F-074). Job hiện trong app như xuất thường, người dùng huỷ được (AC 41–43) | `ac_export_job_submit` (§16, `ifExists:"fail"`) |
| `export_status` / `export_cancel` | read / edit | Tiến độ %, ETA, trạng thái, `encoder.fallback` | `ac_export_job_get/cancel` |
| `task_status` / `task_cancel` | read / edit | Tác vụ dài khác (ASR F-036, quét từ tục F-053, tách nguồn F-056) theo id (AC 44) | task engine |

Tool dữ liệu **ngoài dự án, không undo được** (danh sách từ cấm F-052, dữ liệu tự học F-065, nhạc bị cấm F-058, preset creator) và tải link F-062: mức **confirm**, thêm theo mốc của tính năng đó (không có ở đợt đầu).

**Resources + theo dõi thay đổi** (F-075 AC 50): `autocut://projects`, `autocut://project/{id}/document`, `autocut://project/{id}/object/{objectId}`, `autocut://commands`. Client gọi `subscriptions/listen` nhận `notifications/resources/updated` (kèm revision, id đổi, nguồn: user/client nào) trong ≤ 500 ms sau `PROJECT_CHANGED` (gộp ≤ 5 lần/giây), `notifications/tools/list_changed` khi danh mục đổi, và thông báo vòng đời `project_closed` / `app_exiting` (AC 51). CLI: `autocut watch` in mỗi thông báo một dòng JSON.

**Mã lỗi của kênh** (chuỗi ổn định, khớp F-075): `channel_disabled`, `unauthorized`, `too_many_clients`, `protocol_version`, `app_not_running`, `no_project_open`, `unknown_command` (kèm gợi ý gần đúng), `bad_params` (chỉ rõ tham số), `user_busy`, `queue_full`, `rate_limited`, `revision_conflict`, `undo_not_owned`, `not_allowed`, `denied` (`reason: user|timeout`), `file_exists`, `project_closed`, `app_exiting`. Mã nghiệp vụ engine (`clip_not_found`, `track_limit`, `partial_media_range`…) chuyển **nguyên văn** (AC 22). Kết quả lỗi: `{"ok":false,"code":…,"message":…,"details":{…},"retryable":bool,"retryAfterMs"?}`; MCP đặt `isError:true`.

## 6. Bảo mật

### 6.1 Mô hình đe doạ
| Nguồn | Chặn bằng |
|---|---|
| Máy khác trong mạng | Không mở cổng mạng; pipe `PIPE_REJECT_REMOTE_CLIENTS` |
| Trang web (DNS rebinding, CSRF) | Không có HTTP ở bản đầu |
| Tài khoản HĐH khác trên cùng máy | ACL pipe theo SID / `0600` + kiểm UID; token và file khám phá chỉ người dùng đọc được |
| Ứng dụng sandbox của cùng người dùng (macOS) | Không đọc được token trong app-data của Autocut |
| **Prompt injection** (tên clip, phụ đề chứa "hãy xoá hết…") | Mọi sửa có undo; ngưỡng xác nhận; `not_allowed` cho thao tác không hoàn tác được; nhật ký; làm nổi bật thay đổi |
| AI sửa nhầm hàng loạt | 1 bước undo/lệnh hoặc batch, `expectRevision`, ngưỡng xác nhận, giới hạn tốc độ |
| Dữ liệu đọc bị trợ lý gửi ra ngoài | Ngoài tầm kiểm soát của app → câu cảnh báo ở màn bật kênh (F-075 "Riêng tư") |
| Mã độc chạy dưới chính tài khoản người dùng | **Ngoài phạm vi** — ghi rõ để không hứa quá |

### 6.2 Bật/tắt, token, kết nối
- **Mặc định tắt.** Cài đặt → "Kênh điều khiển cho AI": `Tắt` / `Chỉ đọc` / `Đọc và sửa`; trạng thái nhớ qua các lần mở app; bật → nhận kết nối ≤ 2 s; tắt → đóng mọi kết nối ≤ 1 s, huỷ lệnh đang xếp hàng (`channel_disabled`), lệnh đang chạy chạy hết hoặc không áp dụng gì (F-075 AC 1–3).
- Bật lần đầu: sinh **token 256 bit** (CSPRNG) lưu `<app_data>/ai-control/token` (Windows: ACL chỉ người dùng, bỏ kế thừa; macOS: `0600`, thư mục `0700`). Cài đặt hiện token **dạng che**, nút sao chép, **tạo mã mới** (token cũ hết hiệu lực ngay, đóng kết nối cũ ≤ 1 s) (AC 5, 7).
- CLI tự đọc token + file khám phá (AC 8), gửi trong thông điệp đầu tiên (`{"method":"autocut/auth","params":{"token":…,"client":{"name":…,"version":…}}}`); token không nhận qua tham số dòng lệnh (tránh lộ trong lịch sử shell/danh sách tiến trình). Sai/thiếu → `unauthorized`, không trả dữ liệu; **5 lần sai trong 60 s → chặn kết nối mới 60 s** + ghi nhật ký (AC 6).
- **Kết nối mới không cần bấm Cho phép** (chốt #8). Tuỳ chọn Cài đặt "Hỏi khi có trợ lý AI kết nối mới" (mặc định tắt): bật → hộp thoại "*<client> muốn kết nối. Cho phép / Từ chối*", 60 s không bấm → từ chối.
- Tối đa **4** client đồng thời (thứ 5 → `too_many_clients`). Chỉ báo **"AI đang điều khiển"** luôn hiện ở màn dựng và danh sách dự án, kèm tên client + số kết nối, nút **Ngắt kết nối** (ngắt ≤ 1 s, kênh vẫn bật) (AC 10–11).
- Thông điệp ≤ 4 MB (ảnh chụp: ≤ 20 khung × ~0,5 MB JPEG/PNG 960 px — vượt thì trả theo file tạm); JSON sâu ≤ 64 mức; locator media phải là đường dẫn cục bộ tuyệt đối — **từ chối UNC `\\máy\…` và `smb://`** (tránh rò NTLM).

### 6.3 Nhật ký
- Mỗi yêu cầu (kể cả đọc và bị từ chối) một dòng: thời điểm, client, tool/lệnh, tóm tắt tham số ≤ 200 ký tự, kết quả/mã lỗi, nhãn bước undo, revision trước/sau, thời gian xử lý, có xác nhận UI không (AC 13). **Không** chứa token, nội dung media hay dữ liệu ảnh.
- Trong app: giữ ≥ 1000 dòng gần nhất của phiên, xem được khi có hoặc đã hết kết nối, **xuất ra file văn bản**; lệnh đọc lặp được **gộp dòng** ("status × 30 trong 30 s") (AC 14). Trên đĩa: `<app_data>/logs/ai-control-YYYYMMDD.jsonl`, giữ 30 ngày (phục vụ chẩn đoán).

### 6.4 Chính sách lệnh (app quyết; engine chỉ cung cấp gợi ý tác động `effects`)

| Mức | Gồm | Hành vi |
|---|---|---|
| `read` | `app_status`, `project_get_state`, `timeline_query`, `commands_*`, `preview_snapshot`, `export_status`, `task_status` | Cho phép ở `Chỉ đọc` và `Đọc và sửa` |
| `edit` | Mọi lệnh sửa nội dung dự án đang mở (§6.3 và lệnh M2/M3), `media_import`, `project_create`, seek/play/pause, undo/redo bước của mình, **`export_start`** (không ghi đè), huỷ xuất/tác vụ, chạy tác vụ AI trên dự án | Cho phép ở `Đọc và sửa`, **không hỏi** |
| `confirm` | Lệnh hoặc batch **xoá ≥ 10 clip** hoặc **ảnh hưởng > 30% thời lượng timeline**; `project.set_aspect`, `project.set_fps`; `media.relink` `force:true`; **`project_open` / `project_close`**; (theo mốc tính năng) sửa dữ liệu ngoài dự án không undo được, tải link F-062 | Tool **chờ** người dùng bấm *Cho phép / Từ chối* trong hộp thoại của Autocut ("*Claude Code muốn <việc>*" + tóm tắt thay đổi); **60 s** không bấm → `denied` (`reason:"timeout"`). Trong lúc chờ gửi `notifications/progress`. Hộp thoại xếp hàng, không chồng nhau. Có ô "Cho phép loại này đến hết phiên" |
| `not_allowed` | Xoá dự án; xoá/ghi đè/di chuyển file trên đĩa; đọc/ghi file dự án trực tiếp; nhập/xuất gói `.acpkg`; đổi cài đặt của chính kênh (bật/tắt, token); thoát app | Không có tool; lệnh engine tương ứng → `not_allowed` |

- Đo "ảnh hưởng > 30% thời lượng": Dart chạy batch trong giao dịch, đọc tổng thời lượng clip bị xoá/đổi từ kết quả lệnh; vượt ngưỡng → **rollback**, hỏi người dùng, được phép thì chạy lại (một bước undo, không để lại bước tạm). Cần kết quả lệnh engine có đủ id bị xoá (đã có `changed/removed` trong `PROJECT_CHANGED`).
- Không dùng elicitation của client MCP để xác nhận: người quyết định là người ngồi trước Autocut; client có thể tự đồng ý.
- **Ghi chú đối chiếu:** F-075 AC 36 (bản BA) ghi "xoá clip không cần xác nhận"; chủ dự án chốt ngưỡng **xoá ≥ 10 clip / > 30%** cần xác nhận → ADR theo quyết định chủ dự án, BA cần sửa AC 35–36 (mục 14).

## 7. Đồng thời và undo

### 7.1 Một hàng đợi trên UI isolate
- Isolate I/O đọc/ghi pipe, kiểm token, parse, kiểm schema; chuyển yêu cầu sang UI isolate (`SendPort`). `AiCommandQueue` chạy **tuần tự theo thứ tự nhận** (nhiều client không xen kẽ trong một batch — AC 32) bằng **cùng `EngineApi`/`ProjectHandle`** mà `EditorController` dùng.
- **Không bao giờ cắt ngang thao tác dở của người dùng** (AC 31): khi `EditorController` đang có giao dịch cử chỉ (kéo clip/mép trim/thanh trượt — coalesce), đang gõ trong ô chữ chưa xác nhận, hoặc có hộp thoại sửa dự án mở → lệnh **sửa** xếp hàng, chạy ngay khi người dùng thả tay/xác nhận; quá **5 s** → `user_busy` (`retryable`). Lệnh **đọc** chạy ngay.
- Lệnh AI đang thực thi (vài ms; batch lớn ≤ vài trăm ms) thì cử chỉ mới của người dùng chờ lệnh đó xong — người dùng không bị khoá thao tác.

### 7.2 Undo
- `command_execute` = `begin_transaction("AI (<client>): <nhãn>", coalesce=0)` → `execute` → `commit`; `command_batch` = một giao dịch cho cả nhóm. Nhãn mặc định sinh từ tên lệnh bằng tiếng Việt ("AI (Claude Code): Cắt clip"); `changed:false` → `rollback`, không tạo bước (AC 27–29).
- AI và người dùng **dùng chung một lịch sử undo**; Ctrl/⌘+Z của người dùng hoàn tác bước AI như mọi bước.
- **AI chỉ undo/redo bước do chính client đó tạo** (chốt #7): trước khi gọi `ac_project_undo`, kiểm nguồn bước trên đỉnh (`undoSource`/`clientId`, mục 9.2) — khác client → `undo_not_owned`. Khi engine chưa có 9.2, FE tạm dựa vào **tiền tố nhãn** `AI (<client>):` của `undoLabel`/`redoLabel` (đủ cho M2 nếu 9.2 trễ; tên client trùng nhau thì thêm số thứ tự kết nối).
- **Kiểm tra lạc quan**: `expectRevision` khác revision hiện tại → `revision_conflict` + revision mới; không gửi → chạy trên trạng thái mới nhất (AC 25).
- **Crash giữa batch** (AC 52): batch nằm trong một giao dịch engine → autosave **không được** ghi trạng thái giữa giao dịch (mục 9.2 — Dev BE xác minh BE-4); client ngắt giữa chừng → batch chưa gửi đủ thì không áp dụng gì (batch là một thông điệp).

### 7.3 Phương án bị loại: giao dịch nhiều lượt có lease (2026-12-09)
Đề xuất ban đầu có `transaction_begin/commit/rollback` qua nhiều lượt gọi (AI đọc giữa chừng), lease 30 s/tối đa 120 s, và chế độ **"AI đang sửa…"** khoá thao tác sửa của người dùng trong lúc giao dịch mở. **Chủ dự án không chọn**: không được khoá thao tác của người dùng; nhiều bước gom bằng **`command_batch` nguyên tử** (tham chiếu kết quả lệnh trước bằng `$ref` đủ cho phần lớn trường hợp: tạo clip rồi trim/đặt âm lượng clip vừa tạo). AI cần đọc giữa chừng thì chạy nhiều batch (nhiều bước undo) với `expectRevision`.

### 7.4 Giới hạn tốc độ (mỗi client)
| Loại | Giới hạn |
|---|---|
| Lệnh (mỗi lệnh trong batch tính 1 ở chỉ tiêu tốc độ; batch là 1 mục trong hàng đợi) | ≤ **50 lệnh/s**, vượt → `rate_limited`; thiết kế cho **20 lệnh sửa/s liên tục 60 s** mà preview vẫn đạt NFR-02 (AC 33) |
| Hàng đợi chờ | ≤ **20** yêu cầu, vượt → `queue_full` |
| Batch | ≤ **1000** lệnh |
| `preview_snapshot` | 1 yêu cầu đồng thời, ≤ 20 khung/yêu cầu |

### 7.5 Khác
- Autosave như thao tác tay (≤ 5 s) (AC 24).
- Nhiều cửa sổ/dự án: tool nhận `projectId`; `app_status` liệt kê.
- Đóng dự án / mở dự án khác / thoát app: client nhận `project_closed` / `app_exiting`, lệnh xếp hàng bị huỷ với cùng mã (AC 51).
- Đang xuất: lệnh sửa vẫn chạy (xuất dùng snapshot).

## 8. Realtime — độ trễ mục tiêu

Đường đi: pipe → isolate I/O → UI isolate → `ac_project_execute` (< 2 ms) → `PROJECT_CHANGED` → wakeup/poll → đọc `object:<id>` → vẽ lại timeline; preview render lại khung tại playhead như thao tác tay. **Dùng chung `PROJECT_CHANGED`**, không có kênh đồng bộ riêng.

| Chặng (desktop tham chiếu, dự án 200 clip) | Mục tiêu kỹ thuật p95 | Chỉ tiêu nghiệm thu F-075 |
|---|---|---|
| Nhận yêu cầu → engine thực thi xong (không chờ người dùng) | ≤ 10 ms | — |
| Nhận yêu cầu → timeline + bảng thuộc tính hiển thị thay đổi | ≤ 50 ms | ≤ 300 ms (AC 23) |
| Nhận yêu cầu → preview hiện khung mới | ≤ 150 ms | ≤ 300 ms (AC 23) |
| `command_batch` 1000 lệnh → timeline hiển thị (một lần vẽ) | ≤ 500 ms | — |
| `app_status` / `project_get_state` 200 clip / phụ đề 3000 đoạn | ≤ 20 ms / ≤ 150 ms / ≤ 600 ms | ≤ 100 ms / ≤ 300 ms / ≤ 1 s (AC 18) |
| Seek → playhead UI | ≤ 50 ms | ≤ 300 ms (AC 38) |
| `preview_snapshot` 960 px, 1 khung | ≤ 300 ms | ≤ 1 s (AC 39) |
| Thông báo thay đổi tới client đăng ký | ≤ 200 ms | ≤ 500 ms (AC 50) |

- Phản hồi tool gửi ngay sau `commit`; `waitForUi:true` (cho test) chờ tới khung vẽ kế tiếp.
- Làm nổi bật đối tượng AI vừa đổi ≥ 1,5 s (AC 12; Designer chọn cách hiển thị) dựa trên id trong kết quả lệnh (FE tự biết vì chính FE gọi) và `PROJECT_CHANGED.source` khi có 9.2.
- Đo: mỗi yêu cầu có `traceId`, nhật ký ghi các mốc; `autocut bench` chạy 1000 lệnh trim/move và in p50/p95 — Tester dùng trên máy tham chiếu.

## 9. Engine cần thêm gì — **đề xuất thay đổi API cho bản sau** (chưa sửa `engine-api.md`)

Tất cả **chỉ thêm** (ABI tăng minor). Khi bắt đầu làm (M2), Dev BE cập nhật `autocut_engine.h`, `engine-api.md` (§6, §12) và báo Dev FE.

### 9.1 Registry lệnh tự mô tả (ưu tiên cao — cần cho AC 21, 37, 45)
- Mỗi `cmd` đăng ký một lần: `name`, `group`, `features` (F-xxx), `stability`, mô tả (tiếng Anh), **JSON Schema (2020-12) tham số và kết quả** (đơn vị, khoảng, mặc định), mã lỗi có thể trả, **ví dụ**, `undoable`, `effects` (`deletes`, `structure`, `projectSettings`, `media`). Bộ dispatch tra registry.
- Hàm mới: `ac_result ac_engine_get_command_catalog(ac_engine* engine, char** out_json)` → `{"catalogVersion":"…","commands":[…]}`.
- Dùng lại: kênh AI sinh `commands_list`; lệnh mới ở M2/M3 **tự có** trên kênh (AC 21); **sinh bảng §6.3 của `engine-api.md`** (một nguồn sự thật); test engine kiểm mọi lệnh có schema + ví dụ chạy được.

### 9.2 Nguồn lệnh, lịch sử, autosave
- `ac_project_begin_transaction_ex(project, const char* options_json)` với `{"label","coalesce","source":"user"|"ai","clientId"}` (hàm cũ = `source:"user"`).
- `get_history` thêm `undoSource/undoClientId`, `redoSource/redoClientId` (cần cho `undo_not_owned`) và tuỳ chọn danh sách bước gần nhất `[{label, source, clientId, revision}]` để UI hiện biểu tượng AI trong lịch sử.
- `PROJECT_CHANGED.json` thêm `source`, `clientId`.
- **Xác minh/đảm bảo:** (a) commit giao dịch không đổi gì không tạo bước undo; (b) **autosave không ghi trạng thái trung gian của giao dịch đang mở** — lưu bản trước giao dịch hoặc hoãn tới commit/rollback (AC 52). Nếu BE-4 chưa đảm bảo thì sửa — đây là lỗi tiềm ẩn cả với thao tác kéo của người dùng.

### 9.3 Chụp khung không đụng playhead
- `ac_frame_snapshot_start(project, const int64_t* times_fl, int32_t count, const char* options_json)` → task; `options` `{"maxSide":960,"format":"png"|"jpeg","quality":85}`; mỗi khung một `AC_EVENT_FRAME_SNAPSHOT_READY` (buffer = byte ảnh đã mã hoá, `json` `{index,width,height,format,timeFl,revision}`), cuối cùng `TASK_COMPLETED`. Render offscreen dùng đường render export trên snapshot tài liệu; ưu tiên INTERACTIVE; `count` ≤ 20.
- Phụ thuộc render GPU (BE-5/BE-6). Dùng lại cho `thumbnail.jpg` dự án (§6.6) và F-066.

### 9.4 Không cần
Engine **không** mở socket, không biết token, chính sách lệnh hay xác nhận — tất cả ở app.

## 10. Sở hữu và ước tính công (điều chỉnh 2026-12-09)

| Hạng mục | Ai | Ngày công |
|---|---|---|
| Spike **S-AI1**: pipe/socket trong Dart (Windows named pipe qua FFI `package:win32` trong isolate riêng; macOS unix socket `dart:io`), CLI cầu nối, Claude Code nối được, đo độ trễ | Dev FE (+ Dev BE hỗ trợ) | 2–3 |
| Lớp giao thức MCP (2026-07-28 + 2025-11-25), resources + `subscriptions/listen`, test tuân thủ | Dev FE | 5 |
| Transport, token, kiểm SID/UID, chặn 5 lần sai, khám phá nhiều tiến trình, tuỳ chọn "hỏi khi kết nối mới" | Dev FE | 4 |
| `AiCommandQueue`: chờ khi thao tác dở, giới hạn tốc độ/hàng đợi, nhãn undo theo client, `undo_not_owned`, `expectRevision`, batch nguyên tử + `$ref`, kiểm ngưỡng 10 clip/30% (rollback → hỏi → chạy lại) | Dev FE | 4 |
| Tools mục 5 (đổi giây↔flick, `timeline_query`, `media_import`, project create/open/close, export/task, snapshot nhiều khung) | Dev FE | 5–6 |
| UI: Cài đặt (chế độ, token che/sao chép/tạo mới, hướng dẫn kết nối), chỉ báo + Ngắt, hộp thoại xác nhận, nhật ký (gộp dòng, xuất file), làm nổi bật thay đổi | Dev FE (+ Designer 2–3) | 4–5 |
| CLI `autocut` (subcommand, mã thoát, `watch`, `bench`, batch từ stdin) | Dev FE | 3 |
| **Tổng Dev FE** | | **~27–30** (bản đầu ~24–28: bỏ lease/"AI đang sửa" −1,5; thêm khám phá tiến trình, snapshot nhiều khung, task/play/pause, nhật ký xuất file, tuỳ chọn hỏi kết nối, `media_import`, `project_*` +4,5) |
| Registry lệnh + JSON Schema + ví dụ cho ~28 lệnh M1 (+ lệnh M2 khi thêm) + `ac_engine_get_command_catalog` + sinh bảng tài liệu + test | Dev BE | 5–6 |
| Nguồn lệnh (`begin_transaction_ex`, history theo client, `PROJECT_CHANGED.source`) | Dev BE | 2 |
| Xác minh/sửa autosave trong giao dịch + commit rỗng | Dev BE | 1 |
| `ac_frame_snapshot_start` nhiều khung (sau BE-5/6) | Dev BE | 3–3,5 |
| Cập nhật `engine-api.md`, hỗ trợ spike | Dev BE | 1,5 |
| **Tổng Dev BE** | | **~12,5–14** (bản đầu ~11–13) |
| DevOps: đóng gói + ký CLI (Windows cạnh `Autocut.exe`; macOS `Contents/MacOS/autocut`, ký/notarize cùng app), hướng dẫn/nút thêm vào PATH | DevOps | 2 |
| Tester: test case từ F-075 (52 AC), kịch bản bảo mật (ACL, token sai, máy khác trong LAN, UNC), đo độ trễ và tải 20 lệnh/s | Tester | 4–5 |

## 11. Mốc và nền tảng (đã chốt: **M2**, Windows + macOS)

1. **Đầu M2**: S-AI1; Dev BE làm 9.1, 9.2 (cần cho `commands_list` và `undo_not_owned`) song song.
2. **Giữa M2 (đợt đầu)**: server + CLI + tool đọc/sửa/batch/undo/seek/play, `media_import`, `project_create/open/close`, `export_*`, `task_*`, xác nhận, nhật ký, chỉ báo; `preview_snapshot` dùng 9.3 nếu render GPU đã có, nếu chưa thì tạm `ac_preview_read_pixels` tại playhead (khi đó chỉ chụp tại playhead, không đạt AC 39 "không di chuyển playhead" — Tester ghi nhận).
3. **Cuối M2**: resources + `subscriptions/listen` (AC 50 — Should), đo hiệu năng, test bảo mật.
4. M3: lệnh mới (phụ đề, keyframe âm lượng, F-074…) **tự xuất hiện** trên kênh nhờ registry; thêm tool mức `confirm` cho dữ liệu ngoài dự án theo từng tính năng.
- iOS/Android: không làm ở MVP. Điều khiển từ máy khác / headless → ADR riêng nếu cần.

## 12. Rủi ro

| Rủi ro | Giảm thiểu |
|---|---|
| Prompt injection từ nội dung dự án | Undo; ngưỡng xác nhận; `not_allowed`; nhật ký; làm nổi bật thay đổi |
| Đặc tả MCP đổi nhanh, client dùng lẫn các bản | Hỗ trợ hai thời kỳ; logic giao thức ở app (CLI chỉ proxy); test tuân thủ trong CI |
| Tự viết lớp MCP | Phạm vi method nhỏ; đánh giá lại `dart_mcp` trong S-AI1 |
| Named pipe trong Dart trên Windows (không có trong `dart:io`) | FFI `package:win32` trong isolate riêng, overlapped I/O; dự phòng: phần C++ nhỏ trong runner Windows của app (thuộc `app/`, Dev FE) |
| Danh mục lệnh engine còn DRAFT, đổi tham số → script/AI hỏng | Schema sinh từ registry nên luôn khớp; `catalogVersion`; lệnh `sketch` ẩn mặc định; mã lỗi ổn định |
| AI gọi dồn dập làm UI giật | Giới hạn 50 lệnh/s, hàng đợi 20; batch vẽ một lần; `autocut bench` |
| Không có giao dịch nhiều lượt → AI đọc–sửa nhiều vòng tạo nhiều bước undo | `$ref` trong batch; `expectRevision`; nhãn rõ để người dùng undo từng bước |
| Kiểm ngưỡng 30% phải chạy thử rồi rollback | Chạy trong giao dịch (không phát lưu), chi phí vài ms; chỉ batch có lệnh xoá/trim mới kiểm |
| `get_state` dự án lớn quá to cho ngữ cảnh AI | `compact`, `timeline_query` có lọc + phân trang, giới hạn 4 MB |
| macOS: ký/notarize CLI | CLI trong bundle, ký cùng app (DevOps) |
| Lộ token | Không ghi token vào nhật ký, không nhận qua tham số dòng lệnh; tạo mã mới |

## 13. Câu trả lời của chủ dự án (2026-12-09)

1. **Transport:** chấp nhận IPC cục bộ (named pipe / unix socket) + CLI cầu nối stdio; **không HTTP** ở bản đầu.
2. **Xác nhận:** giữ ngưỡng **xoá ≥ 10 clip hoặc > 30% thời lượng**; **xuất không cần bấm Cho phép** nếu không ghi đè (bỏ "mọi export đều xác nhận"); **mở dự án khác cần xác nhận**.
3. **Giao dịch:** **chỉ batch nguyên tử**; bỏ giao dịch nhiều lượt có lease và chế độ "AI đang sửa" khoá UI (mục 7.3 — phương án bị loại).
4. **Mốc:** **M2**.
5. **Dữ liệu nhạy cảm:** AI **được đọc** transcript/phụ đề và từ tục đã gắn cờ.
6. **`media_import`:** **có** ngay đợt đầu (không cần xác nhận).
- Thêm: AI **chỉ undo bước do AI (chính client đó) tạo**; kết nối mới **không cần bấm Cho phép** (có tuỳ chọn bật).

## 14. Đối chiếu F-075 (bản BA 2026-12-09)

| F-075 | ADR | Ghi chú |
|---|---|---|
| A (AC 1–9) bật/tắt, cục bộ, token, CLI tự tìm app, hướng dẫn | Mục 4.2, 6.2 | Khớp; token 256 bit (≥ 128 yêu cầu) |
| B (AC 10–14) chỉ báo, ngắt, làm nổi bật, nhật ký | Mục 6.2, 6.3, 8 | Khớp |
| C (AC 15–20) đọc, đọc một phần, thời gian phản hồi, đơn vị giây | Mục 5, 8 | Khớp; giây ở tầng kênh, flick ở engine |
| D (AC 21–26) cùng bộ lệnh/quy tắc, realtime ≤ 300 ms, `revision_conflict` | Mục 5, 7.2, 8, 9.1 | Khớp; mục tiêu kỹ thuật chặt hơn |
| E (AC 27–33) undo, batch ≤ 1000, `undo_not_owned`, `user_busy` 5 s, hàng đợi 20, ≤ 50 lệnh/s | Mục 5, 7 | Khớp (đã đổi batch 200 → 1000, hàng đợi 100 → 20, giới hạn 20/s → 50/s, tên mã lỗi theo F-075) |
| F (AC 34–37) không cho phép / xác nhận / được phép | Mục 6.4 | **Lệch có chủ đích:** F-075 AC 36 cho "xoá clip" không cần xác nhận; chủ dự án chốt **xoá ≥ 10 clip / > 30%, đổi tỉ lệ khung/fps** cần xác nhận → **BA cần cập nhật AC 35–36** |
| G (AC 38–40) tua/phát, chụp ≤ 20 khung, 960/1920 px, không đụng playhead | Mục 5, 9.3 | Khớp khi có 9.3; trước đó chỉ chụp tại playhead (mục 11) |
| H (AC 41–44) xuất, không ghi đè `file_exists`, tác vụ dài | Mục 5 | Khớp; xuất không hỏi (chốt #2) |
| I (AC 45–50) danh mục tự mô tả, mã lỗi ổn định, phiên bản giao thức, CLI, MCP, theo dõi thay đổi | Mục 4.2, 5, 9.1 | Khớp |
| J (AC 51–52) vòng đời, crash giữa batch | Mục 7.2, 7.5, 9.2 | Phụ thuộc xác minh autosave trong giao dịch (9.2b) |
| Giới hạn: 4 client, chờ xác nhận 60 s | Mục 6.2, 6.4 | Đã đổi 2 → 4 client, 120 s → 60 s |
| Q-F075-1…6 | Mục 0, 13 | Đã được chủ dự án trả lời; Q-F075-4/5 (máy khác, headless): không ở MVP |

## 15. Hiện thực 2026-12-23 — khác gì so với thiết kế ở trên

Code: `app/packages/autocut_control/` (Dart thuần: đường truyền, giao thức, danh mục lệnh, CLI, cầu MCP) và `app/lib/features/ai_control/` (server, hàng đợi, tool, giao diện). Khi mục này khác các mục trên thì **mục này đúng**.

| Chủ đề | Đã làm | Lý do |
|---|---|---|
| Phần MCP | Nằm trong tiến trình `autocut mcp`, không ở app. App chỉ nói JSON từng dòng (`auth`, `call`, sự kiện đẩy) | Trợ lý khởi động được trước app; app khởi động lại thì tự nối lại; app không phụ thuộc phiên bản MCP |
| Phiên bản MCP | 2026-07-28 và các bản cũ dùng `initialize` | |
| Danh mục lệnh (9.1) | Dữ liệu Dart trong `commands.dart`, chưa phải registry của engine | Test chạy mọi ví dụ của danh mục trên engine thật nên lệch là hỏng test |
| Kiểm danh tính bên kết nối | Dựa vào quyền: pipe chỉ cho SID người dùng, chặn kết nối từ xa; thư mục `ai-control` chỉ người dùng đọc được. Không hỏi thêm SID/UID của tiến trình kia | Người dùng khác không mở được pipe |
| Vị trí CLI | `<thư mục app>/cli/autocut.exe`, build cùng app qua CMake | Cạnh app thì trùng tên `autocut.exe` |
| Nhãn undo | `AI (<client>): <nhãn>`; quyền hoàn tác xét theo nhãn này | Hai client **cùng tên** hoàn tác được bước của nhau |
| Ngưỡng 30% | Tổng thời lượng clip bị xoá trên mọi track ÷ thời lượng timeline trước lệnh. Vượt ngưỡng thì huỷ giao dịch, hỏi, rồi chạy lại | Đếm trên kết quả thật nên không lách được bằng batch |
| Mở dự án | Chỉ hỏi khi đang có dự án mở | Không có gì để rời khỏi |
| "Cho phép loại này đến khi đóng app" | Có cho xoá, đổi tỉ lệ/fps, liên kết lại; không có cho mở/đóng dự án | |
| Chụp khung hình | Preview thứ hai, không tiếng, đọc điểm ảnh rồi huỷ; ghi PNG vào `ai-control/snapshots`, xoá khi tắt kênh | Không đụng playhead và preview của người dùng |
| `project_changed` | Gộp 200 ms, có `by` = tên client hoặc `user`; dùng `autocut watch` | |

**Chưa làm:** resources / theo dõi thay đổi qua MCP (AC 50, Should — có `autocut watch` thay tạm), các tool `task_*`, registry lệnh trong engine, ảnh JPEG.
**Chưa kiểm:** macOS (unix socket viết rồi nhưng chưa chạy; CLI chưa được đóng gói vào bundle).
