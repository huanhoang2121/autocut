# Giao kèo engine – app: tự dựng talkshow (F-063), phần 1

> 2026-12-26 · PM viết để Dev BE và Dev FE làm song song. Đổi tên hoặc hành vi thì ghi rõ trong báo cáo. Khi xong Dev BE chép bản chính thức vào `engine-api.md`. ABI **0.15**, chỉ thêm. Chỉ Windows + macOS. Chữ trong ngoặc nhọn là mục của F-063.

## 0. Phạm vi
**Phần 1 (làm bây giờ):** một hoặc nhiều nguồn → phân tích → đề xuất → duyệt → tạo dự án highlight 9:16 và talkshow dài 16:9 (mục 1–13, 9b, 19).
**Để phần sau:** chia phần `_01/_02` {14}, nguồn bị thay {16}, "mỗi clip một dự án", vùng tắt tiếng dùng chung giữa hai dự án {12, ý cuối}, bảng ảnh khung đầu {15}, hồ sơ creator đầy đủ. Xuất dùng F-074 sẵn có.

**Chia việc:** engine giữ phân tích và bộ quy tắc (hàm thuần, chạy lại nhanh). App giữ trạng thái duyệt của từng buổi live, và gửi danh sách cuối cho engine dựng dự án.

## 1. Phân tích — `ac_talkshow_analyze_start(engine, params_json, out_task)`
`params`: `{"locator","fingerprint","durationFl","names":[{"right","heard"}]?}`.
Lỗi ngay: `too_long` (> 4:00:00; đúng 4:00:00 vẫn chạy), `bad_params`, `no_audio`. Lỗi task: `model_missing`, `media_not_found`, `disk_full`, `cancelled`, `BUSY` khi đang có nhận dạng khác.

Các bước (tiến độ gộp 0–1, `stage` là một trong): `transcribing` (kho transcript F-036 dùng lại, thiếu khối nào nhận dạng khối đó) → `measuring` (độ to 10 ms cả buổi; độ sáng 1 khung / 5 s, thu về 32×18, trung bình luma 0–255 đã đổi về dải đầy đủ; nhảy tới khung khoá, không giải mã cả video) → `saving`. Bước độc lập thì chạy song song nếu nhanh hơn. Có `etaMs`.

Lưu ở kho cạnh transcript, khoá theo dấu vân tay + phiên bản; tính vào dung lượng kho và nút xoá kho. Huỷ: giữ khối đã nhận dạng, không để kết quả dở. Kết quả task: `{"fingerprint","reused":{"transcript":bool,"measures":bool},"wordCount","hasSpeech"}`.

Mục tiêu trên máy này: 2 giờ ≤ 30 phút; lần sau ≤ 2 s.

## 2. Đề xuất — `ac_talkshow_propose(engine, params_json, out_json)`
Hàm đồng bộ, app gọi ngoài luồng UI; ≤ 1 s cho 4 giờ. `params`: `{"fingerprint","rules":{…}?,"names"?}`; chưa phân tích → `not_analyzed`.

`rules` (thiếu trường nào dùng mặc định; `ac_talkshow_default_rules(engine,out_json)` trả bản mặc định):
```json
{ "darkBelow": 25, "useBrightness": true,
  "questionStrong": ["đã donate","đã ủng hộ","anh ơi","chú ơi","anh pew ơi","chú pew ơi","nội dung chứa từ khóa không hợp lệ"],
  "questionWeak": ["donate","anh pew","không ạ","không anh","được không","thế nào","gì ạ","sao ạ","nào ạ","chưa ạ","làm sao","có nên","lời khuyên","?"],
  "leadIn": ["đã donate","đã ủng hộ","nội dung chứa từ khóa không hợp lệ","anh ơi","chú ơi","anh pew ơi","chú pew ơi"],
  "trailing": ["đấy","ok","thôi","rồi","ờ","ừ"],
  "songAnswer": ["tặng * bài","mở bài","tìm bài","bài hát","bài này"],
  "dropAuto": [["công ty","tuyển"]], "suggestDrop": ["nói dóc","anti"], "phoneCall": ["alo"],
  "talkEnd": ["muốn xem vlog","xem vlog"], "longDrop": ["mật khẩu","password","đi lấy nước"],
  "minSec": 20, "shortSec": 30, "maxSec": 180, "mergeSec": 20, "minAnswerSec": 10,
  "headPadSec": 0.4, "tailPadSec": 1.0, "maxSelected": null }
```
So khớp theo nguyên từ, không phân biệt hoa thường, **giữ dấu**; `*` = 0–3 từ.

