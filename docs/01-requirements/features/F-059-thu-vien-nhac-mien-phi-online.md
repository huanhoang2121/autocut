# F-059 Thư viện nhạc miễn phí online (có thông tin giấy phép)
Ưu tiên: Should | Giai đoạn: v2 | Trạng thái: Ready *(phụ thuộc kết quả khảo sát nguồn nhạc — Q-18)*

> Ghi chú: tính năng bổ sung theo yêu cầu chủ dự án (2026-12-04): *"…có thể tải online nhạc free không bản quyền trên các nền tảng, nếu được có thể list sẵn ra khi có mạng."* Phần nhạc của **F-048** (thư viện tài nguyên) được tách sang tài liệu này; F-048 còn lại SFX, font, sticker.
> Xếp **v2** vì phụ thuộc: nguồn nhạc hợp lệ (chưa xác định), dịch vụ cloud (`services/`, giai đoạn sau theo kiến trúc), điều khoản/chi phí. Có thể kéo lên nếu khảo sát cho thấy tích hợp đơn giản và điều khoản rõ ràng.
> BA **không khẳng định** nền tảng cụ thể nào có API hoặc điều khoản phù hợp. Mọi số liệu là **đề xuất của BA**.
>
> **Cập nhật 2026-12-04 (app dùng nội bộ team):** tính năng vẫn giữ (Should v2). Nguồn nhạc có thể là **kho nhạc nội bộ do team tự quản lý** (team tự đưa bài và thông tin giấy phép vào kho) — phương án đơn giản nhất, không phụ thuộc điều khoản bên thứ ba; nguồn bên thứ ba có API vẫn là lựa chọn. Yêu cầu thông tin giấy phép mục 6 **giữ nguyên** vì video vẫn đăng lên nền tảng công khai. Xem mục 9 và Q-18.

## Bối cảnh
- Sau khi tắt/tách nhạc bản quyền (F-055/F-056), editor cần nhạc thay thế **được phép dùng**, lý tưởng là **được phép kiếm tiền**. Tự tìm trên web, tải về, ghi lại giấy phép tốn thời gian và dễ nhầm điều khoản.
- Nhu cầu: khi có mạng, app hiển thị sẵn danh sách nhạc miễn phí/không bản quyền, duyệt/tìm/nghe thử/tải; bài đã tải dùng được offline; **mỗi bài có thông tin giấy phép rõ ràng** và dòng ghi công nếu cần.

## Thuật ngữ
- **Nguồn nhạc:** nơi cung cấp danh mục và file nhạc cho app — có thể là dịch vụ bên thứ ba có API/điều khoản cho phép ứng dụng bên thứ ba hiển thị và tải, hoặc **kho nhạc tự dựng** phía server (`services/`) với giấy phép rõ ràng. Lựa chọn do Dev BE khảo sát (Q-18).
- **Thông tin giấy phép (bắt buộc cho mỗi bài):** loại giấy phép; **có cần ghi công không**; **có được dùng thương mại / kiếm tiền trên nền tảng video không**; **nguồn** (tên nguồn + đường dẫn trang bài hoặc trang giấy phép); tác giả/nghệ sĩ; ngày lấy thông tin.
- **Dòng ghi công:** đoạn văn bản người dùng chép vào mô tả video khi giấy phép yêu cầu.

## User stories
- Là editor highlight, tôi muốn duyệt nhạc miễn phí theo thể loại, tâm trạng, độ dài, nhịp để tìm nhanh bài hợp clip.
- Là editor, tôi muốn biết rõ bài nào được dùng kiếm tiền, bài nào phải ghi công, trước khi dùng.
- Là editor, tôi muốn app soạn sẵn dòng ghi công để tôi chép vào mô tả video.
- Là editor, tôi muốn bài đã tải vẫn dùng được khi không có mạng.
- Là editor, tôi muốn đánh dấu yêu thích để dùng lại.

## Acceptance criteria (Given/When/Then)
1. **Hiển thị khi có / không có mạng**
   - Given có mạng, When mở thư viện online (trong bộ chọn nhạc thay thế F-055 mục 5, hoặc khi thêm nhạc nền F-018), Then danh sách bài hiển thị trang đầu trong ≤ **3 giây** (mạng ≥ 10 Mbps).
   - Given không có mạng, Then chỉ hiển thị **bài đã tải**, kèm thông báo đang offline; không lỗi, không treo.
   - Given mất mạng giữa chừng, Then các thao tác cần mạng báo lỗi rõ ràng; bài đã tải vẫn dùng được.