Kết quả:
```json
{ "durationFl":…, "hasSpeech":true, "warnings":["no_talk_layout"],
  "sections":[{"startFl","endFl","kind":"talk"|"game"}],
  "talk":{"startFl","endFl"},
  "proposals":[{ "id":"q_…", "list":"main"|"short"|"dropped", "selected":true,
     "startFl","endFl", "cuts":[{"startFl","endFl","reason":"donate"|"side_question"|"replay"}],
     "durationFl", "title":"…", "question":{"startFl","endFl","text"},
     "flags":["over_3_min","end_touches_next","song","unclear_question","anti","one_liner","phone_call","estimated_edge","title_long"],
     "reason":"…mã…", "notSelected":"flag"|"limit"|"short"|null }],
  "longRanges":[{"startFl","endFl"}] }
```
Thời gian là thời gian nguồn. `id` ổn định theo chữ đầu câu hỏi, để chạy lại quy tắc còn ghép được. Sắp theo thời gian. **Không** trả điểm số. `reason` của mục bị loại: `game | before_first | after_end | short_chat | recruiting | song_no_question | no_question`.

**Quy tắc** (bản chạy thật sau khi chỉnh theo buổi live 2026-12-26: `engine-api.md` §17.3; chỗ khác nhau thì §17.3 thắng):
1. **Câu:** ngắt ở dấu kết câu hoặc khoảng nghỉ ≥ 0,8 s. Bỏ câu ảo giác (F-036 mục 13) trước.
2. **Phần nói chuyện** {3}: mẫu < `darkBelow` = nói chuyện; bỏ khoảng lẻ < 30 s; mép dời ra ranh giới câu. Nếu cả buổi có < 10 % là nói chuyện mà vẫn có lời → coi cả buổi là nói chuyện, `warnings: no_talk_layout`.
3. **Mở câu hỏi** {4}: câu có dấu hiệu **mạnh** luôn mở câu hỏi mới. Dấu hiệu **yếu** chỉ mở khi: chưa có câu hỏi nào đang mở, **hoặc** câu trước đã kết thúc và có khoảng nghỉ ≥ 1,5 s trước đó, và đã qua ≥ `mergeSec` từ câu hỏi đang mở. Lý do: người trả lời hay hỏi tu từ ("đúng không?"), không được cắt đôi câu trả lời. Hai lần mở cách < `mergeSec` → lấy cái đầu. Dòng TTS donate mà câu theo sau vẫn cùng chủ đề đang trả lời → là **chen ngang** (quy tắc 6), không phải câu hỏi mới, khi sau đó có "quay lại / quay trở lại / tiếp tục / nãy đang".
4. **Mép đầu** {5}: chữ đầu của chính câu hỏi, sau khi bỏ `leadIn`, tên người donate, số tiền và tiếng đệm. Lùi `headPadSec`, không sớm hơn cuối từ đứng trước.
5. **Mép cuối** {5}: chữ cuối của câu trọn vẹn cuối cùng trước câu hỏi kế; bỏ các câu cuối chỉ gồm `trailing`. Cộng `tailPadSec`, sớm hơn chữ kế ≥ 0,1 s. Vượt `maxSec`: tìm kết luận sớm hơn = cuối câu có khoảng nghỉ ≥ 1,5 s sau mốc `shortSec`, lấy cái **muộn nhất** còn trong `maxSec`; không có → giữ trọn, cờ `over_3_min`. Mọi clip > `maxSec` đều có cờ.
   Cả hai mép dời tới điểm trũng độ to trong ±0,15 s nhưng **không bao giờ vào trong chữ**. Không có trũng rõ: `estimated_edge`.
6. **Đoạn bỏ** {7}: donate khác, "đọc lại donate", câu hỏi phụ ở giữa câu trả lời; mép theo quy tắc 4–5. Đoạn bỏ < 1,5 s thì thôi.
7. **Trả lời bằng bài hát** {8}: trong ≤ 15 s sau câu hỏi có khoảng ≥ 8 s không lời mà vẫn to (hoặc toàn câu ảo giác), hoặc có `songAnswer` rồi có khoảng nhạc. Clip tới hết nhạc; quá `maxSec` thì bỏ bớt **phần đầu bài** bằng một đoạn bỏ. Lời bài hát được nhận thành chữ: dùng mật độ từ thấp và nốt kéo dài làm gợi ý, ghi cách làm trong báo cáo.
8. **Loại / không chọn sẵn** {9}: đúng danh sách ở F-063 mục 9. `short` = từ `minSec` tới < `shortSec`; dưới `minSec` → `dropped`.
9. **`maxSelected`** {9b}: thứ tự ưu tiên của mục 9b; phần dư `notSelected:"limit"`.
10. **Chữ** {10}: chỉ bỏ bớt từ, giữ thứ tự; sửa tên riêng theo từ điển; bỏ "ạ", "anh ơi", đệm; viết hoa chữ đầu; đo bằng đúng bộ dàn chữ tiêu đề, tối đa 2 dòng; vẫn dài → giữ và `title_long`. Từ cấm che theo F-036 mục 7.
11. **`longRanges`** {13b}: `talk` trừ mục loại vì tuyển dụng, cuộc gọi, `longDrop`, khoảng im ≥ 8 s; giữ trả lời bằng bài hát.

## 3. Truy vấn một đoạn — `ac_talkshow_window(engine, params_json, out_json)`
`{"fingerprint","startFl","endFl"}` (≤ 10 phút) → `{"words":[{"startFl","endFl","text"}],"loudness":{"startFl","stepFl","db":[…]},"dips":[fl…]}`. Cho kính lúp mép và chữ chạy. ≤ 20 ms.

`ac_talkshow_overview(engine, fingerprint, count, out_json)` → độ to thu gọn và độ sáng để vẽ tầng Cả buổi.

## 4. Dựng dự án — lệnh `talkshow.build` (`ac_project_execute`)
```json
{ "cmd":"talkshow.build", "mode":"highlight"|"long"|"source", "replace":false,
  "media":{…như media.add…}, "liveDate":"2026-11-28",
  "crop":{"x":0.0899,"y":0,"w":0.8202,"h":1}|null,
  "clips":[{"startFl","endFl","cuts":[…],"title":"…"}],
  "captions":true, "names":[…]? }
```
→ `{"subclipIds":[…],"clips":[{"startFl","endFl","titleClipId","flags"}],"captions":n}`
- Dự án phải trống, trừ khi `replace:true` (chỉ dùng cho dự án xem duyệt; xoá sạch rồi dựng).
- `highlight`: canvas 9:16 30 fps nền đen; mỗi mục = các mảnh nguồn nối liền trên track chính + một chữ tiêu đề phủ cả mục (như `subclip.autocut`) + một clip con. `captions`: phụ đề karaoke lấy từ transcript trong kho, kiểu mẫu highlight, không nhận dạng lại; bỏ phần nằm trong `cuts`.
- `long`: 16:9 1920×1080, không chữ, không phụ đề, không clip con. `source`: cả nguồn thành một clip 16:9.
- Mép làm tròn khung **ra ngoài** (không cắt chữ), không lấn sang mảnh khác. Mỗi mục một dòng `source` lưu trong clip con: `{"talkshow":{"sourceStartFl","sourceEndFl"}}`.
- Nguyên tử, 1 bước undo. 40 mục ≤ 2 s.

## 5. App
Theo `flows/F-063-…md`, `screens/talkshow-auto.html`; khác ở các điểm sau.
- **Buổi live** lưu ở `<AppData>/talkshow/<id>/session.json` (nguồn, ngày live, quy tắc, đề xuất, chỉnh tay, đã xem, trạng thái), ghi an toàn (tệp tạm rồi đổi tên). Mỗi buổi có một dự án xem duyệt ẩn trong thư mục đó, **không** hiện ở danh sách dự án.
- **Lối vào** phần 1: mục "Tự dựng talkshow" ở sidebar (điện thoại: vô hiệu + câu báo), thả tệp vào màn đó. Lối từ kho media: phần 2 (mục 5b); lối từ link chờ F-062.
- **Thiết lập:** nguồn, ngày live (tên tệp → metadata → ngày tệp; sửa được), creator, khung nguồn (16:9 dùng nguyên; ngang khác 16:9 cắt theo quy tắc), "Quy tắc…" (ngưỡng độ sáng, khung cắt, độ dài, giới hạn N, các danh sách từ; có "Về mặc định"). Chưa có hồ sơ creator đầy đủ: quy tắc và từ điển tên lưu chung ở app.
- **Phân tích:** một buổi một lúc, các buổi khác xếp hàng; chạy nền, thanh trạng thái chung như xuất gói; huỷ có hỏi. Tắt app giữa chừng: mở lại vẫn thấy buổi, bấm chạy tiếp.
- **Duyệt:** preview chạy bằng dự án ẩn: xem "Highlight 9:16" = `talkshow.build replace` đúng một mục (đúng thứ sẽ xuất); xem "Nguồn 16:9" = `mode:"source"`. Danh sách 3 tab, tầng Cả buổi, tầng Chi tiết, kính lúp hai mép, đoạn bỏ, chữ, bảng phím ở mục 6 của flow. Hoàn tác trong màn duyệt do app giữ.
- **Chạy lại quy tắc:** hỏi giữ/thay theo {2}; ghép theo `id`, rồi theo độ chồng ≥ 50 %.
- **Clip thủ công:** I/O tạo; chữ lấy từ câu hỏi tìm được trong đoạn, không có thì để trống + cờ.
- **Tạo dự án:** tên `<MMDDYYYY>Talkshow`, `<MMDDYYYY>Talkshow_Full`, trùng thì ` (2)`; gắn creator, ngày live, mẫu tên `{ngày live}_{HL}_{title}`. Dự án highlight đánh dấu chờ quét từ tục: lần đầu mở trong màn dựng, app tự chạy quét F-053 rồi mở panel duyệt, không tự áp.
- **Kênh AI:** chưa mở ở phần 1.