2. **Duyệt, lọc, tìm**
   - Lọc theo: **thể loại**, **tâm trạng**, **độ dài** (ví dụ < 30 giây, 30–60 giây, 1–3 phút, > 3 phút), **nhịp (BPM)** (khoảng tối thiểu–tối đa), **giấy phép** (được dùng kiếm tiền / không cần ghi công). Danh sách giá trị thể loại/tâm trạng phụ thuộc nguồn.
   - Tìm theo tên bài/nghệ sĩ/từ khoá; tìm tiếng Việt không dấu ra kết quả có dấu (nếu nguồn có dữ liệu tiếng Việt).
   - Kết quả tải thêm khi cuộn; mỗi bài hiển thị: tên, nghệ sĩ, thời lượng, BPM (nếu có), thể loại, **biểu tượng tóm tắt giấy phép** (kiếm tiền được? cần ghi công?).
3. **Nghe thử**
   - Nghe thử trực tuyến bắt đầu ≤ **2 giây** (mạng ≥ 10 Mbps); tua được; chỉ một bài phát cùng lúc.
   - Nghe thử **không** lưu bài vào thư viện.
4. **Tải về & dùng offline**
   - Given bấm tải, Then hiển thị tiến độ; bài 3 phút tải xong ≤ **10 giây** (mạng ≥ 10 Mbps); tải xong bài vào **Nhạc của tôi** (F-058) với nguồn = "thư viện online" và **đủ thông tin giấy phép**.
   - Given dùng bài chưa tải (chọn làm nhạc thay thế/nhạc nền), Then app tự tải trước khi chèn.
   - Bài đã tải dùng được hoàn toàn offline (phát, chèn, export).
   - Cache: hiển thị dung lượng; xoá bài đã tải được (bài đang dùng trong dự án: cảnh báo; Dev quyết cách giữ dữ liệu để dự án vẫn export được).
5. **Yêu thích**: đánh dấu yêu thích (không cần tải); khi offline danh sách yêu thích hiển thị bài đã tải, bài chưa tải hiện mờ "cần mạng".
6. **Thông tin giấy phép & ghi công (bắt buộc)**
   - **Không hiển thị** (hoặc không cho tải) bài thiếu bất kỳ trường bắt buộc nào của thông tin giấy phép.
   - Màn hình chi tiết bài hiển thị đủ các trường; có liên kết mở trang nguồn/giấy phép.
   - Given giấy phép **không cho phép dùng thương mại/kiếm tiền**, Then hiển thị cảnh báo rõ trước khi chèn (không chặn).
   - Given giấy phép **cần ghi công**, Then app **tự sinh dòng ghi công** theo mẫu nguồn yêu cầu (nếu nguồn có mẫu) hoặc mẫu mặc định: `Nhạc: <tên bài> – <nghệ sĩ> (<nguồn>, <loại giấy phép>) <đường dẫn>`; có nút **sao chép**.
   - **Ghi công theo dự án:** dự án tự ghi nhận các bài cần ghi công đang được dùng (kể cả qua F-055 thay nhạc); có màn hình "ghi công của dự án" gộp tất cả dòng ghi công, sao chép một lần. Bài bị xoá khỏi dự án thì bị bỏ khỏi danh sách ghi công.
   - Given export dự án có bài cần ghi công, Then sau khi export xong hiển thị nhắc "Video dùng nhạc cần ghi công" kèm nút sao chép (tắt được nhắc trong cài đặt).
   - Thông tin giấy phép được **lưu cùng bài** tại thời điểm tải (để còn bằng chứng nếu nguồn đổi điều khoản sau này).
7. **Nguồn nhạc — ràng buộc bắt buộc**
   - Chỉ dùng nguồn có **API hoặc điều khoản cho phép** ứng dụng bên thứ ba hiển thị và tải nhạc; **không cào (scrape)** nền tảng không cho phép.
   - Tuân thủ điều kiện của nguồn (ví dụ yêu cầu hiển thị tên nguồn, giới hạn số lượt gọi, khoá API không lộ trong app — Dev BE quyết cách).
   - Danh mục có thể từ một hoặc nhiều nguồn; mỗi bài ghi rõ nguồn.
8. **Quyền riêng tư**: chỉ gửi truy vấn tìm kiếm/lọc lên máy chủ, không gửi media của người dùng (NFR-06).
9. **Kho nhạc nội bộ (nếu chọn phương án này — Q-18)**
   - Có vai trò **quản lý kho** (thành viên team được chỉ định): thêm bài (file âm thanh theo F-002 + đủ các trường thông tin giấy phép bắt buộc ở mục Thuật ngữ), sửa thông tin, gỡ bài. Bài thiếu trường bắt buộc không được đưa lên kho (mục 6).
   - Thành viên khác chỉ duyệt/nghe thử/tải (mục 1–5).
   - Given quản lý kho gỡ bài, Then bài đã tải trên máy thành viên vẫn dùng được, đánh dấu "không còn trên kho" (như trường hợp nguồn gỡ bài).
   - Cách quản lý kho (trong app hay công cụ riêng), nơi lưu trữ, xác thực thành viên: Dev BE/DevOps quyết. Yêu cầu tối thiểu: chỉ thành viên team truy cập được kho.