### 5b. Phần 2 (2026-12-26) — chỉ ở app, engine và ABI không đổi
- **`session.json` thêm `projects`**: thư mục của mọi dự án từng tạo từ buổi (cũ trước), để bản đầu và bản ` (2)` đều tìm về được buổi. Tệp cũ không có trường này thì lấy từ `highlight`/`long`/`source`.
- **Chỗ che dùng chung (F-063 mục 12).** Mở một dự án của buổi live, app đọc các dự án khác cùng buổi (mở, đọc `project`, đóng ngay; không đọc được thì bỏ qua). Chỗ che **từ** (không tính vùng nhạc) còn dùng ở đó mà ở đây chưa che → thanh báo trên màn dựng: "đã che N chỗ mà ở đây còn nghe thấy" · **Che giống vậy** (một `regions.add`, 1 bước undo, giữ kiểu che, nhãn, số âm tiết) · **Để sau** (menu ⋮ của panel Từ cấm vẫn có). Hai chiều như nhau.
  - Khớp theo `fingerprint` của nguồn và thời gian nguồn; chỗ đã che (theo điểm giữa) hoặc người dùng đã bỏ (`SkippedWords`) thì không đưa ra nữa; chỗ bị mép clip cắt thì che phần nằm trong clip. Nhiều dự án che cùng chỗ: dự án mới nhất thắng.
  - Không tự áp: người dùng bấm. Bản dài **không** tự quét lần đầu mở (quét kỹ nhiều giờ tiếng rất lâu); muốn quét phần chỉ có ở bản dài thì bấm "Quét", chỗ đã che không hiện lại.
- **Về lại buổi live (mục 13):** menu ▾ cạnh tên dự án → "Mở lại buổi live nguồn". Xoá buổi thì mục này mất, dự án vẫn còn.
- **Lối từ kho media (mục 1):** chuột phải video có tiếng → "Tự dựng talkshow từ file này" → thêm buổi (đã có thì mở buổi cũ) rồi sang màn Tự dựng.
- **Còn lại:** mỗi clip một dự án (13a), nguồn bị thay (16), bảng ảnh khung đầu (15), hồ sơ creator đầy đủ, lối từ link (chờ F-062), kênh AI.

### 5c. Chia phần bản dài — mục 14 (2026-12-30)
- **Engine:** phần là clip con có `part: true`, luôn nối liền nhau (`engine-api.md` §6.8, lệnh `subclip.split_part`); ABI không đổi. Nhờ vậy xuất hàng loạt, trạng thái và "không ghi đè" của F-074 dùng lại nguyên.
- **App:** panel "Clip con" của dự án không phải 9:16 có nút "✂ Chia phần tại playhead"; đã chia thì panel thành "Phần (n)", mỗi dòng có mã `_01`, khoảng trên timeline và khoảng trong nguồn. Kéo mép trên dải clip con để dời chỗ chia; nút gộp ở từng dòng.
- **Tên tệp:** mẫu mặc định `{ngày live}Talkshow_{HL}` → `12242026Talkshow_01.mp4`; ngày lấy từ buổi live lúc chia lần đầu. Phần đổi số khi chia/gộp thêm: tên mới đã có tệp thì thêm `_v2`, không ghi đè.
- Độ phân giải và chất lượng khi xuất phần được nhớ riêng với clip highlight.
- **Chờ F-066:** nút "Thumbnail ›" của từng phần (chưa có trình làm thumbnail).

## 6. Kiểm
Engine: bộ quy tắc test bằng transcript **tự viết** (không dùng lời thật của team), phủ TC-F-063-02…23, 27, 28 phần làm được; analyze và build test với tệp tổng hợp và bộ nhận dạng giả; đo tốc độ thật. App: engine giả + luồng thật với DLL.
Chỉ tiêu chất lượng {3, 5, 9, 17} **chỉ đo được với buổi live thật** của chủ dự án; làm khi có tệp.