10. **Danh sách nhạc bị cấm + nhật ký nguồn dùng chung** (chủ dự án chốt 2026-12-05 — Q-31; đặc tả ở F-058 mục 7)
   - Dịch vụ nội bộ phục vụ F-059 cũng là nơi **đồng bộ** danh sách nhạc bị cấm và nhật ký nguồn nhạc giữa các máy trong team (F-058 mục 7, giai đoạn 2).
   - Given một bài trên thư viện online/kho nội bộ trùng với bài trong danh sách cấm dùng chung (tên + nghệ sĩ hoặc dấu vân tay nội dung), Then bài hiển thị nhãn **"bị cấm — đã bị khiếu nại"** và **không tải/không chèn được** (mặc định), kèm lý do (nền tảng, ngày).
   - Bài tải từ F-059 tự ghi vào **nhật ký nguồn dùng chung** (nguồn, đường dẫn, ngày tải) — không cần người dùng nhập.
   - Given quản lý kho nội bộ đánh dấu một bài trên kho là bị khiếu nại, Then bài vào danh sách cấm dùng chung (đồng bộ tới mọi máy theo F-058 mục 7) — *đề xuất BA*.
   - *(Đã chốt 2026-12-05 — Q-F058-1)* **Gỡ cấm:** **mọi người dùng** (không chỉ quản lý kho) gỡ cấm được một bài trong danh sách cấm dùng chung, thao tác trong app (F-058 mục 7a). Trạng thái hợp nhất theo **thay đổi mới nhất thắng** (F-058 mục 7b), có lịch sử (mục 7c). Given bản ghi mới nhất của một bài là "đã gỡ cấm", Then trên thư viện online/kho nội bộ bài **bỏ nhãn "bị cấm"** và tải/chèn lại được (nếu bài vẫn còn trên nguồn/kho).
   - Gỡ cấm trong danh sách dùng chung **không** đưa lại bài lên kho nếu quản lý kho đã gỡ bài khỏi kho (mục 9) — hai việc độc lập.

## Quy tắc nghiệp vụ & giới hạn
- App hiển thị thông tin giấy phép **theo dữ liệu của nguồn**, không đưa ra tư vấn pháp lý; lưu ý chung F-055 mục 8 vẫn áp dụng.
- Tối thiểu danh mục (đề xuất, khi phát hành): ≥ **500 bài**, trong đó ≥ **50%** được dùng kiếm tiền — điều chỉnh theo kết quả khảo sát Q-18.

## Trường hợp biên & lỗi
- Nguồn gỡ bài sau khi người dùng đã tải: bài đã tải vẫn dùng được, giữ thông tin giấy phép đã lưu, đánh dấu "không còn trên nguồn".
- Nguồn đổi điều khoản: không tự thay đổi bài đã tải; bài mới theo điều khoản mới.
- Nguồn không phản hồi/vượt giới hạn gọi: báo lỗi thân thiện, gợi ý dùng Nhạc của tôi.
- Dung lượng thiết bị đầy khi tải: dừng, báo rõ, không tạo mục hỏng.

## Ngoài phạm vi
- Nhạc trả phí/mua bản quyền trong app; nhận diện bài hát (Q-17).

## Phụ thuộc
- F-058 (Nhạc của tôi — nơi lưu bài đã tải; danh sách cấm + nhật ký nguồn dùng chung — mục 7), F-055 (bộ chọn nhạc thay thế), F-018 (nhạc nền), F-023 (nhắc ghi công sau export), dịch vụ cloud `services/` (nếu tự dựng kho/proxy nguồn), F-048 (dùng chung hạ tầng thư viện tài nguyên).

## Câu hỏi mở
- Q-18 (chung, cập nhật 2026-12-04): Nguồn nhạc là **kho nội bộ do team tự quản lý** (đề xuất BA, phù hợp app nội bộ), nguồn bên thứ ba có API, hay cả hai? Ai trong team quản lý kho? Ngưỡng danh mục ≥ 500 bài (Quy tắc nghiệp vụ) có còn phù hợp với kho nội bộ không?
- Q-12 (đã có): nguồn thư viện tài nguyên và bản quyền — F-059 là phần nhạc của câu hỏi này.
- *(Đã chốt 2026-12-05)* Q-31: danh sách nhạc bị cấm + nhật ký nguồn dùng chung cả team; dịch vụ nội bộ của F-059 dùng để đồng bộ (mục 10, F-058 mục 7).
- *(Đã chốt 2026-12-05)* Q-F058-1: mọi người dùng gỡ cấm được; hợp nhất theo thay đổi mới nhất thắng (mục 10, F-058 mục 7a–7c).
