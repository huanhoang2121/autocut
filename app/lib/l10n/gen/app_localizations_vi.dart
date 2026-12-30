// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'Autocut';

  @override
  String get navProjects => 'Dự án';

  @override
  String get navDownloads => 'Tải về';

  @override
  String get navMyMusic => 'Nhạc của tôi';

  @override
  String get navBannedWords => 'Từ cấm & dữ liệu học';

  @override
  String get navTalkshowAuto => 'Tự dựng talkshow';

  @override
  String get navSettings => 'Cài đặt';

  @override
  String internalBuild(String version) {
    return 'Bản nội bộ $version';
  }

  @override
  String get searchProjects => 'Tìm dự án (không dấu được)';

  @override
  String get importPackage => 'Nhập gói…';

  @override
  String get newProject => 'Dự án mới';

  @override
  String get creatorLabel => 'Creator';

  @override
  String get creatorNone => 'Không gắn';

  @override
  String get importFromLink => 'Nhập từ link';

  @override
  String get importFromLinkHint => 'tối đa 20 link, mỗi dòng một link';

  @override
  String get pasteLinkHint => 'Dán link video YouTube của kênh team…';

  @override
  String get linkRightsNotice =>
      'Chỉ video thuộc kênh creator team đang edit hoặc team có quyền dùng.';

  @override
  String get analyze => 'Phân tích';

  @override
  String get dropFilesTitle => 'Kéo tệp vào đây';

  @override
  String get dropFilesDescription => 'Tạo dự án 9:16 và nhập luôn';

  @override
  String get chooseFiles => 'Chọn tệp…';

  @override
  String get recent => 'Gần đây';

  @override
  String projectCount(int count) {
    return '$count dự án';
  }

  @override
  String get noProjectsTitle => 'Chưa có dự án nào';

  @override
  String get noProjectsDescription =>
      'Chọn một tỉ lệ ở trên để tạo dự án đầu tiên.';

  @override
  String get downloadsTitle => 'Tải về';

  @override
  String get noDownloads => 'Chưa có mục tải nào';

  @override
  String get themeDark => 'Tối';

  @override
  String get themeLight => 'Sáng';

  @override
  String get toggleTheme => 'Đổi theme sáng/tối';

  @override
  String get backToProjects => 'Dự án';

  @override
  String get savedJustNow => 'Đã lưu · vừa xong';

  @override
  String get undo => 'Hoàn tác';

  @override
  String get redo => 'Làm lại';

  @override
  String get export => 'Xuất';

  @override
  String get railMedia => 'Media';

  @override
  String get railMusic => 'Nhạc';

  @override
  String get railText => 'Chữ';

  @override
  String get railSubtitles => 'Phụ đề';

  @override
  String get railRegions => 'Vùng';

  @override
  String get railBannedWords => 'Từ cấm';

  @override
  String get mediaPanelTitle => 'Media';

  @override
  String get importMedia => 'Nhập tệp';

  @override
  String get mediaPanelEmpty => 'Chưa có media. Nhập tệp hoặc kéo thả vào đây.';

  @override
  String get previewLabel => 'Preview';

  @override
  String get inspectorEmpty => 'Chọn clip hoặc vùng để xem thuộc tính';

  @override
  String get play => 'Phát';

  @override
  String get pause => 'Tạm dừng';

  @override
  String get toStart => 'Về đầu';

  @override
  String get toEnd => 'Tới cuối';

  @override
  String get prevFrame => 'Lùi 1 khung';

  @override
  String get nextFrame => 'Tiến 1 khung';

  @override
  String get toolSelect => 'Chọn';

  @override
  String get toolMuteWord => 'Tắt tiếng từ';

  @override
  String get toolMusicRegion => 'Vùng nhạc';

  @override
  String get actionSplit => 'Cắt';

  @override
  String get actionDelete => 'Xoá';

  @override
  String get actionDuplicate => 'Nhân bản';

  @override
  String get snap => 'Snap';

  @override
  String get zoomIn => 'Phóng to';

  @override
  String get zoomOut => 'Thu nhỏ';

  @override
  String get trackMain => 'Chính';

  @override
  String get trackAudio => 'Âm 1';

  @override
  String get trackText => 'Chữ 1';

  @override
  String get trackSubtitle => 'Phụ đề';

  @override
  String get trackOverlay => 'Lớp 1';

  @override
  String get timelineEmpty => 'Timeline — kéo media vào đây (FE-6)';

  @override
  String get overviewBar => 'Thanh tổng quan';

  @override
  String get exportTitle => 'Xuất video';

  @override
  String get exportFileName => 'Tên tệp';

  @override
  String get exportFolder => 'Thư mục';

  @override
  String get exportResolution => 'Độ phân giải';

  @override
  String get exportFps => 'Khung/giây';

  @override
  String get exportQuality => 'Chất lượng';

  @override
  String get qualityLow => 'Thấp';

  @override
  String get qualityRecommended => 'Khuyến nghị';

  @override
  String get qualityHigh => 'Cao';

  @override
  String get exportEncoder => 'Bộ mã hoá';

  @override
  String get encoderFast => 'Nhanh (phần cứng)';

  @override
  String get encoderFastDescription =>
      'Mặc định. Dùng bộ mã hoá của máy, xuất nhanh nhất.';

  @override
  String get encoderQuality => 'Chất lượng cao (chậm hơn)';

  @override
  String get encoderQualityDescription =>
      'Giữ chi tiết tốt hơn ở cùng dung lượng. Xuất lâu hơn.';

  @override
  String get preflightTitle => 'Kiểm tra trước khi xuất';

  @override
  String get preflightPlaceholder => 'Danh sách kiểm tra sẽ có ở FE-9.';

  @override
  String get cancel => 'Huỷ';

  @override
  String get engineLoading => 'Đang khởi động engine…';

  @override
  String engineError(String message) {
    return 'Không khởi động được engine: $message';
  }

  @override
  String get engineFakeBadge => 'Engine giả';

  @override
  String trackAudioN(int n) {
    return 'Âm $n';
  }

  @override
  String trackOverlayN(int n) {
    return 'Lớp $n';
  }

  @override
  String trackTextN(int n) {
    return 'Chữ $n';
  }

  @override
  String get muteTrack => 'Tắt tiếng track';

  @override
  String selectedCount(int n) {
    return 'Đã chọn $n';
  }

  @override
  String get zoomFit => 'Vừa khung';

  @override
  String defaultProjectName(String date) {
    return 'Dự án $date';
  }

  @override
  String duplicateName(String name) {
    return '$name (bản sao)';
  }

  @override
  String get menuOpen => 'Mở';

  @override
  String get menuRename => 'Đổi tên';

  @override
  String get menuDuplicate => 'Nhân bản';

  @override
  String get menuDelete => 'Xoá…';

  @override
  String get projectMenu => 'Tuỳ chọn dự án';

  @override
  String get renameTitle => 'Đổi tên dự án';

  @override
  String get nameEmptyError => 'Tên dự án không được để trống';

  @override
  String get save => 'Lưu';

  @override
  String get deleteTitle => 'Xoá dự án?';

  @override
  String deleteMessage(String name) {
    return 'Xoá \"$name\"? Tệp media gốc trên máy không bị xoá.';
  }

  @override
  String get delete => 'Xoá';

  @override
  String get timeJustNow => 'vừa xong';

  @override
  String timeMinutesAgo(int n) {
    return '$n phút trước';
  }

  @override
  String timeHoursAgo(int n) {
    return '$n giờ trước';
  }

  @override
  String timeYesterday(String time) {
    return 'Hôm qua $time';
  }

  @override
  String get projectNeedsUpdate => 'Cần cập nhật app';

  @override
  String get projectUnreadable => 'Không đọc được dự án';

  @override
  String get sampleClips => 'Thêm 10 clip mẫu';

  @override
  String get sampleClipsPerf => 'Thêm 200 clip mẫu';

  @override
  String get sampleHint => 'Engine giả: dùng clip mẫu để thử timeline nhanh.';

  @override
  String projectOpenError(String message) {
    return 'Không mở được dự án: $message';
  }

  @override
  String actionFailed(String code) {
    return 'Không thực hiện được thao tác ($code)';
  }

  @override
  String projectsLoadError(String message) {
    return 'Không đọc được danh sách dự án: $message';
  }

  @override
  String get mediaSearchHint => 'Tìm trong media (không dấu cũng được)';

  @override
  String get mediaInUse => 'Đang dùng';

  @override
  String get mediaKindVideo => 'Video';

  @override
  String get mediaKindImage => 'Ảnh';

  @override
  String get mediaKindAudio => 'Âm thanh';

  @override
  String get mediaOffline => 'Thiếu tệp';

  @override
  String get mediaAddToTimeline => 'Thêm vào timeline';

  @override
  String get mediaNoMatch => 'Không có media khớp';

  @override
  String importing(int done, int total) {
    return 'Đang nhập $done/$total';
  }

  @override
  String importResultAdded(int n) {
    return 'Đã nhập $n tệp';
  }

  @override
  String importResultReusedOne(String name) {
    return 'Media đã có trong dự án: $name';
  }

  @override
  String importResultReused(int n) {
    return '$n media đã có trong dự án';
  }

  @override
  String importResultFailed(int n) {
    return '$n tệp không nhập được';
  }

  @override
  String importOverLimit(int n) {
    return 'Chỉ import được 200 file một lần — đã bỏ qua $n file';
  }

  @override
  String importCancelled(int n) {
    return 'Đã huỷ nhập — giữ $n tệp đã xong';
  }

  @override
  String get importErrUnsupported => 'Định dạng không hỗ trợ';

  @override
  String get importErrCorrupt => 'Tệp hỏng';

  @override
  String get importErrDrm => 'Tệp được bảo vệ';

  @override
  String get importErrNotFound => 'Không tìm thấy tệp';

  @override
  String get importErrRead => 'Không đọc được tệp';

  @override
  String get importFailuresHide => 'Ẩn';

  @override
  String get importSourceLibrary => 'Thư viện ảnh';

  @override
  String get importSourceFiles => 'Tệp';

  @override
  String get permissionPhotosTitle => 'Cần quyền truy cập ảnh';

  @override
  String get permissionPhotosBody =>
      'Autocut cần quyền đọc thư viện ảnh để nhập video. Mở Cài đặt › Autocut › Ảnh và chọn \"Tất cả ảnh\" hoặc \"Ảnh được chọn\" (chỉ những ảnh được chọn mới hiện).';

  @override
  String get gotIt => 'Đã hiểu';

  @override
  String get emptyEditorDrop => 'Kéo tệp vào đây để bắt đầu';

  @override
  String get emptyEditorFormats =>
      'Video MP4/MOV/MKV/FLV · ảnh · âm thanh, tối đa 200 tệp';

  @override
  String get dropToImport => 'Thả để nhập vào kho media';

  @override
  String get dropToTimeline => 'Thả để thêm vào timeline tại playhead';

  @override
  String get clipKindVideo => 'Clip video';

  @override
  String get clipKindImage => 'Clip ảnh';

  @override
  String get clipKindAudio => 'Clip âm thanh';

  @override
  String get trackMainLong => 'Track chính';

  @override
  String inspectorDuration(String duration) {
    return 'dài $duration';
  }

  @override
  String inspectorSource(String size) {
    return 'nguồn $size';
  }

  @override
  String get tabPicture => 'Hình';

  @override
  String get tabAudio => 'Âm thanh';

  @override
  String get frameLabel => 'Khung';

  @override
  String get fitContain => 'Vừa khung';

  @override
  String get fitFill => 'Lấp đầy';

  @override
  String get positionLabel => 'Vị trí';

  @override
  String get scaleLabel => 'Phóng';

  @override
  String get rotationLabel => 'Xoay';

  @override
  String get rotate90 => '90°';

  @override
  String get flipLabel => 'Lật';

  @override
  String get flipHorizontal => 'Ngang';

  @override
  String get flipVertical => 'Dọc';

  @override
  String get cropLabel => 'Crop';

  @override
  String get cropNone => 'Chưa crop';

  @override
  String get cropOpen => 'Crop…';

  @override
  String get opacityLabel => 'Độ đục';

  @override
  String get resetTransform => 'Đặt lại';

  @override
  String get applyToMainTrack => 'Áp cho mọi clip track chính';

  @override
  String appliedToClips(int n) {
    return 'Đã áp cho $n clip';
  }

  @override
  String get undoAction => 'Hoàn tác';

  @override
  String get volumeLabel => 'Âm lượng';

  @override
  String get volumeHint => '0–400% · 400% ≈ +12 dB';

  @override
  String get volumeReset => 'Về 100%';

  @override
  String get muteLabel => 'Tắt tiếng';

  @override
  String muteKeeps(int percent) {
    return 'Bật lại vẫn giữ $percent%';
  }

  @override
  String muteMixed(int n, int total) {
    return '$n/$total đang tắt';
  }

  @override
  String get detachAudio => 'Tách âm thanh ra track riêng';

  @override
  String get detachAudioHint =>
      'Tạo clip âm cùng vị trí, tốc độ, âm lượng; clip video thành im lặng.';

  @override
  String get detachNoAudio => 'Clip không có âm thanh';

  @override
  String get detachAlready => 'Đây là âm đã tách';

  @override
  String get valuesDiffer => 'Giá trị khác nhau';

  @override
  String get multiPictureHint => 'Chọn 1 clip để chỉnh hình';

  @override
  String get chipMuted => 'Đã tắt tiếng';

  @override
  String get outsideFrame => 'Ngoài khung';

  @override
  String get previewHint =>
      'Kéo để di chuyển · kéo góc để phóng · Alt tạm tắt hút';

  @override
  String get previewHintTouch =>
      'Kéo 1 ngón: di chuyển · chụm: phóng · xoay 2 ngón: xoay';

  @override
  String get snapCenterH => 'Căn giữa ngang';

  @override
  String get snapCenterV => 'Căn giữa dọc';

  @override
  String get snapEdgeLeft => 'Mép trái';

  @override
  String get snapEdgeRight => 'Mép phải';

  @override
  String get snapEdgeTop => 'Mép trên';

  @override
  String get snapEdgeBottom => 'Mép dưới';

  @override
  String get cropFree => 'Tự do';

  @override
  String get cropOriginal => 'Gốc';

  @override
  String cropKeep(int w, int h, int sw, int sh) {
    return 'Vùng giữ $w × $h px · nguồn $sw × $sh';
  }

  @override
  String get cropReset => 'Đặt lại crop';

  @override
  String get cropDone => 'Xong';

  @override
  String get menuMute => 'Tắt tiếng';

  @override
  String get menuUnmute => 'Bật tiếng';

  @override
  String get menuVolume => 'Âm lượng…';

  @override
  String get menuPicture => 'Hình…';

  @override
  String get toolVolume => 'Âm lượng';

  @override
  String get toolDetach => 'Tách âm';

  @override
  String get toolPicture => 'Hình';

  @override
  String get toolMedia => 'Media';

  @override
  String get toolSpeed => 'Tốc độ';

  @override
  String get closeLabel => 'Đóng';

  @override
  String get errClipTooShort => 'Đoạn quá ngắn';

  @override
  String get errNoClipAtPlayhead => 'Không có clip tại playhead';

  @override
  String get errNoAudio => 'Clip không có âm thanh';

  @override
  String get errAlreadyDetached => 'Âm thanh đã được tách';

  @override
  String get errCropTooSmall => 'Vùng crop tối thiểu 5% mỗi chiều';

  @override
  String get errNotImplemented => 'Engine hiện tại chưa hỗ trợ thao tác này';

  @override
  String get errProjectLocked => 'Dự án đang mở ở cửa sổ khác';

  @override
  String get importErrNotImplemented =>
      'Engine chưa đọc được media (bản chưa có FFmpeg)';

  @override
  String get exportFolderChange => 'Đổi…';

  @override
  String get exportFolderPick => 'Chọn thư mục xuất';

  @override
  String exportFileInfo(String size, String bytes) {
    return '$size · MP4 H.264 · AAC 48 kHz · ≈ $bytes';
  }

  @override
  String get exportEstimating => 'Đang ước tính dung lượng…';

  @override
  String exportNameTaken(String name) {
    return 'Đã có tệp trùng tên — sẽ lưu thành $name';
  }

  @override
  String get exportNameInvalid => 'Tên tệp không hợp lệ';

  @override
  String get encoderHwUnavailable =>
      'Máy này không có bộ mã hoá phần cứng hỗ trợ cấu hình đã chọn.';

  @override
  String get encoderSwUnavailable =>
      'Bản dựng này không có bộ mã hoá phần mềm (x264).';

  @override
  String get encoderAutoSelected =>
      'Được chọn tự động cho lần xuất này. Cài đặt mặc định không đổi.';

  @override
  String encoderSlowEta(String time) {
    return 'Ước tính khoảng $time (chế độ chậm)';
  }

  @override
  String preflightOffline(String n, String names) {
    return '$n clip thiếu tệp: $names';
  }

  @override
  String get preflightOfflineDetail =>
      'Đoạn đó sẽ xuất ra khung đen và im lặng.';

  @override
  String get preflightOfflineAccept => 'Vẫn xuất';

  @override
  String get preflightOk => 'Không có gì cần chú ý';

  @override
  String get preflightLoading => 'Đang kiểm tra…';

  @override
  String exportDiskFree(String drive, String free) {
    return 'Ổ $drive còn $free · máy không ngủ khi xuất';
  }

  @override
  String exportDiskLow(String drive, String free, String need) {
    return 'Ổ $drive chỉ còn $free, cần khoảng $need';
  }

  @override
  String get exportEmptyTooltip => 'Thêm clip vào track chính để xuất';

  @override
  String get exportRunningTitle => 'Đang xuất…';

  @override
  String get exportEncoding => 'Đang mã hoá';

  @override
  String get exportEncodingSoftware => 'Đang mã hoá (phần mềm)';

  @override
  String exportEta(String time) {
    return 'còn ~$time';
  }

  @override
  String get exportLockedNote =>
      'Chỉnh sửa tạm khoá trong lúc xuất. Máy sẽ không ngủ.';

  @override
  String get exportCancelRun => 'Huỷ xuất';

  @override
  String get exportCancelTitle => 'Huỷ xuất?';

  @override
  String get exportCancelBody =>
      'Tệp đang xuất dở sẽ bị xoá. Dự án không thay đổi.';

  @override
  String get exportContinue => 'Tiếp tục xuất';

  @override
  String get encoderSoftwareLabel => 'Phần mềm (Chất lượng cao)';

  @override
  String exportFallbackRuntime(String pct) {
    return 'Bộ mã hoá phần cứng gặp lỗi ở $pct% — app đã tự chuyển sang bộ mã hoá phần mềm và xuất lại từ đầu. Chậm hơn, chất lượng không giảm.';
  }

  @override
  String get exportFallbackInit =>
      'Bộ mã hoá phần cứng gặp lỗi khi khởi động — app đã tự chuyển sang bộ mã hoá phần mềm. Chậm hơn, chất lượng không giảm.';

  @override
  String get exportDoneTitle => 'Đã xuất xong';

  @override
  String exportDoneInfo(String file, String size, String time) {
    return '$file · $size · mất $time';
  }

  @override
  String get exportDoneFallback =>
      'Lần này đã xuất bằng bộ mã hoá phần mềm vì bộ mã hoá phần cứng gặp lỗi. Nếu lặp lại, chọn sẵn \"Chất lượng cao\".';

  @override
  String get exportOpenFile => 'Mở tệp';

  @override
  String get exportOpenFolder => 'Mở thư mục';

  @override
  String get exportBackToEdit => 'Quay lại dựng';

  @override
  String get exportFailedTitle => 'Không xuất được';

  @override
  String get exportFailedNote =>
      'Tệp dở đã được xoá; dự án không bị ảnh hưởng.';

  @override
  String get exportChangeFolder => 'Đổi thư mục';

  @override
  String get exportRetry => 'Thử lại';

  @override
  String get exportErrDiskFull => 'Ổ đĩa đã hết dung lượng.';

  @override
  String get exportErrIo => 'Không ghi được tệp vào thư mục đã chọn.';

  @override
  String get exportErrEncoder =>
      'Bộ mã hoá không xuất được video với cấu hình này.';

  @override
  String get exportErrGpu => 'Không dùng được card đồ hoạ để dựng video.';

  @override
  String get exportErrBusy => 'Đang có một lần xuất khác chạy.';

  @override
  String get exportErrUnsupported => 'Máy này không hỗ trợ cấu hình đã chọn.';

  @override
  String get exportErrNotImplemented =>
      'Engine trên nền tảng này chưa xuất được video.';

  @override
  String durationSeconds(String s) {
    return '$s giây';
  }

  @override
  String durationMinutes(String m, String s) {
    return '$m phút $s giây';
  }

  @override
  String get addTitle => 'Thêm tiêu đề';

  @override
  String get titleDefault => 'Nhập tiêu đề';

  @override
  String get tabText => 'Chữ';

  @override
  String get clipKindTitle => 'Tiêu đề';

  @override
  String get titleContent => 'Nội dung (tối đa 2 dòng)';

  @override
  String get titleTooLong => 'Chữ tiêu đề dài — nên rút gọn';

  @override
  String get titleEmpty => 'Tiêu đề không được để trống';

  @override
  String get errTextTooLong => 'Chữ quá dài (tối đa 1000 ký tự)';

  @override
  String get errTrackLimit => 'Đã đạt số track tối đa';

  @override
  String get errFontNotFound => 'Không tìm thấy font trên máy này';

  @override
  String get fontLabel => 'Font';

  @override
  String get weightLabel => 'Độ đậm';

  @override
  String get menuFont => 'Font…';

  @override
  String get fontPickerTitle => 'Chọn font';

  @override
  String get fontSearchHint => 'Tìm font — gõ tên, không cần dấu';

  @override
  String get fontPreviewLabel => 'Xem trước';

  @override
  String get fontPreviewSample => 'Câu mẫu';

  @override
  String get fontPreviewText => 'Chữ đang chọn';

  @override
  String get fontGroupRecent => 'Gần đây';

  @override
  String get fontGroupBold => 'Đậm dày · tiêu đề';

  @override
  String get fontGroupSans => 'Không chân';

  @override
  String get fontGroupSerif => 'Có chân';

  @override
  String get fontGroupHand => 'Viết tay';

  @override
  String get fontGroupDecor => 'Trang trí · gothic';

  @override
  String get fontSystemScanning => 'Đang quét font trên máy…';

  @override
  String get fontRescan => 'Làm mới';

  @override
  String get fontRescanning => 'Đang quét…';

  @override
  String get fontSystemError => 'Không đọc được font trên máy';

  @override
  String get fontAppError => 'Không đọc được font của app';

  @override
  String get retry => 'Thử lại';

  @override
  String get fontClearSearch => 'Xoá tìm';

  @override
  String get fontSourceApp => 'App';

  @override
  String get fontSourceSystem => 'Máy';

  @override
  String get fontNoVietnamese => 'Ă! Thiếu dấu';

  @override
  String get fontReplaced => '⇄ Font thay thế';

  @override
  String get fontReplacedNote =>
      'Mở trên máy có font gốc sẽ tự hiện lại đúng font.';

  @override
  String get fontOneWeight => 'Font chỉ có 1 độ đậm';

  @override
  String get fontKeysHint => '↑↓ thử · Enter chọn · Esc huỷ';

  @override
  String get fontDone => 'Xong';

  @override
  String get missingGlyphTitle => 'Font thiếu chữ có dấu tiếng Việt';

  @override
  String get missingGlyphOther => 'Chọn font khác';

  @override
  String get missingGlyphUse => 'Vẫn dùng';

  @override
  String get missingFontsView => 'Xem';

  @override
  String get missingFontsTitle => 'Font trong dự án không có trên máy';

  @override
  String get weight100 => 'Rất mảnh';

  @override
  String get weight200 => 'Mảnh hơn';

  @override
  String get weight300 => 'Mảnh';

  @override
  String get weight400 => 'Thường';

  @override
  String get weight500 => 'Vừa';

  @override
  String get weight600 => 'Đậm vừa';

  @override
  String get weight700 => 'Đậm';

  @override
  String get weight800 => 'Rất đậm';

  @override
  String get weight900 => 'Đen';

  @override
  String fontGroupApp(int n) {
    return 'Font của app · $n';
  }

  @override
  String fontGroupSystem(int n) {
    return 'Font trên máy · $n';
  }

  @override
  String fontWeights(int n) {
    return '$n độ đậm';
  }

  @override
  String fontNoResult(String q) {
    return 'Không có font nào tên “$q”';
  }

  @override
  String fontTrying(String font) {
    return 'Đang thử: $font';
  }

  @override
  String fontWeightChanged(int from, int to) {
    return 'Đã đổi độ đậm $from → $to (font không có $from)';
  }

  @override
  String missingGlyphBody(String font) {
    return 'Font “$font” không có đủ chữ có dấu tiếng Việt. Các chữ bị thiếu có thể hiện sai hoặc thành ô trống trong video.';
  }

  @override
  String missingFontsNotice(int n, String names, int m) {
    return 'Dự án dùng $n font không có trên máy này: $names — $m lớp chữ đang hiển thị bằng font thay thế';
  }

  @override
  String missingFontsLayers(int m) {
    return '$m lớp chữ';
  }

  @override
  String get aiTitle => 'Kênh điều khiển cho AI';

  @override
  String get aiIntro =>
      'Cho trợ lý AI hoặc script trên chính máy này đọc và sửa dự án đang mở. Mọi thay đổi hiện ngay và hoàn tác được.';

  @override
  String get aiModeOff => 'Tắt';

  @override
  String get aiModeRead => 'Chỉ đọc';

  @override
  String get aiModeEdit => 'Đọc và sửa';

  @override
  String get aiPrivacy =>
      'Trợ lý AI bạn kết nối có thể gửi dữ liệu đọc được (tên clip, phụ đề, ảnh chụp preview) tới dịch vụ của nó — chỉ kết nối trợ lý bạn tin cậy.';

  @override
  String get aiStarting => 'Đang bật…';

  @override
  String aiOn(int n) {
    return 'Đang bật · $n kết nối';
  }

  @override
  String aiFailed(String error) {
    return 'Không bật được: $error';
  }

  @override
  String get aiAskOnConnect => 'Hỏi khi có kết nối mới';

  @override
  String get aiToken => 'Mã truy cập';

  @override
  String get aiTokenHint =>
      'Công cụ autocut trên máy này tự đọc mã. Chỉ cần tới khi tự viết công cụ khác.';

  @override
  String get aiShow => 'Hiện';

  @override
  String get aiHide => 'Ẩn';

  @override
  String get aiCopy => 'Sao chép';

  @override
  String get aiCopied => 'Đã sao chép';

  @override
  String get aiNewToken => 'Tạo mã mới';

  @override
  String get aiConnectHow => 'Kết nối';

  @override
  String get aiConnectClaude => 'Claude Code — chạy một lần trong terminal:';

  @override
  String get aiConnectJson => 'Trợ lý khác hỗ trợ MCP — cấu hình:';

  @override
  String get aiConnectCli => 'Script — thử trong terminal:';

  @override
  String aiCliMissing(String path) {
    return 'Bản app này chưa kèm công cụ autocut ($path).';
  }

  @override
  String get aiLog => 'Nhật ký';

  @override
  String get aiLogEmpty => 'Chưa có lệnh nào';

  @override
  String get aiLogExport => 'Xuất nhật ký…';

  @override
  String aiLogExported(String path) {
    return 'Đã lưu $path';
  }

  @override
  String aiActive(String names) {
    return 'AI đang điều khiển: $names';
  }

  @override
  String get aiDisconnect => 'Ngắt kết nối';

  @override
  String aiExporting(String name, int percent) {
    return 'AI đang xuất $name · $percent%';
  }

  @override
  String get aiExportFallback => 'bộ mã hoá phần cứng lỗi, đang dùng phần mềm';

  @override
  String aiConfirmTitle(String client) {
    return '$client muốn:';
  }

  @override
  String get aiConfirmConnect => 'Kết nối với Autocut';

  @override
  String aiConfirmDelete(int n, String duration, int percent) {
    return 'Xoá $n clip ($duration, $percent% thời lượng)';
  }

  @override
  String aiConfirmAspect(String value) {
    return 'Đổi tỉ lệ khung hình sang $value';
  }

  @override
  String aiConfirmFps(String value) {
    return 'Đổi tốc độ khung hình sang $value';
  }

  @override
  String get aiConfirmRelink =>
      'Liên kết lại media với file có thời lượng khác (clip có thể bị cắt ngắn)';

  @override
  String aiConfirmOpen(String value) {
    return 'Đóng dự án hiện tại và mở “$value”';
  }

  @override
  String aiConfirmClose(String value) {
    return 'Lưu và đóng dự án “$value”';
  }

  @override
  String get aiConfirmExporting => 'Video AI đang xuất dở sẽ bị dừng.';

  @override
  String get aiConfirmUndo =>
      'Có thể hoàn tác sau đó. Tự từ chối nếu không trả lời trong 60 giây.';

  @override
  String get aiConfirmTimeout => 'Tự từ chối nếu không trả lời trong 60 giây.';

  @override
  String get aiConfirmRemember => 'Cho phép loại này đến khi đóng app';

  @override
  String get aiAllow => 'Cho phép';

  @override
  String get aiDeny => 'Từ chối';

  @override
  String get subclips => 'Clip con';

  @override
  String get subclipCreate => 'Tạo clip con';

  @override
  String get subclipAutocut => 'Autocut highlight';

  @override
  String get subclipAutocutShort => 'Autocut';

  @override
  String get subclipExport => 'Xuất…';

  @override
  String get subclipExportOne => 'Xuất clip này';

  @override
  String get subclipRemove => 'Xoá clip con';

  @override
  String get subclipRemoveHint => 'Chỉ bỏ đánh dấu, timeline giữ nguyên';

  @override
  String get subclipRename => 'Đổi title';

  @override
  String get subclipTitle => 'Title';

  @override
  String get subclipTitleAuto => 'Theo chữ tiêu đề trên hình';

  @override
  String get subclipPosition => 'Vị trí';

  @override
  String get subclipDuration => 'Thời lượng';

  @override
  String get subclipStatus => 'Trạng thái';

  @override
  String get subclipEmpty => 'Chưa có clip con';

  @override
  String get subclipEmptyHint =>
      'Kéo trên dải “Clip con” của timeline (hoặc đặt điểm đầu I, điểm cuối O) rồi bấm “Tạo clip con”.';

  @override
  String get subclipStripHint => 'Kéo ở đây để chọn đoạn';

  @override
  String get subclipNeedRange => 'Chọn một đoạn trên timeline trước';

  @override
  String get subclipNotAdjacent =>
      'Chọn các clip liền nhau trên cùng một khoảng thời gian';

  @override
  String get subclipRange => 'Đoạn đang chọn';

  @override
  String get subclipRangeClear => 'Bỏ chọn đoạn';

  @override
  String subclipOverlap(String code) {
    return 'Khoảng chọn chồng lên clip con $code';
  }

  @override
  String get subclipTooShort => 'Clip con phải dài ít nhất 1 giây';

  @override
  String get subclipLimit => 'Tối đa 200 clip con trong một dự án';

  @override
  String subclipGone(String count) {
    return '$count clip con đã bị xoá vì không còn nội dung';
  }

  @override
  String get subclipLocked => 'Mã đã khoá sau lần xuất đầu';

  @override
  String get subclipUnlocked => 'Mã tạm, đổi theo thứ tự trên timeline';

  @override
  String get subclipRenumber => 'Đánh số lại theo thứ tự timeline';

  @override
  String get subclipRenumberBody =>
      'Các mã HL đã khoá sẽ đổi theo thứ tự hiện tại và không còn khớp tên file đã xuất. Không hoàn tác được.';

  @override
  String get subclipRenumberDo => 'Đánh số lại';

  @override
  String get statusNever => 'Chưa xuất';

  @override
  String get statusExported => 'Đã xuất';

  @override
  String get statusModified => 'Đã sửa sau khi xuất';

  @override
  String get statusFailed => 'Lỗi lần trước';

  @override
  String get flagNoTitle => 'Chưa có chữ tiêu đề';

  @override
  String get flagTooShort => 'Clip con ngắn hơn 1 giây';

  @override
  String get flagFontReplaced => 'Font thay thế';

  @override
  String get autocutDialogBody =>
      'Đưa đoạn này về khung highlight 9:16 (hình 16:9 ở giữa, nền đen) và đặt chữ tiêu đề. Không tự xuất.';

  @override
  String get autocutTitleLabel =>
      'Chữ tiêu đề (tối đa 2 dòng, để trống nếu chưa có)';

  @override
  String get autocutNewProjectTitle => 'Tạo dự án highlight mới?';

  @override
  String autocutNewProjectBody(String name) {
    return 'Dự án này không phải khung 9:16. Autocut sẽ tạo dự án “$name” chỉ gồm đoạn đang chọn; dự án này giữ nguyên.';
  }

  @override
  String get autocutNewProjectDo => 'Tạo và mở';

  @override
  String autocutDone(String code) {
    return 'Đã Autocut $code';
  }

  @override
  String get titleFontAll =>
      'Áp font này cho mọi chữ tiêu đề clip con trong dự án';

  @override
  String titleFontAllDone(String count) {
    return 'Đã đổi font $count chữ tiêu đề';
  }

  @override
  String get exportWhole => 'Cả dự án thành 1 file';

  @override
  String exportSubclips(String count) {
    return 'Các clip con ($count)';
  }

  @override
  String exportPickNeeded(String count) {
    return 'Cần xuất ($count)';
  }

  @override
  String exportPickAll(String count) {
    return 'Tất cả ($count)';
  }

  @override
  String get exportPickNone => 'Bỏ chọn';

  @override
  String exportPicked(String n, String total, String time) {
    return 'Đã chọn $n/$total · $time';
  }

  @override
  String get exportNameTemplate => 'Tên file';

  @override
  String exportNameTemplateHelp(String vars) {
    return 'Biến dùng được: $vars';
  }

  @override
  String exportNameUnknown(String name) {
    return 'Không có biến $name';
  }

  @override
  String exportNameUnclosed(String brace) {
    return 'Thiếu dấu ngoặc cho “$brace”';
  }

  @override
  String get exportNameNoClip =>
      'Cần có HL hoặc title trong tên file, nếu không các clip sẽ trùng tên';

  @override
  String exportNameExample(String name) {
    return 'Ví dụ: $name';
  }

  @override
  String get exportStartNumber => 'Số bắt đầu';

  @override
  String get exportLiveDate => 'Ngày live';

  @override
  String get exportLiveDateBad => 'Dạng MMDDYYYY, ví dụ 12232026';

  @override
  String exportNClips(String count) {
    return 'Xuất $count clip';
  }

  @override
  String exportNewVersion(String name) {
    return '→ lưu bản mới $name (không ghi đè)';
  }

  @override
  String exportOfflineClips(String codes) {
    return '$codes: thiếu file media, các clip này sẽ báo lỗi; clip khác vẫn xuất';
  }

  @override
  String batchTitle(String i, String n) {
    return 'Đang xuất clip $i/$n';
  }

  @override
  String batchOverall(String pct) {
    return '$pct% cả lô';
  }

  @override
  String get batchWaiting => 'Chờ';

  @override
  String get batchSkipClip => 'Huỷ clip này';

  @override
  String get batchDrop => 'Bỏ';

  @override
  String get batchCancelAll => 'Huỷ cả lô';

  @override
  String get batchCancelBody =>
      'Clip đang xuất dở sẽ bị xoá file tạm. Clip đã xong giữ nguyên file.';

  @override
  String get batchNote => 'Nội dung xuất là dự án lúc bấm Xuất.';

  @override
  String batchDone(String ok, String total) {
    return 'Đã xuất $ok/$total clip';
  }

  @override
  String batchSummary(
    String ok,
    String skipped,
    String failed,
    String cancelled,
  ) {
    return '$ok xong · $skipped bỏ qua · $failed lỗi · $cancelled huỷ';
  }

  @override
  String batchRetry(String count) {
    return 'Xuất lại các clip lỗi ($count)';
  }

  @override
  String get batchSkipped => 'Bỏ qua: đã xuất và không đổi';

  @override
  String get batchCancelled => 'Đã huỷ';

  @override
  String get batchNotRun => 'Chưa xuất: lô đã dừng';

  @override
  String get batchNameTaken =>
      'Trùng tên với file có sẵn — đổi title/mẫu tên hoặc chuyển file đi';

  @override
  String get batchMediaOffline => 'Thiếu file media trong clip này';

  @override
  String get capAuto => 'Phụ đề tự động';

  @override
  String get capAutoShort => 'Tạo tự động';

  @override
  String get capAdd => 'Thêm câu';

  @override
  String get capNewText => 'Phụ đề mới';

  @override
  String get capIntro =>
      'Nhận dạng tiếng Việt ngay trên máy, âm thanh không gửi đi đâu. Vẫn dựng tiếp được trong lúc chạy.';

  @override
  String get capScope => 'Phạm vi';

  @override
  String capScopeClips(String n) {
    return 'Clip đang chọn ($n)';
  }

  @override
  String get capScopeRange => 'Đoạn đã đánh dấu / clip con';

  @override
  String get capScopeAll => 'Toàn bộ dự án';

  @override
  String get capWords => 'Số từ mỗi câu (tối đa)';

  @override
  String capWillReplace(String n) {
    return 'Phạm vi này đã có $n câu phụ đề, sẽ được thay bằng kết quả mới.';
  }

  @override
  String capKeepEdited(String n) {
    return 'Giữ $n câu viết hoặc sửa tay';
  }

  @override
  String get capCreate => 'Tạo phụ đề';

  @override
  String get capReplaceDo => 'Thay thế';

  @override
  String get capLoading => 'Đang nạp mô hình nhận dạng…';

  @override
  String capRunning(String percent) {
    return 'Đang nhận dạng $percent';
  }

  @override
  String capRunningEta(String percent, String sec) {
    return 'Đang nhận dạng $percent · còn khoảng $sec giây';
  }

  @override
  String capDone(String n) {
    return 'Đã tạo $n câu phụ đề.';
  }

  @override
  String capStale(String n) {
    return '$n clip đã thay đổi trong lúc chạy nên chưa có phụ đề.';
  }

  @override
  String get capNoSpeech => 'Không tìm thấy lời nói trong phạm vi đã chọn.';

  @override
  String capQuestion(String q) {
    return 'Câu hỏi nghe được: “$q”';
  }

  @override
  String get capUseAsTitle => 'Đặt làm tiêu đề';

  @override
  String capModelMissing(String reason) {
    return 'Thiếu mô hình nhận dạng ($reason). Cần cài lại hoặc cập nhật app.';
  }

  @override
  String get capUnsupported => 'Thiết bị này chưa hỗ trợ phụ đề tự động.';

  @override
  String get capBusy => 'Đang có một lượt nhận dạng khác chạy.';

  @override
  String get capOverlap => 'Chỗ này đã có phụ đề khác';

  @override
  String get capNotAdjacent => 'Các câu phải nằm liền nhau';

  @override
  String get capEmpty => 'Chưa có phụ đề';

  @override
  String get capEmptyHint =>
      'Tạo tự động từ lời nói, nhập file SRT, hoặc thêm câu tại vị trí đang phát.';

  @override
  String get capImport => 'Nhập SRT';

  @override
  String get capExport => 'Xuất SRT';

  @override
  String capImportReplace(String n) {
    return 'Dự án đang có $n câu phụ đề. Nhập file sẽ thay toàn bộ.';
  }

  @override
  String capImported(String n) {
    return 'Đã nhập $n câu.';
  }

  @override
  String capImportedSkipped(String n, String bad, String lines) {
    return 'Đã nhập $n câu, bỏ qua $bad chỗ lỗi (dòng $lines).';
  }

  @override
  String get capSrtBad =>
      'File không phải SRT UTF-8 hoặc không đọc được. Phụ đề không thay đổi.';

  @override
  String capExported(String name) {
    return 'Đã lưu $name';
  }

  @override
  String get capFindReplace => 'Tìm và thay thế';

  @override
  String get capFind => 'Tìm';

  @override
  String get capReplaceWith => 'Thay bằng';

  @override
  String get capReplaceAll => 'Thay tất cả';

  @override
  String get capMatchCase => 'Phân biệt hoa thường';

  @override
  String get capIgnoreAccents => 'Bỏ qua dấu khi tìm';

  @override
  String capReplaced(String hits, String n) {
    return 'Đã thay $hits chỗ trong $n câu.';
  }

  @override
  String get capClear => 'Xoá toàn bộ phụ đề';

  @override
  String capClearBody(String n) {
    return 'Xoá $n câu phụ đề trên timeline. Hoàn tác được.';
  }

  @override
  String get capSplit => 'Tách tại con trỏ';

  @override
  String get capMerge => 'Gộp với câu sau';

  @override
  String get capEditTimes => 'Sửa thời gian';

  @override
  String get capStart => 'Bắt đầu';

  @override
  String get capEnd => 'Kết thúc';

  @override
  String get capTooWide => 'dài hơn 1 dòng, nên tách';

  @override
  String get capFontAll => 'Dùng font này cho mọi phụ đề';

  @override
  String get capEditInPanel => 'Sửa chữ trong panel Phụ đề';

  @override
  String get capWithAutocut => 'Tạo phụ đề tự động';

  @override
  String get capWithAutocutReplace =>
      'Đoạn này đã có phụ đề. Bật để tạo lại, câu sửa tay được giữ.';

  @override
  String get capCacheTitle => 'Kết quả nhận dạng đã lưu';

  @override
  String capCache(String mb) {
    return 'Đang dùng $mb MB';
  }

  @override
  String get capCacheHint =>
      'Giữ lại để tạo lại phụ đề không phải nhận dạng từ đầu.';

  @override
  String get capCacheClear => 'Xoá hết';

  @override
  String get capCacheClearBody =>
      'Xoá kết quả nhận dạng của mọi dự án. Phụ đề trên timeline không đổi; lần tạo sau phải nhận dạng lại từ đầu. Không hoàn tác được.';

  @override
  String get badScan => 'Quét từ tục';

  @override
  String get badMuteHere => 'Tắt tiếng tại đây';

  @override
  String get badIntro =>
      'Nghe lại lời nói ngay trên máy để tìm từ tục. Chưa sửa gì cho tới khi bấm che.';

  @override
  String get badLoading => 'Đang nạp mô hình nhận dạng…';

  @override
  String badRunning(String percent) {
    return 'Đang quét $percent';
  }

  @override
  String get badNone => 'Không tìm thấy từ tục nào.';

  @override
  String badFound(String n) {
    return 'Tìm thấy $n chỗ. Nghe thử các chỗ “cần xem” rồi bấm che.';
  }

  @override
  String badPending(String n) {
    return 'Tìm thấy ($n)';
  }

  @override
  String get badRisky => 'cần xem: dễ bắt nhầm';

  @override
  String get badHinted => 'chỉ nghe thấy ở lượt nghe kỹ';

  @override
  String get badSkipped => 'lần trước đã bỏ qua';

  @override
  String get badLiteral => 'cần xem: có thể nghĩa đen';

  @override
  String get badEstimated => 'mép ước lượng';

  @override
  String badApply(String n) {
    return 'Che $n chỗ';
  }

  @override
  String badApplied(String n) {
    return 'Đã che $n chỗ.';
  }

  @override
  String get badAll => 'Chọn hết';

  @override
  String get badNoneChecked => 'Bỏ chọn hết';

  @override
  String badHeavy(String range) {
    return 'Đoạn $range chửi nhiều, máy dễ bỏ sót. Nên nghe lại cả đoạn.';
  }

  @override
  String get badListen => 'Nghe thử';

  @override
  String get badEmpty => 'Chưa che chỗ nào';

  @override
  String get badEmptyHint =>
      'Quét để tìm từ tục, hoặc đặt vị trí phát vào từ cần che rồi bấm M.';

  @override
  String mutesTitle(String n) {
    return 'Đang che ($n)';
  }

  @override
  String get muteStyle => 'Cách che';

  @override
  String get muteSound => 'Tiếng “piu”';

  @override
  String get muteSilence => 'Tắt hẳn';

  @override
  String get muteReduce => 'Giảm nhỏ';

  @override
  String get muteWhich => 'Âm thay thế';

  @override
  String muteLevel(String db) {
    return 'Độ to $db dB';
  }

  @override
  String mutePercent(String percent) {
    return 'Còn $percent%';
  }

  @override
  String get soundPiu => 'Piu';

  @override
  String get soundHorn => 'Còi';

  @override
  String get soundDuck => 'Vịt';

  @override
  String get soundBoing => 'Lò xo';

  @override
  String get soundBeep => 'Bíp';

  @override
  String get muteRestyle => 'Áp cách che này cho tất cả';

  @override
  String muteRestyled(String n) {
    return 'Đã đổi $n chỗ.';
  }

  @override
  String get muteRemoveAll => 'Bỏ che tất cả';

  @override
  String muteRemoveAllBody(String n) {
    return 'Bỏ che $n chỗ trên timeline. Hoàn tác được.';
  }

  @override
  String get muteRemove => 'Bỏ che';

  @override
  String get muteLeft => 'Nới thêm một tiếng bên trái';

  @override
  String get muteRight => 'Nới thêm một tiếng bên phải';

  @override
  String get muteByHand => 'che tay';

  @override
  String get muteNoSpeech => 'Không nghe thấy tiếng nói ở đây.';

  @override
  String get muteAlready => 'Chỗ này đã che rồi.';

  @override
  String get muteTooShort => 'Đoạn che quá ngắn (tối thiểu 20 ms).';

  @override
  String get muteNoClip => 'Không có clip có tiếng tại vị trí phát.';

  @override
  String get muteWholeSound =>
      'Hiện che cả tiếng của clip (gồm nhạc/game trong đoạn đó). Tách riêng giọng sẽ có sau.';

  @override
  String get mregStart => 'Đầu';

  @override
  String get mregEnd => 'Cuối';

  @override
  String get mregMusic => 'Nhạc';

  @override
  String get mregPurpose => 'Mục đích';

  @override
  String get mregStyle => 'Kiểu';

  @override
  String get mregReduce => 'Giảm';

  @override
  String get mregLeft => 'Còn lại';

  @override
  String get mregFade => 'Fade';

  @override
  String get mregFadeNote => '0–2000 ms, nằm ngoài hai mép vùng';

  @override
  String get mregReplace => '⇄ Thay nhạc';

  @override
  String get mregListen => '▶ Nghe thử';

  @override
  String get mregListenHint => 'Nghe từ trước 2 giây đến sau 2 giây';

  @override
  String get mregOriginalHint => 'giữ để nghe gốc';

  @override
  String get mregDelete => 'Xoá vùng';

  @override
  String mregDeleteMany(String n) {
    return 'Xoá $n vùng';
  }

  @override
  String mregMany(String n) {
    return '$n vùng nhạc';
  }

  @override
  String mregManyMixed(String n) {
    return '$n vùng';
  }

  @override
  String get mregMixed =>
      'Đang chọn cả vùng nhạc và vùng từ cấm: chỉ đổi mục đích hoặc xoá được.';

  @override
  String get mregWordNote => 'Kiểu che từ cấm chỉnh ở panel Từ cấm.';

  @override
  String get mregPickOne => 'Chọn 1 vùng để thay nhạc';

  @override
  String mregOverlap(String n) {
    return 'Có $n vùng từ cấm nằm trong vùng này';
  }

  @override
  String get mregVoice =>
      'Vùng nhạc tắt cả giọng nói và tiếng game trong đoạn này. Cần giữ giọng?';

  @override
  String get mregSplit => 'Tách nhạc';

  @override
  String get mregSoon => 'Sắp có';

  @override
  String get mregReduceRisk => 'Nhạc giảm nhỏ vẫn có thể bị nền tảng nhận ra.';

  @override
  String get mregNoSound => 'Clip này không có âm thanh';

  @override
  String get mregWidened => 'Vùng nhạc tối thiểu 0,5 giây';

  @override
  String mregMerged(String n) {
    return 'Đã gộp $n vùng nhạc';
  }

  @override
  String get mregNowMuted =>
      'Đã đổi sang Tắt hẳn: vùng nhạc không dùng âm thay thế';

  @override
  String get mregNoSoundStyle => 'Vùng nhạc không dùng âm thay thế';

  @override
  String get mregNeedRange => 'Đặt điểm đầu bằng I và điểm cuối bằng O trước.';

  @override
  String get mregCreate => '♫ Tạo vùng nhạc';

  @override
  String get mregCreateNow => 'Tạo';

  @override
  String get mregToMusic => 'Đổi thành vùng nhạc';

  @override
  String get mregToWord => 'Đổi thành vùng từ cấm';

  @override
  String get mregChange => 'Đổi…';

  @override
  String get mregClear => 'Gỡ';

  @override
  String get mregLoop => 'Lặp lại cho đủ vùng';

  @override
  String get mregDrift => 'Nhạc thay thế lệch vùng';

  @override
  String get mregRealign => 'Căn lại theo vùng';

  @override
  String get mregFilterAll => 'Tất cả';

  @override
  String get mregEmpty =>
      'Chưa có vùng nhạc. Bấm G rồi kéo trên sóng âm đoạn có nhạc.';

  @override
  String get mregReplaceTitle => 'Thay nhạc';

  @override
  String mregPickerRegion(String seconds, String ms) {
    return 'Vùng $seconds s · fade $ms ms';
  }

  @override
  String get mregMySongs => 'Nhạc của tôi';

  @override
  String get mregFromClip => 'Trích từ clip…';

  @override
  String get mregOnline => 'Online · Sắp có';

  @override
  String get mregImport => 'Nhập tệp…';

  @override
  String get mregSourceNote => 'Mở bằng nguồn dùng gần nhất.';

  @override
  String get mregSongLonger => 'Dài hơn vùng';

  @override
  String mregSongShorter(String seconds) {
    return 'Ngắn hơn vùng $seconds s';
  }

  @override
  String get mregLoopFill => 'Lặp lại để lấp đủ vùng';

  @override
  String get mregTryIn => 'Nghe thử với vùng';

  @override
  String get mregUseSong => 'Dùng bài này';

  @override
  String mregReplaced(String seconds) {
    return 'Đã thay nhạc vùng $seconds s';
  }

  @override
  String get mregNoticeTitle => 'Trước khi thay nhạc';

  @override
  String get mregNoticeRisk =>
      'Tắt hoặc thay nhạc giúp giảm khả năng video bị nền tảng nhận diện nhạc bản quyền, nhưng không đảm bảo video sẽ không bị đánh dấu. Phần nhạc còn sót (kể cả khi đã giảm nhỏ) vẫn có thể bị phát hiện.';

  @override
  String get mregNoticeRights =>
      'Chỉ dùng nhạc thay thế mà bạn có quyền sử dụng. Autocut không kiểm tra bản quyền của file nhạc bạn tự thêm hoặc trích từ clip.';

  @override
  String get mregNoticeHide => 'Không hiện lại';

  @override
  String get mregNoticeOk => 'Đã hiểu';

  @override
  String get musicLoop => 'Lặp tới cuối video';

  @override
  String get errTooShortToLoop => 'Bài dưới 1 giây không lặp được';

  @override
  String get errLoopNeedsMusic =>
      'Clip đang lặp chỉ dùng được vai trò Nhạc. Tắt lặp trước khi đổi vai trò.';

  @override
  String get errNoSoundMode =>
      'Vùng nhạc chỉ tắt hẳn hoặc giảm được, không dùng âm thay thế.';

  @override
  String get errNotMusicRegion => 'Đây không phải vùng nhạc';

  @override
  String get errNoRegionMusic => 'Vùng này chưa có nhạc thay thế';

  @override
  String get errRegionGone => 'Vùng này không còn nữa';

  @override
  String get badList => 'Danh sách từ cấm';

  @override
  String get badListHint =>
      'Dùng cho mọi dự án trên máy này. So khớp không phân biệt hoa thường.';

  @override
  String get badListAdd => 'Thêm từ hoặc cụm từ (tối đa 5 tiếng)';

  @override
  String get badListRisky => 'Dễ bắt nhầm';

  @override
  String get badListRiskyHint =>
      'Từ này chỉ được đánh dấu “cần xem”, không tự chọn';

  @override
  String get badListReset => 'Về mặc định';

  @override
  String get badListResetBody =>
      'Bỏ mọi thay đổi trong danh sách từ cấm trên máy này. Không hoàn tác được.';

  @override
  String badListSpellings(String list) {
    return 'cả: $list';
  }

  @override
  String get badEntryBad =>
      'Từ không hợp lệ: chỉ dùng chữ và số, tối đa 5 tiếng.';

  @override
  String get badEntryTwice => 'Từ này đã có trong danh sách.';

  @override
  String get badListEmpty =>
      'Danh sách từ cấm đang tắt hết. Bật ít nhất một từ rồi quét lại.';

  @override
  String capShown(String text) {
    return 'hiện: $text';
  }

  @override
  String get layoutFlip => 'Lật ngang';

  @override
  String get layoutMenu => 'Bố cục nhiều vùng…';

  @override
  String get layoutLabel => 'Bố cục';

  @override
  String get layoutOpen => 'Nhiều vùng…';

  @override
  String layoutCount(String n) {
    return '$n vùng';
  }

  @override
  String get layoutTitle => 'Bố cục nhiều vùng';

  @override
  String get layoutSource => 'Khung nguồn';

  @override
  String get layoutSourceHint =>
      'Kéo chỗ trống để khoanh vùng · kéo vùng để dời · kéo mép để đổi cỡ';

  @override
  String layoutCanvas(String aspect) {
    return 'Khung $aspect';
  }

  @override
  String get layoutCanvasHint =>
      'Kéo để đặt chỗ · kéo góc để phóng · Alt tắt hút';

  @override
  String get layoutTemplates => 'Mẫu bố cục';

  @override
  String get layoutSplit11 => 'Trên–dưới đều';

  @override
  String get layoutSplit12 => 'Trên nhỏ, dưới lớn';

  @override
  String get layoutSideBySide => 'Hai người cạnh nhau';

  @override
  String get layoutPip => 'Khung nhỏ góc';

  @override
  String get layoutWhole => 'Toàn khung';

  @override
  String get layoutRegions => 'Các vùng';

  @override
  String layoutRegionN(int n) {
    return 'Vùng $n';
  }

  @override
  String get layoutEmpty =>
      'Chưa có vùng. Kéo trên khung nguồn để khoanh, hoặc chọn một mẫu.';

  @override
  String get layoutDraw => 'Vẽ vùng';

  @override
  String get layoutDrawHint => 'Vẽ được cả lên trên vùng đã có (R)';

  @override
  String get layoutFull => 'Tối đa 5 vùng mỗi clip';

  @override
  String get layoutSwap => 'Đổi chỗ 2 vùng trên';

  @override
  String get layoutRename => 'Đổi tên';

  @override
  String get layoutUp => 'Đưa lên trên';

  @override
  String get layoutDown => 'Đưa xuống dưới';

  @override
  String get layoutShow => 'Hiện vùng';

  @override
  String get layoutHide => 'Ẩn vùng';

  @override
  String get layoutRegionPart => 'Phần lấy từ khung nguồn (px)';

  @override
  String get layoutLayerPart => 'Vị trí trên khung mới';

  @override
  String get layoutRatioSlot => 'Theo ô';

  @override
  String get layoutRadius => 'Bo góc';

  @override
  String get layoutBorder => 'Viền';

  @override
  String get layoutPresets => 'Bố cục đã lưu';

  @override
  String get layoutAllCreators => 'Tất cả';

  @override
  String get layoutNoPresets => 'Chưa có bố cục nào được lưu.';

  @override
  String get layoutPresetSave => 'Lưu bố cục này';

  @override
  String get layoutPresetName => 'Tên bố cục';

  @override
  String layoutPresetSaved(String name) {
    return 'Đã lưu “$name”';
  }

  @override
  String get layoutPresetUpdate => 'Cập nhật từ clip này';

  @override
  String get layoutNameTaken => 'Creator này đã có bố cục trùng tên.';

  @override
  String layoutDeleteTitle(String name) {
    return 'Xoá bố cục “$name”?';
  }

  @override
  String get layoutDeleteBody => 'Clip đã dùng bố cục này không đổi.';

  @override
  String get layoutMayShift =>
      'Video này khác tỉ lệ với video gốc của bố cục, các vùng có thể lệch. Kiểm tra lại nhé.';

  @override
  String layoutAspectTitle(String aspect) {
    return 'Bố cục này dành cho khung $aspect';
  }

  @override
  String layoutAspectBody(String aspect) {
    return 'Dự án đang là khung $aspect. Đổi khung cả dự án, hay giữ nguyên và áp theo tỉ lệ hiện tại?';
  }

  @override
  String get layoutAspectKeep => 'Giữ khung hiện tại';

  @override
  String layoutAspectChange(String aspect) {
    return 'Đổi sang $aspect';
  }

  @override
  String get layoutOthers => 'Áp cho clip khác';

  @override
  String layoutCopySelected(String n) {
    return '$n clip đang chọn';
  }

  @override
  String get layoutCopyMain => 'Mọi clip trên track chính';

  @override
  String layoutCopied(String n, String skipped) {
    return 'Đã áp cho $n clip · bỏ qua $skipped clip không có hình';
  }

  @override
  String get layoutClear => 'Bỏ bố cục, hiện toàn khung';

  @override
  String get layoutNeedClip => 'Chọn một clip có hình trước.';

  @override
  String get layoutReplaceTitle => 'Thay vị trí và phần đã cắt của clip?';

  @override
  String get layoutReplaceBody =>
      'Bố cục nhiều vùng dùng thay cho vị trí, cỡ, xoay, lật và cắt khung hiện tại. Phần đã cắt thành vùng đầu tiên. Hoàn tác được.';

  @override
  String get layoutReplaceOk => 'Tiếp tục';

  @override
  String get tabSpeed => 'Tốc độ';

  @override
  String get menuSpeed => 'Tốc độ…';

  @override
  String get speedRange => 'Tốc độ từ 0,1x đến 100x';

  @override
  String speedLimited(String speed) {
    return 'Tối đa ${speed}x để clip còn ≥ 0,1 giây';
  }

  @override
  String get speedSlower => 'Chậm hơn';

  @override
  String get speedFaster => 'Nhanh hơn';

  @override
  String get speedKeepPitch => 'Giữ cao độ giọng';

  @override
  String get speedDistorts => 'Ngoài 0,5x–2x âm thanh có thể méo';

  @override
  String speedRepeats(String fps) {
    return 'Nguồn $fps fps: chạy chậm sẽ lặp khung hình';
  }

  @override
  String get speedFit => 'Vừa với thời lượng';

  @override
  String speedFitRange(String from, String to) {
    return 'Clip này đặt được từ $from đến $to';
  }

  @override
  String get speedApply => 'Áp dụng';

  @override
  String speedLasts(String from, String to) {
    return 'Dài $from s → $to s';
  }

  @override
  String speedLastsSame(String from) {
    return 'Dài $from s';
  }

  @override
  String speedMoved(String track) {
    return 'Clip dài ra nên đã chuyển sang $track';
  }

  @override
  String get speedNeedClip => 'Chọn một clip video hoặc âm thanh để đổi tốc độ';

  @override
  String get fadeTitle => 'Fade';

  @override
  String get fadeIn => 'Fade vào';

  @override
  String get fadeOut => 'Fade ra';

  @override
  String fadeInChip(String s) {
    return 'Vào $s s';
  }

  @override
  String fadeOutChip(String s) {
    return 'Ra $s s';
  }

  @override
  String fadeInLimited(String s) {
    return 'Đã giới hạn fade vào còn $s giây';
  }

  @override
  String fadeOutLimited(String s) {
    return 'Đã giới hạn fade ra còn $s giây';
  }

  @override
  String fadeRunning(String s) {
    return 'Đang chạy $s s vì clip ngắn';
  }

  @override
  String get fadeMuted => 'Clip đang tắt tiếng';

  @override
  String get fadeMeet => 'Tiếng về 0 ở chỗ nối hai clip';

  @override
  String get fadePastEnd => 'Fade ra nằm sau cuối video nên không nghe thấy';

  @override
  String get fadeMatchEnd => 'Khớp cuối video';

  @override
  String fadeDone(String n) {
    return 'Đã đặt fade cho $n clip';
  }

  @override
  String fadeDoneSkipped(String n, String skipped) {
    return 'Đã đặt fade cho $n clip · bỏ qua $skipped clip không có tiếng';
  }

  @override
  String get fadeDrag => 'Kéo trên clip';

  @override
  String get fadeDragZoom => 'Phóng to timeline để kéo';

  @override
  String get bgTitle => 'Nền canvas';

  @override
  String get menuBackground => 'Nền canvas…';

  @override
  String get bgShort => 'Nền';

  @override
  String get bgChange => 'Đổi…';

  @override
  String get bgScopeClip => 'Clip này';

  @override
  String bgScopeClips(String n) {
    return '$n clip';
  }

  @override
  String get bgScopeProject => 'Cả dự án';

  @override
  String get bgApplyTo => 'Áp cho';

  @override
  String get bgColor => 'Màu';

  @override
  String get bgBlur => 'Mờ';

  @override
  String get bgImage => 'Ảnh';

  @override
  String get bgHex => 'Mã màu';

  @override
  String get bgHexBad => 'Nhập mã dạng #RRGGBB';

  @override
  String get bgBlurAmount => 'Độ mờ';

  @override
  String get bgBlurHint => 'Lấy từ toàn khung hình gốc của clip.';

  @override
  String get bgBlurNoClip => 'Thêm clip vào track chính để thấy nền mờ';

  @override
  String get bgUsesProject => 'Đang dùng nền dự án';

  @override
  String get bgUseProject => 'Dùng nền dự án';

  @override
  String get bgEverywhere => 'Áp cho mọi clip';

  @override
  String get bgEverywhereDone => 'Đã áp nền cho mọi clip';

  @override
  String bgOwnCount(String n) {
    return 'Đang có $n clip dùng nền riêng';
  }

  @override
  String bgOwn(String what) {
    return 'Riêng: $what';
  }

  @override
  String bgOfProject(String what) {
    return 'Nền dự án: $what';
  }

  @override
  String bgBlurOf(String px) {
    return 'Mờ $px px';
  }

  @override
  String get bgCovered => 'Clip này lấp kín khung nên chưa thấy nền.';

  @override
  String get bgPick => 'Chọn ảnh nền';

  @override
  String get bgFromPool => 'Ảnh trong dự án';

  @override
  String get bgImport => 'Nhập ảnh…';

  @override
  String get bgMissing => 'Không tìm thấy ảnh nền';

  @override
  String bgPresetMissing(String name) {
    return 'Preset thiếu ảnh nền: $name. Đang dùng nền đen.';
  }

  @override
  String get errNoSpeed => 'Clip này không đổi được tốc độ.';

  @override
  String get errBadBackground => 'Nền không hợp lệ.';

  @override
  String get errMediaNotFound => 'Không tìm thấy tệp trong dự án.';

  @override
  String get roleMusic => 'Nhạc';

  @override
  String get roleVoice => 'Giọng';

  @override
  String get roleOther => 'Khác';

  @override
  String get roleTooltip => 'Vai trò âm thanh';

  @override
  String get roleNote => 'Quét từ tục và phụ đề tự động bỏ qua clip Nhạc.';

  @override
  String get musicPanelTitle => 'Nhạc';

  @override
  String get musicImport => 'Nhập nhạc';

  @override
  String musicImporting(String done, String total) {
    return 'Đang nhập $done/$total';
  }

  @override
  String get musicSearchHint => 'Tìm bài nhạc';

  @override
  String get musicEmpty => 'Chưa có nhạc. Nhập tệp hoặc trích từ một video.';

  @override
  String get musicExtract => 'Trích từ clip';

  @override
  String musicNoMatch(String query) {
    return 'Không có bài nào tên “$query”';
  }

  @override
  String get musicNoneHere => 'Chưa có bài nào ở mục này.';

  @override
  String get musicClearSearch => 'Xoá tìm';

  @override
  String get musicRecent => 'Gần đây';

  @override
  String get musicFavorites => 'Yêu thích';

  @override
  String get musicAll => 'Tất cả';

  @override
  String get musicPlay => 'Nghe thử';

  @override
  String get musicStop => 'Dừng nghe';

  @override
  String get musicPick => 'Chọn bài';

  @override
  String get musicMore => 'Thao tác khác';

  @override
  String get musicFavorite => 'Thêm vào yêu thích';

  @override
  String get musicUnfavorite => 'Bỏ khỏi yêu thích';

  @override
  String get musicRename => 'Đổi tên…';

  @override
  String get musicRenameTitle => 'Đổi tên bài';

  @override
  String get musicDelete => 'Xoá khỏi Nhạc của tôi…';

  @override
  String musicDeleteTitle(String name) {
    return 'Xoá “$name”?';
  }

  @override
  String get musicDeleteBody =>
      'Dự án đang dùng bài này vẫn phát và xuất được.';

  @override
  String get musicAdd => 'Thêm tại playhead';

  @override
  String musicAddMany(String count) {
    return 'Thêm $count bài nối tiếp';
  }

  @override
  String get musicReplaceNow => 'Thay bằng bài này';

  @override
  String musicReplaceFor(String name) {
    return 'Chọn bài thay cho “$name”';
  }

  @override
  String musicAdded(String count) {
    return 'Đã thêm $count bài';
  }

  @override
  String musicAddedSkipped(String count, String skipped) {
    return 'Đã thêm $count bài, bỏ qua $skipped bài vì đã hết video';
  }

  @override
  String musicIsBanned(String name) {
    return '“$name” đang bị cấm dùng. Chưa thêm vào dự án.';
  }

  @override
  String musicImportBanned(String name) {
    return '“$name” đang bị cấm dùng. Chưa nhập.';
  }

  @override
  String musicImported(String count) {
    return 'Đã nhập $count bài';
  }

  @override
  String musicExisting(String count) {
    return '$count bài đã có sẵn';
  }

  @override
  String musicFileFailed(String name, String reason) {
    return '$name: $reason';
  }

  @override
  String get musicDrm => 'Tệp được bảo vệ, không dùng được';

  @override
  String get musicNoSound => 'Tệp không có tiếng';

  @override
  String get musicVideoFile => 'Đây là video. Dùng nút Trích từ clip.';

  @override
  String get musicCopyright =>
      'Trích xuất nhạc từ video không làm bạn có quyền sử dụng bản nhạc đó. Chỉ dùng nhạc bạn có quyền sử dụng.';

  @override
  String get musicGroup => 'Nhạc nền';

  @override
  String get musicLevels => 'Mức nhanh';

  @override
  String levelMusicOnly(String percent) {
    return 'Chỉ có nhạc $percent%';
  }

  @override
  String levelNoSpeech(String percent) {
    return 'Cảnh không lời $percent%';
  }

  @override
  String levelUnderVoice(String percent) {
    return 'Dưới lời nói $percent%';
  }

  @override
  String levelKeepOriginal(String percent) {
    return 'Giữ tiếng gốc $percent%';
  }

  @override
  String get musicLevelsNote =>
      'Nhiều mức trong một bài: cắt clip nhạc rồi đặt từng phần.';

  @override
  String get musicVoiceHint => 'Đoạn có lời nói? Chọn Dưới lời nói 20%.';

  @override
  String get musicFit => 'Khớp cuối video';

  @override
  String get musicReplace => 'Thay bài…';

  @override
  String get musicScenes => 'Âm lượng theo cảnh…';

  @override
  String musicLonger(String seconds) {
    return 'Nhạc dài hơn video $seconds giây';
  }

  @override
  String musicShorter(String seconds) {
    return 'Nhạc hết trước video $seconds giây';
  }

  @override
  String musicFitShort(String seconds) {
    return 'Đã kéo hết bài, còn thiếu $seconds giây';
  }

  @override
  String musicChipLonger(String seconds) {
    return 'dài hơn $seconds s';
  }

  @override
  String get musicChipBanned => 'Bị cấm';

  @override
  String get musicClipBanned =>
      'Bài này đang bị cấm dùng. Thay bài khác trước khi xuất.';

  @override
  String get extractTitle => 'Trích nhạc từ clip';

  @override
  String get extractIntro =>
      'Lấy phần âm thanh của video làm một bài trong Nhạc của tôi';

  @override
  String get extractSource => 'Nguồn';

  @override
  String get extractFromProject => 'Clip trong dự án';

  @override
  String get extractOtherFile => 'Tệp video khác…';

  @override
  String get extractPickSource => 'Chọn clip trong dự án hoặc một tệp video.';

  @override
  String get extractNoClips => 'Dự án chưa có clip nào có âm thanh.';

  @override
  String get extractWholeFile => 'cả tệp';

  @override
  String get extractIn => 'Điểm vào';

  @override
  String get extractOut => 'Điểm ra';

  @override
  String get extractSetIn => 'Đặt I';

  @override
  String get extractSetOut => 'Đặt O';

  @override
  String get extractBadTime => 'Nhập dạng phút:giây.mili giây, ví dụ 01:05.000';

  @override
  String extractLength(String seconds) {
    return 'Dài $seconds s';
  }

  @override
  String get extractTooShort => 'Đoạn trích tối thiểu 1 giây';

  @override
  String get extractTooLong => 'Đoạn trích tối đa 60 phút';

  @override
  String get extractListen => 'Nghe đoạn';

  @override
  String get extractListenEnd => '3 s cuối';

  @override
  String extractFadeIn(String ms) {
    return 'Fade vào $ms ms';
  }

  @override
  String extractFadeOut(String ms) {
    return 'Fade ra $ms ms';
  }

  @override
  String get extractName => 'Tên bài';

  @override
  String get extractNote =>
      'Trích âm gốc ở tốc độ 1x, không gồm vùng tắt tiếng hay xử lý của dự án. Bài được lưu riêng, xoá video gốc không mất bài.';

  @override
  String get extractHint =>
      'Kéo trên sóng âm để chọn đoạn. Ctrl + cuộn để phóng.';

  @override
  String get extractHintTouch =>
      'Kéo hai cờ để chọn đoạn, kéo chỗ khác để cuộn.';

  @override
  String get extractZoomIn => 'Phóng to';

  @override
  String get extractZoomOut => 'Thu nhỏ';

  @override
  String get extractZoomFit => 'Vừa';

  @override
  String get extractHideNotice => 'Không hiện lại';

  @override
  String get extractSave => 'Lưu vào Nhạc của tôi';

  @override
  String get extractSaveProject => 'Lưu & thêm vào dự án';

  @override
  String get extractSaveReplace => 'Lưu & dùng làm nhạc thay thế';

  @override
  String extractRunning(String percent) {
    return 'Đang trích… $percent%';
  }

  @override
  String extractRunningEta(String percent, String seconds) {
    return 'Đang trích… $percent% · còn khoảng $seconds giây';
  }

  @override
  String get extractUpdate => 'Cần cập nhật app để trích nhạc';

  @override
  String get extractNoAudio =>
      'Video này không có âm thanh. Hãy chọn nguồn khác.';

  @override
  String get extractDisk => 'Hết dung lượng nên đã dừng. Không tạo bài hỏng.';

  @override
  String extractFailed(String reason) {
    return 'Không trích được: $reason';
  }

  @override
  String extractSaved(String name) {
    return 'Đã lưu “$name”';
  }

  @override
  String extractSourceName(String name) {
    return 'Trích từ clip: $name';
  }

  @override
  String get musicTabMine => 'Nhạc của tôi';

  @override
  String get musicTabLog => 'Nhật ký & cấm';

  @override
  String get musicFilterFiles => 'Nhập tệp';

  @override
  String get musicFilterClips => 'Trích từ clip';

  @override
  String get musicSort => 'Sắp xếp';

  @override
  String get musicSortAdded => 'Mới thêm';

  @override
  String get musicSortTitle => 'Tên';

  @override
  String get musicSortDuration => 'Thời lượng';

  @override
  String musicTotal(String count, String size) {
    return '$count bài · $size';
  }

  @override
  String musicTotalKept(String size) {
    return '$size đang được dự án giữ lại';
  }

  @override
  String get musicLicense => 'Ghi chú giấy phép…';

  @override
  String get musicLicenseTitle => 'Ghi chú giấy phép';

  @override
  String get musicLicenseHint => 'Ví dụ: đã mua, được dùng kiếm tiền';

  @override
  String get musicSource => 'Nguồn và đường dẫn…';

  @override
  String get musicSourceTitle => 'Nguồn của bài';

  @override
  String get musicSourceName => 'Tên nguồn';

  @override
  String get musicSourceUrl => 'Đường dẫn trang bài';

  @override
  String get mlogTitle => 'Nhạc bị cấm & nhật ký nguồn';

  @override
  String get mlogTitleShort => 'Nhật ký & nhạc cấm';

  @override
  String get mlogShared => 'Dùng chung cả team';

  @override
  String mlogYou(String name, String device) {
    return 'Bạn: $name · $device';
  }

  @override
  String mlogYouUnconfirmed(String name, String device) {
    return 'Bạn: $name (chưa xác nhận) · $device';
  }

  @override
  String get mlogNoName => 'Chưa đặt tên';

  @override
  String get mlogImport => 'Nhập tệp…';

  @override
  String get mlogExport => 'Xuất tệp…';

  @override
  String mlogLastImport(String time, String name) {
    return 'Nhập tệp gần nhất: $time (từ tệp của $name). Dữ liệu có thể cũ, hãy nhập tệp mới nhất trước khi đăng video.';
  }

  @override
  String mlogLastImportShort(String time) {
    return 'Nhập gần nhất $time';
  }

  @override
  String get mlogNeverImported => 'Chưa nhập tệp nào của team.';

  @override
  String get mlogSearch => 'Tìm tên bài, nghệ sĩ, nguồn';

  @override
  String mlogAll(String count) {
    return 'Tất cả $count';
  }

  @override
  String mlogFilter(String status, String count) {
    return '$status $count';
  }

  @override
  String get mlogBanned => 'Cấm';

  @override
  String get mlogUnbanned => 'Đã gỡ cấm';

  @override
  String get mlogNormal => 'Bình thường';

  @override
  String get mlogColStatus => 'Trạng thái';

  @override
  String get mlogColSong => 'Bài · nghệ sĩ';

  @override
  String get mlogColSource => 'Nguồn';

  @override
  String get mlogColChange => 'Thay đổi gần nhất';

  @override
  String get mlogColHere => 'Trên máy';

  @override
  String get mlogHasFile => 'có tệp';

  @override
  String get mlogNoMatch => 'Không có bài khớp';

  @override
  String get mlogOpenFull => 'Mở đầy đủ';

  @override
  String get mlogClaim => 'Khiếu nại';

  @override
  String get mlogNote => 'Ghi chú';

  @override
  String get mlogDownloaded => 'Ngày tải';

  @override
  String get mlogHere => 'Trên máy này';

  @override
  String get mlogFileHere => 'Có tệp';

  @override
  String get mlogFileGone => 'Không có tệp';

  @override
  String get mlogProjects => 'Dự án đang dùng';

  @override
  String get mlogNone => 'Không có';

  @override
  String get mlogBan => 'Đánh dấu bị khiếu nại…';

  @override
  String get mlogUnban => 'Gỡ cấm…';

  @override
  String get mlogEdit => 'Sửa nguồn, ghi chú…';

  @override
  String get mlogOpenLog => 'Mở nhật ký & nhạc cấm';

  @override
  String get mlogHistory => 'Lịch sử thay đổi';

  @override
  String get mlogHistoryNote =>
      'Giờ Việt Nam. Lịch sử chỉ thêm, không sửa, không xoá.';

  @override
  String get mlogHistoryEmpty => 'Chưa có thay đổi trạng thái';

  @override
  String get mlogLifted => 'Gỡ cấm';

  @override
  String get mlogCheckClock => 'kiểm tra giờ';

  @override
  String get mlogTeamNote => 'Gỡ cấm áp dụng cho cả team khi các máy nhập tệp.';

  @override
  String mlogUnbanTitle(String name) {
    return 'Gỡ cấm “$name”?';
  }

  @override
  String get mlogUnbanWarning =>
      'Gỡ cấm sẽ áp dụng cho cả team khi các máy nhập file/đồng bộ. Bài này đã từng bị khiếu nại.';

  @override
  String mlogLastBan(String who) {
    return 'Cấm gần nhất: $who';
  }

  @override
  String get mlogUnbanAction => 'Gỡ cấm';

  @override
  String mlogBanTitle(String name) {
    return 'Đánh dấu “$name” bị khiếu nại';
  }

  @override
  String get mlogPlatform => 'Nền tảng khiếu nại';

  @override
  String get mlogBanDate => 'Ngày khiếu nại';

  @override
  String get mlogBanWarning =>
      'Bài sẽ bị ẩn khỏi bộ chọn nhạc và tệp sẽ bị xoá khỏi Nhạc của tôi trên máy này. Dự án đang dùng vẫn giữ tệp.';

  @override
  String mlogBanProjects(String count) {
    return '$count dự án đang dùng sẽ hiện cảnh báo.';
  }

  @override
  String get mlogBanAction => 'Cấm bài này';

  @override
  String get mlogReason => 'Lý do (không bắt buộc)';

  @override
  String get mlogYourName => 'Tên của bạn';

  @override
  String get mlogYourNameFrom =>
      'Lấy từ tài khoản máy, sửa được. Ghi vào lịch sử, cả team thấy.';

  @override
  String get mlogYourNameNeeded => 'Cần nhập tên một lần, 1–50 ký tự';

  @override
  String get mlogDevice => 'Tên máy';

  @override
  String mlogSignedBy(String who) {
    return 'Ghi vào lịch sử: $who';
  }

  @override
  String get mlogIdentityTitle => 'Tên của bạn và tên máy';

  @override
  String get mlogIdentityNote =>
      'Dùng cho các thay đổi từ nay về sau. Lịch sử đã ghi không đổi.';

  @override
  String mlogUnbanDone(String name) {
    return 'Đã gỡ cấm “$name”';
  }

  @override
  String mlogBanDone(String name) {
    return 'Đã cấm “$name”';
  }

  @override
  String get mlogBlockedTitle => 'Bài này đang bị cấm';

  @override
  String mlogBlockedBody(String file, String song, String claim) {
    return '“$file” trùng bài trong danh sách cấm: $song ($claim).';
  }

  @override
  String get mlogBlockedSame =>
      'Âm thanh giống hệt bài bị cấm nên không thêm được. Muốn dùng lại thì gỡ cấm trong danh sách.';

  @override
  String get mlogBlockedName => 'Chỉ thêm khi đây là một bài khác trùng tên.';

  @override
  String get mlogShowHistory => 'Xem lịch sử';

  @override
  String get mlogAddAnyway => 'Vẫn thêm';

  @override
  String get mlogDoNotAdd => 'Không thêm';

  @override
  String get mlogSumTitle => 'Đã nhập danh sách của team';

  @override
  String get mlogSumNothing => 'Không có thay đổi mới';

  @override
  String get mlogSumAdded => 'Bản ghi thêm mới';

  @override
  String get mlogSumUpdated => 'Bản ghi cập nhật';

  @override
  String get mlogSumBanned => 'Bài mới bị cấm';

  @override
  String get mlogSumUnbanned => 'Bài được gỡ cấm';

  @override
  String get mlogSumConflicts => 'Xung đột đã xử lý';

  @override
  String get mlogSumBad => 'Dòng lỗi (bỏ qua)';

  @override
  String mlogSumLines(String count, String lines) {
    return '$count · dòng $lines';
  }

  @override
  String mlogSumOdd(String count) {
    return '$count bản ghi có thời điểm muộn hơn giờ máy này trên 24 giờ. Kiểm tra giờ của máy kia:';
  }

  @override
  String get mlogSumDone => 'Xong';

  @override
  String get mlogErrText => 'Tệp không phải văn bản UTF-8. Dữ liệu không đổi.';

  @override
  String get mlogErrHeader =>
      'Đây không phải tệp danh sách nhạc của Autocut. Dữ liệu không đổi.';

  @override
  String get mlogErrNewer =>
      'Tệp này của bản Autocut mới hơn. Cần cập nhật app. Dữ liệu không đổi.';

  @override
  String get mlogErrRead =>
      'Không đọc hoặc không lưu được dữ liệu. Danh sách không đổi.';

  @override
  String get mlogErrSave => 'Không ghi được tệp.';

  @override
  String mlogExported(String name) {
    return 'Đã xuất $name';
  }

  @override
  String bannedInProject(String names) {
    return 'Dự án dùng nhạc đã bị khiếu nại: $names';
  }

  @override
  String get bannedReplace => 'Thay nhạc';

  @override
  String get errNoMusic => 'Chưa có clip nhạc nào để khớp.';

  @override
  String get errNoMainClip => 'Thêm video vào track chính trước.';

  @override
  String get errNotAudio => 'Chỉ clip âm thanh mới đặt được vai trò.';

  @override
  String get errMusicBanned => 'Bài này đang bị cấm dùng.';

  @override
  String get errMusicTracks => 'Đã đủ 10 track âm thanh tại vị trí này.';

  @override
  String get errRecordingGone => 'Không tìm thấy bản thu.';

  @override
  String get voiceTitle => 'Thu âm';

  @override
  String get voiceMic => 'Micro';

  @override
  String get voiceSystemMic => 'Theo hệ thống';

  @override
  String get voiceLevel => 'Mức âm thanh';

  @override
  String get voiceLevelOk => 'Mức vừa';

  @override
  String get voiceLevelHigh => 'Quá to';

  @override
  String get voiceLevelTry => 'Nói thử để xem mức';

  @override
  String get voiceCountIn => 'Đếm ngược 3 giây';

  @override
  String get voiceCountShort => 'Đếm 3 giây';

  @override
  String get voiceHear => 'Nghe tiếng dự án (dùng tai nghe)';

  @override
  String get voiceHearShort => 'Nghe tiếng dự án';

  @override
  String get voiceOn => 'Bật';

  @override
  String get voiceOff => 'Tắt';

  @override
  String voiceRecordAt(String time) {
    return 'Thu từ playhead $time';
  }

  @override
  String get voiceRecord => 'Thu';

  @override
  String get voiceRecordAgain => 'Thu lần nữa';

  @override
  String get voiceStop => 'Dừng';

  @override
  String voiceRecording(String time) {
    return 'Đang thu $time';
  }

  @override
  String get voiceCounting => 'Chuẩn bị thu. Esc để huỷ.';

  @override
  String get voiceCancel => 'Huỷ đếm';

  @override
  String voiceDone(String name, String time) {
    return 'Đã thu “$name” ($time)';
  }

  @override
  String get voiceListen => 'Nghe lại';

  @override
  String get voiceRedo => 'Bỏ và thu lại';

  @override
  String get voiceFinish => 'Xong';

  @override
  String voiceClipName(String number) {
    return 'Thu âm $number';
  }

  @override
  String get voiceBusyEditing => 'Đang thu. Bấm Dừng trước.';

  @override
  String get voicePastEnd => 'Đã qua cuối video. Phần này sẽ không được xuất.';

  @override
  String get voiceNoClips => 'Thêm video vào track chính để xuất được';

  @override
  String get voiceDenied => 'Micro đang bị chặn.';

  @override
  String get voiceDeniedWindows => 'Cài đặt › Quyền riêng tư › Micro';

  @override
  String get voiceDeniedMac =>
      'Cài đặt hệ thống › Quyền riêng tư & Bảo mật › Micrô';

  @override
  String get voiceDeniedIos => 'Cài đặt › Autocut › Micrô';

  @override
  String get voiceDeniedOther => 'Cài đặt › Ứng dụng › Autocut › Quyền › Micrô';

  @override
  String get voiceOpenSettings => 'Mở cài đặt';

  @override
  String get voiceNoMic => 'Không tìm thấy micro. Cắm micro để bắt đầu.';

  @override
  String get voiceMicBusy => 'Micro đang được ứng dụng khác sử dụng.';

  @override
  String get voiceOpenFailed => 'Không mở được micro.';

  @override
  String get voiceUnsupported => 'Bản engine này chưa hỗ trợ thu âm.';

  @override
  String voiceLowDisk(String size, String minutes) {
    return 'Máy còn $size MB, thu được khoảng $minutes phút.';
  }

  @override
  String get voiceStopDisk =>
      'Đã dừng vì máy hết dung lượng. Đã giữ phần đã thu.';

  @override
  String get voiceStopWrite =>
      'Đã dừng vì không ghi được tệp. Đã giữ phần đã thu.';

  @override
  String voiceStopMic(String time) {
    return 'Micro bị ngắt lúc $time. Đã giữ phần đã thu.';
  }

  @override
  String get voiceStopInterrupted =>
      'Đã dừng thu vì app bị ngắt. Đã giữ phần đã thu.';

  @override
  String get voiceStopMax => 'Đã dừng ở 60 phút. Bấm Thu để thu tiếp.';

  @override
  String get voiceBluetooth =>
      'Tai nghe Bluetooth có thể làm tiếng bị trễ hoặc kém nét. Lệch thì kéo clip cho khớp.';

  @override
  String get voiceSilent => 'Bản thu gần như không có tiếng. Kiểm tra micro.';

  @override
  String get voiceTooShort => 'Đoạn thu quá ngắn nên đã bỏ.';

  @override
  String voiceLost(String time) {
    return 'Đã khôi phục bản thu chưa lưu ($time).';
  }

  @override
  String get voiceLostAdd => 'Thêm vào timeline';

  @override
  String get voiceLostDrop => 'Bỏ';

  @override
  String get errNoOutput => 'Không mở được loa để phát.';

  @override
  String get errRecordingInUse => 'Bản thu này còn trên timeline.';

  @override
  String get tabMotion => 'Chuyển động';

  @override
  String motionIn(String name) {
    return 'Vào · $name';
  }

  @override
  String motionOut(String name) {
    return 'Ra · $name';
  }

  @override
  String get motionNone => 'Không';

  @override
  String get motionFade => 'Mờ dần';

  @override
  String get motionSlide => 'Trượt';

  @override
  String get motionSlideUp => 'Trượt lên';

  @override
  String get motionSlideDown => 'Trượt xuống';

  @override
  String get motionSlideLeft => 'Trượt trái';

  @override
  String get motionSlideRight => 'Trượt phải';

  @override
  String get motionZoom => 'Phóng to';

  @override
  String get motionType => 'Gõ chữ';

  @override
  String get motionOther => 'Kiểu khác';

  @override
  String get motionDirection => 'Hướng';

  @override
  String get motionUp => 'Lên';

  @override
  String get motionDown => 'Xuống';

  @override
  String get motionLeft => 'Trái';

  @override
  String get motionRight => 'Phải';

  @override
  String get motionLength => 'Thời lượng';

  @override
  String get motionTry => 'Xem thử';

  @override
  String get motionApplyToTrack => 'Áp chữ động cho mọi chữ trên track';

  @override
  String motionDone(String count) {
    return 'Đã áp cho $count clip chữ';
  }

  @override
  String motionDoneLimited(String count, String limited) {
    return 'Đã áp cho $count clip chữ, $limited clip bị giới hạn thời lượng';
  }

  @override
  String motionLimited(String length, String now) {
    return 'Clip chữ dài $length s. Đã giới hạn còn $now s.';
  }

  @override
  String motionRunning(String seconds) {
    return 'Đang chạy $seconds s vì clip ngắn';
  }

  @override
  String get motionTitleStill => 'Mẫu Highlight vàng đứng yên suốt clip.';

  @override
  String get motionNewer => 'Kiểu chuyển động này cần bản app mới hơn';

  @override
  String motionForTexts(String count) {
    return 'Áp cho $count clip chữ';
  }

  @override
  String get layerTitle => 'Lớp chồng';

  @override
  String layerOf(String n, String total) {
    return 'Lớp $n / $total';
  }

  @override
  String get layerUp => 'Lên một';

  @override
  String get layerDown => 'Xuống một';

  @override
  String get layerTop => 'Trên cùng';

  @override
  String get layerBottom => 'Dưới cùng';

  @override
  String get layerSize => 'Cỡ';

  @override
  String get layerCover => 'Phủ suốt video';

  @override
  String layerEndsBefore(String seconds) {
    return 'Lớp hết trước video $seconds giây';
  }

  @override
  String layerEndsAfter(String seconds) {
    return 'Lớp dài hơn video $seconds giây';
  }

  @override
  String get layerPastEnd => 'Phần sau cuối video sẽ không được xuất';

  @override
  String get layerNeedsMain => 'Thêm clip vào track chính để xuất được video';

  @override
  String get layerUseLayout => 'Muốn lấy nhiều vùng từ cùng clip? Dùng';

  @override
  String get layerGoto => 'Tới lớp này';

  @override
  String get layerPickOne => 'Chọn 1 lớp để chỉnh vị trí, xoay, crop, thứ tự';

  @override
  String get layerNew => 'Lớp mới';

  @override
  String get layerGapChip => 'lệch cuối video';

  @override
  String get layerSoundOnly => 'Tệp này chỉ có âm thanh.';

  @override
  String get layerAddToAudio => 'Thêm vào track Âm';

  @override
  String get layerPoolEmpty =>
      'Chưa có media. Nhập ảnh hoặc video để chồng lên.';

  @override
  String get layerPickMedia => 'Chọn một ảnh hoặc video trong kho Media trước.';

  @override
  String get layerAdd => 'Thêm lớp chồng';

  @override
  String get layerMenuPlace => 'Đặt vào góc…';

  @override
  String get layerToMain => 'Chuyển xuống track chính';

  @override
  String get mediaAddAsLayer => 'Thêm làm lớp chồng';

  @override
  String get toolLayer => 'Lớp';

  @override
  String get opacityHidden => 'Hình đang ẩn hẳn, tiếng vẫn phát';

  @override
  String get anchorTopLeft => 'Góc trái trên';

  @override
  String get anchorTop => 'Giữa cạnh trên';

  @override
  String get anchorTopRight => 'Góc phải trên';

  @override
  String get anchorLeft => 'Giữa cạnh trái';

  @override
  String get anchorCenter => 'Chính giữa';

  @override
  String get anchorRight => 'Giữa cạnh phải';

  @override
  String get anchorBottomLeft => 'Góc trái dưới';

  @override
  String get anchorBottom => 'Giữa cạnh dưới';

  @override
  String get anchorBottomRight => 'Góc phải dưới';

  @override
  String get errLayerLimit => 'Đã đủ 10 lớp tại vị trí này.';

  @override
  String get errNotText => 'Chỉ áp được cho clip chữ';

  @override
  String get errNotVisual => 'Clip này không có hình';

  @override
  String get errNotOverlay => 'Chỉ áp được cho lớp chồng';

  @override
  String get errNotImage => 'Chỉ áp được cho ảnh';

  @override
  String get errBadValue => 'Giá trị không hợp lệ';

  @override
  String get pkgExport => 'Xuất gói dự án…';

  @override
  String get pkgExportTitle => 'Xuất gói dự án';

  @override
  String get pkgExportSubtitle =>
      'Một tệp chứa dự án và media để mở trên máy khác';

  @override
  String get pkgImport => 'Nhập gói dự án…';

  @override
  String get pkgImportTitle => 'Nhập gói dự án';

  @override
  String get pkgNeedUpdate => 'Cần cập nhật app để dùng gói dự án';

  @override
  String pkgContents(int clips, int media) {
    return '$clips clip · $media tệp media';
  }

  @override
  String get pkgKind => 'Loại gói';

  @override
  String get pkgFull => 'Đầy đủ';

  @override
  String get pkgFullNote =>
      'Media gốc nguyên vẹn. Ở máy kia sửa và xuất được như máy này.';

  @override
  String get pkgUsed => 'Chỉ đoạn được dùng';

  @override
  String get pkgUsedNote =>
      'Chỉ phần timeline dùng, thêm 2 giây đệm mỗi bên. Ở máy kia không kéo clip dài hơn phần đệm và không chạy lại tự dựng được.';

  @override
  String get pkgNotYet => 'Chưa có ở bản này';

  @override
  String pkgAbout(String size) {
    return '≈ $size';
  }

  @override
  String get pkgFolder => 'Lưu vào';

  @override
  String get pkgPickFolder => 'Chọn nơi lưu gói';

  @override
  String pkgFree(String size) {
    return 'còn $size';
  }

  @override
  String get pkgFileName => 'Tên tệp';

  @override
  String get pkgNameReplaced =>
      'Ký tự không dùng được trong tên tệp đã đổi thành “_”';

  @override
  String get pkgNameEmpty => 'Hãy nhập tên tệp';

  @override
  String get pkgThorough => 'Kiểm kỹ gói sau khi xuất';

  @override
  String get pkgThoroughNote =>
      'Đọc lại toàn bộ gói để chắc không hỏng, lâu gần gấp đôi';

  @override
  String get pkgChecks => 'Kiểm tra trước khi xuất';

  @override
  String get pkgEstimating => 'Đang tính dung lượng…';

  @override
  String pkgMissing(int count, int clips, String names) {
    return 'Không tìm thấy $count tệp media ($clips clip): $names';
  }

  @override
  String get pkgMissingNote =>
      'Xuất tiếp thì gói ghi các clip này là “thiếu tệp”; máy nhận liên kết lại được.';

  @override
  String pkgDiskOk(String need, String free) {
    return 'Đủ chỗ: cần $need (gồm 5% dự phòng), còn $free';
  }

  @override
  String pkgDiskLow(String need, String free) {
    return 'Không đủ chỗ ở nơi lưu này: cần $need (gồm 5% dự phòng), còn $free. Hãy chọn nơi khác.';
  }

  @override
  String pkgTooLarge(String max, String size) {
    return 'Ổ này chỉ chứa được tệp tối đa $max, gói nặng $size. App không chia gói thành nhiều tệp, hãy chọn nơi khác.';
  }

  @override
  String get pkgPartial =>
      'Dự án này chỉ có một phần media nên không xuất được gói Đầy đủ.';

  @override
  String get pkgFullGone => 'Máy này không có media gốc đầy đủ';

  @override
  String get pkgUsedHere => 'Phần media đang có trên máy';

  @override
  String get pkgPartialKept =>
      'Dự án đang dùng media một phần, gói vẫn ghi loại “media một phần”. Liên kết lại về media gốc ở máy có tệp gốc để bỏ giới hạn.';

  @override
  String pkgWhole(int count, String names) {
    return '$count tệp vẫn đóng gói nguyên cả tệp, vì được dùng gần hết hoặc định dạng không tách được: $names';
  }

  @override
  String pkgSwitchUsed(String size) {
    return 'Dùng “Chỉ đoạn được dùng” ($size)';
  }

  @override
  String get pkgDonePartial =>
      'Gói chỉ có phần media quanh các đoạn được dùng. Muốn kéo clip dài hơn phần đệm cần media gốc.';

  @override
  String get pkgDoneWhole =>
      'Mọi tệp đều được đóng gói nguyên nên gói có đủ media.';

  @override
  String get partialMedia => 'Media một phần';

  @override
  String get partialMediaTip =>
      'Dự án nhập từ gói “Chỉ đoạn được dùng”, chỉ có phần media quanh đoạn đang dùng';

  @override
  String get partialMediaLimit =>
      'Gói chỉ chứa một phần media — cần media gốc để làm thao tác này';

  @override
  String get trimPackageEnd => 'hết media trong gói';

  @override
  String trimPackageEndBy(String seconds) {
    return '+$seconds s · hết media trong gói';
  }

  @override
  String pkgFonts(int count, String names) {
    return 'Dự án dùng $count font trên máy ($names). Font không đi kèm gói; máy nhận thiếu font sẽ hiển thị bằng font thay thế.';
  }

  @override
  String get pkgOpenNote => 'Dự án đang mở, sẽ được lưu trước khi đóng gói';

  @override
  String get pkgPrivacy =>
      'Gói chứa toàn bộ media và phụ đề của dự án, hãy cân nhắc nơi bạn gửi tệp. Gói không đặt mật khẩu.';

  @override
  String get pkgDoExport => 'Xuất gói';

  @override
  String get pkgErrPlace =>
      'Không dùng được nơi lưu này. Hãy chọn thư mục khác.';

  @override
  String get pkgErrProject =>
      'Không đọc được dự án. Hãy mở dự án để kiểm tra rồi thử lại.';

  @override
  String get pkgBusy =>
      'Mỗi lần chỉ chạy một việc xuất hoặc nhập gói. Hãy chờ xong hoặc huỷ rồi thử lại.';

  @override
  String get pkgStepSave => 'Lưu dự án';

  @override
  String get pkgStepCopy => 'Dữ liệu dự án và media';

  @override
  String get pkgStepFinalize => 'Kiểm tra nhanh';

  @override
  String get pkgStepVerify => 'Kiểm kỹ gói';

  @override
  String get pkgSaving => 'Đang lưu dự án…';

  @override
  String pkgPacking(int pct) {
    return 'Đang đóng gói… $pct%';
  }

  @override
  String pkgVerifying(int pct) {
    return 'Đang kiểm tra gói… $pct%';
  }

  @override
  String pkgImporting(int pct) {
    return 'Đang nhập… $pct%';
  }

  @override
  String get pkgCancelling => 'Đang huỷ…';

  @override
  String get pkgFinishing => 'Đang hoàn tất…';

  @override
  String pkgOf(String done, String total) {
    return '$done / $total';
  }

  @override
  String pkgSpeed(String size) {
    return '$size/giây';
  }

  @override
  String get pkgBackground => 'Chạy nền';

  @override
  String get pkgKeepOpen => 'Hãy giữ app mở cho đến khi xong.';

  @override
  String get pkgCancelNote => 'Huỷ sẽ xoá tệp đang ghi dở, dự án không đổi.';

  @override
  String get pkgCancelCheckNote =>
      'Gói đã ghi xong. Huỷ bước kiểm tra vẫn giữ gói.';

  @override
  String get pkgCancelImportNote =>
      'Huỷ sẽ xoá mọi thứ đã ghi, không để lại dự án dở.';

  @override
  String get pkgCancelled => 'Đã huỷ, không để lại tệp dở';

  @override
  String pkgDone(String size) {
    return 'Đã xuất gói · $size';
  }

  @override
  String pkgDoneRenamed(String name) {
    return 'Trùng tên nên đã lưu thành “$name”.';
  }

  @override
  String get pkgVerified => 'Gói đã được kiểm tra đầy đủ.';

  @override
  String get pkgVerifySkipped =>
      'Chưa kiểm tra kỹ gói vì bạn đã dừng bước kiểm tra.';

  @override
  String get pkgFinish => 'Xong';

  @override
  String get pkgExportFailed => 'Chưa xuất được gói';

  @override
  String get pkgImportFailed => 'Chưa nhập được gói';

  @override
  String get pkgExportAgain => 'Xuất lại';

  @override
  String get pkgErrSave =>
      'Không lưu được dự án nên chưa đóng gói. Kiểm tra dung lượng trống rồi thử lại.';

  @override
  String get pkgErrDisk =>
      'Hết dung lượng giữa chừng. Đã dừng và xoá tệp dở, dự án không bị ảnh hưởng.';

  @override
  String get pkgErrTooLarge =>
      'Ổ này không chứa được tệp lớn như gói. Đã xoá tệp dở, hãy chọn nơi lưu khác.';

  @override
  String get pkgErrChanged =>
      'Một tệp media bị thay đổi trong lúc đóng gói nên đã dừng. Chờ tệp đó ghi xong rồi xuất lại.';

  @override
  String get pkgErrWrite =>
      'Không đọc hoặc ghi được tệp. Kiểm tra ổ đĩa và nơi lưu rồi thử lại.';

  @override
  String get pkgErrOffline =>
      'Có tệp media vừa bị mất. Quay lại để xem tệp nào thiếu rồi quyết định.';

  @override
  String get pkgErrName =>
      'Không lưu được với tên này vì trùng với một tệp media của dự án. Hãy đổi tên hoặc nơi lưu.';

  @override
  String pkgErrVerify(String name) {
    return 'Gói vừa xuất bị lỗi khi đọc lại. Đã đổi tên thành “$name” để không dùng nhầm, hãy xuất lại.';
  }

  @override
  String pkgErrVerifyParts(String names) {
    return 'Phần hỏng: $names';
  }

  @override
  String get pkgErrOther => 'Có lỗi khi xử lý gói. Hãy thử lại.';

  @override
  String get pkgInspecting => 'Đang kiểm tra gói…';

  @override
  String get pkgNotPackage =>
      'Tệp không phải gói dự án hợp lệ. Hãy chọn tệp gói được xuất từ Autocut.';

  @override
  String get pkgTooNew =>
      'Gói được tạo bằng phiên bản app mới hơn, cần cập nhật app để mở.';

  @override
  String pkgTooNewFrom(String version) {
    return 'Gói xuất từ Autocut $version.';
  }

  @override
  String get pkgDamaged =>
      'Gói bị hỏng hoặc chưa chép xong. Không tạo dự án. Hãy chép lại tệp từ máy nguồn.';

  @override
  String get pkgReadError =>
      'Không đọc được tệp này. Kiểm tra ổ đĩa hoặc quyền đọc tệp rồi thử lại.';

  @override
  String get pkgFrom => 'Xuất từ';

  @override
  String get pkgMediaLabel => 'Media';

  @override
  String pkgFiles(int count) {
    return '$count tệp';
  }

  @override
  String get pkgNeed => 'Cần sau khi nhập';

  @override
  String pkgRoomOk(String need, String free) {
    return 'Đủ chỗ: cần $need và 1 GB dự phòng, máy còn $free';
  }

  @override
  String pkgRoomLow(String need, String free) {
    return 'Cần $need (gồm 1 GB dự phòng), máy còn $free. Hãy giải phóng bộ nhớ rồi thử lại.';
  }

  @override
  String pkgExists(String name) {
    return 'Máy này đã có dự án này. Sẽ tạo dự án mới “$name”, dự án đang có giữ nguyên.';
  }

  @override
  String pkgImportSuffix(String date) {
    return 'nhập $date';
  }

  @override
  String pkgSourceMissing(int count) {
    return '$count tệp media đã thiếu từ máy xuất, liên kết lại được sau khi nhập.';
  }

  @override
  String get pkgTruncated =>
      'Gói chưa chép xong nên có thể thiếu media. Nên chép lại tệp từ máy nguồn.';

  @override
  String get pkgUnsupported =>
      'Dự án có phần bản app này chưa dùng được. Dữ liệu đó được giữ nguyên.';

  @override
  String get pkgDoImport => 'Nhập';

  @override
  String get pkgOtherFile => 'Chọn tệp khác…';

  @override
  String pkgAskTitle(int count) {
    return '$count tệp media trong gói bị hỏng';
  }

  @override
  String pkgAskNote(int clips) {
    return '$clips clip bị ảnh hưởng sẽ là “thiếu tệp”, liên kết lại sau được.';
  }

  @override
  String get pkgAskCancel => 'Huỷ nhập';

  @override
  String get pkgAskRest => 'Nhập phần còn lại';

  @override
  String pkgImported(String name) {
    return 'Đã nhập “$name”';
  }

  @override
  String pkgSummaryMedia(int count, String size) {
    return '$count tệp media · $size';
  }

  @override
  String pkgReused(int count) {
    return '$count tệp đã có sẵn trên máy, dùng lại';
  }

  @override
  String pkgStillMissing(int count, int clips, String names) {
    return 'Thiếu $count tệp media ($clips clip): $names';
  }

  @override
  String pkgFontsMissing(int count, String names) {
    return 'Máy này thiếu $count font: $names. Chữ hiển thị bằng font thay thế.';
  }

  @override
  String get pkgOpenProject => 'Mở dự án';

  @override
  String pkgDeleteAsk(String size) {
    return 'Xoá tệp gói để giải phóng $size?';
  }

  @override
  String get pkgDeleteNote =>
      'Dự án đã có đủ dữ liệu trong app, tệp gói không còn cần trên máy này.';

  @override
  String get pkgKeep => 'Giữ lại';

  @override
  String get pkgDelete => 'Xoá tệp gói';

  @override
  String pkgDeleted(String size) {
    return 'Đã xoá tệp gói, giải phóng $size. Nếu bản gốc còn trong ứng dụng Tệp, hãy xoá ở đó.';
  }

  @override
  String get pkgDeleteFailed =>
      'Không xoá được tệp gói. Hãy xoá bằng ứng dụng Tệp.';

  @override
  String get pkgErrImportDisk =>
      'Hết dung lượng giữa chừng. Đã dừng và xoá phần đã ghi, không tạo dự án.';

  @override
  String get pkgErrImportRead =>
      'Mất kết nối tới tệp gói hoặc không ghi được. Đã xoá phần đã ghi, hãy thử lại.';

  @override
  String pkgBarExport(String name, int pct) {
    return 'Đang xuất gói “$name” · $pct%';
  }

  @override
  String pkgBarImport(String name, int pct) {
    return 'Đang nhập “$name” · $pct%';
  }

  @override
  String pkgBarAsk(String name) {
    return 'Nhập “$name”: có media hỏng, cần bạn chọn';
  }

  @override
  String pkgBarExported(String name) {
    return 'Đã xuất gói “$name”';
  }

  @override
  String pkgBarFailed(String name) {
    return 'Gói “$name” gặp lỗi';
  }

  @override
  String get pkgView => 'Xem';

  @override
  String pkgOpenAsk(String name) {
    return 'Mở “$name”?';
  }

  @override
  String pkgOpenAskNote(String current) {
    return 'Dự án “$current” đang mở sẽ được lưu và đóng.';
  }

  @override
  String get pkgOpenExporting =>
      'Đang xuất video của dự án đang mở. Chờ xong rồi mở dự án này từ danh sách.';

  @override
  String get pkgDrop => 'Thả để nhập gói dự án';

  @override
  String get pkgDropNote => 'Tạo dự án mới từ gói, không ghi đè dự án đang có';

  @override
  String get pkgDropOnly => 'Ở đây chỉ nhận tệp gói dự án (.acpkg)';

  @override
  String get pkgDropOne => 'Mỗi lần nhập một gói, đang xem gói đầu tiên';

  @override
  String get pkgDeleteMedia => 'Xoá luôn media đã nhập cùng gói';

  @override
  String pkgDeleteMediaNote(String size) {
    return 'Giải phóng $size. Đây là bản sao app tạo khi nhập, không phải tệp gốc.';
  }

  @override
  String get pkgDeleteChecking => 'Đang kiểm tra media của dự án…';

  @override
  String get pkgDeletePacking =>
      'Đang xuất gói dự án này. Chờ xong hoặc huỷ rồi xoá.';

  @override
  String get pkgFromPackage => 'Từ gói';

  @override
  String pkgImportedAt(String time) {
    return 'Nhập từ gói $time';
  }

  @override
  String get projectInfo => 'Thông tin dự án';

  @override
  String get relink => 'Liên kết lại';

  @override
  String get relinkMenu => 'Liên kết lại…';

  @override
  String get relinkTitle => 'Liên kết lại tệp media';

  @override
  String get relinkHint =>
      'Chọn tệp gốc của từng media. Các media khác có tệp gốc nằm cùng thư mục được liên kết luôn.';

  @override
  String get relinkPick => 'Chọn tệp…';

  @override
  String get relinkRowDone => 'Đã liên kết';

  @override
  String relinkDone(int count) {
    return 'Đã liên kết $count tệp';
  }

  @override
  String relinkCut(int count) {
    return '$count clip bị cắt ngắn vì tệp mới ngắn hơn, cần kiểm tra lại';
  }

  @override
  String get relinkReading => 'Đang kiểm tra tệp…';

  @override
  String get relinkFailed => 'Không liên kết được';

  @override
  String relinkUnreadable(String name, String reason) {
    return '$name: $reason.';
  }

  @override
  String get relinkOtherLengthTitle => 'Thời lượng khác file cũ';

  @override
  String relinkOtherLength(String now, String was, String seconds) {
    return 'File mới dài $now — khác file cũ $was (lệch $seconds giây). Điểm cắt có thể không còn đúng nội dung.';
  }

  @override
  String get relinkOtherFileTitle => 'Đây là tệp khác';

  @override
  String relinkOtherFile(String file, String name) {
    return '$file không phải tệp gốc của $name, chỉ có thời lượng khớp. Hình và tiếng có thể khác với lúc dựng.';
  }

  @override
  String relinkOtherKind(String name, String want, String file, String got) {
    return '$name là $want, còn $file là $got. Hãy chọn tệp cùng loại.';
  }

  @override
  String get relinkUse => 'Vẫn dùng';

  @override
  String get relinkOther => 'Chọn file khác';

  @override
  String get relinkExporting =>
      'Đang xuất video. Chờ xuất xong hoặc huỷ rồi liên kết lại.';

  @override
  String get relinkPacking =>
      'Đang xuất gói dự án này. Chờ xong hoặc huỷ rồi liên kết lại.';

  @override
  String missingMediaBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clip thiếu tệp',
      zero: 'Thiếu tệp media',
    );
    return '$_temp0';
  }

  @override
  String get avolVoice => 'Giảm nhạc khi có giọng';

  @override
  String avolVoiceHint(String level) {
    return 'Khi có người nói, nhạc còn $level';
  }

  @override
  String get avolTitle => 'Âm lượng theo cảnh';

  @override
  String get avolModeVoice => 'Khi có giọng';

  @override
  String get avolModeScenes => 'Theo cảnh';

  @override
  String get avolNeedUpdate => 'Cần cập nhật app để tự chỉnh âm lượng nhạc';

  @override
  String avolSearching(String percent) {
    return 'Đang tìm đoạn nói… $percent%';
  }

  @override
  String avolApplied(int count) {
    return '✓ Đã áp · $count điểm';
  }

  @override
  String avolManual(int count) {
    return '$count điểm đặt tay';
  }

  @override
  String get avolEdited => 'đã chỉnh tay';

  @override
  String get avolIntroVoice =>
      'App tìm những đoạn có người nói rồi hạ nhạc ở đó. Việc này chạy trên máy, trong lúc đó vẫn dựng được.';

  @override
  String get avolIntroScenes =>
      'App chia video thành đoạn nói, timelapse và b-roll rồi đặt mức nhạc cho từng đoạn. Việc này chạy trên máy, trong lúc đó vẫn dựng được.';

  @override
  String get avolApply => 'Áp mức theo cảnh';

  @override
  String get avolReapply => 'Áp lại';

  @override
  String get avolClear => 'Xoá toàn bộ điểm';

  @override
  String get avolStale => 'Cảnh đã thay đổi';

  @override
  String get avolStepNote => 'Mỗi lần áp = 1 bước hoàn tác';

  @override
  String get avolLevels => 'Bảng mức';

  @override
  String get avolLevelsEdit => 'Sửa ›';

  @override
  String get avolLevelsTitle => 'Mức nhạc theo cảnh';

  @override
  String get avolLevelsNote => 'Nhân với âm lượng clip hiện có.';

  @override
  String get avolLevelsScope =>
      'Dùng chung cho mọi dự án. Clip đã áp giữ mức cũ tới khi bấm Áp lại.';

  @override
  String get avolLevelsDefault => 'Về mặc định';

  @override
  String avolLevelsLow(String level) {
    return 'Mức \"dưới lời nói\" $level thấp hơn 0,1: nhạc gần như mất. Khi tự áp, app không đặt dưới 0,1.';
  }

  @override
  String get avolRowSpeech => 'Dưới lời nói';

  @override
  String get avolRowBroll => 'B-roll không lời';

  @override
  String get avolRowQuiet => 'Không có lời nói';

  @override
  String get avolRowFilm => 'Cảnh \"phim\"';

  @override
  String get avolKindSpeech => 'Nói';

  @override
  String get avolKindQuiet => 'Không nói';

  @override
  String get avolKindBroll => 'B-roll';

  @override
  String get avolKindTimelapse => 'Timelapse';

  @override
  String get avolKindTeaser => 'Teaser';

  @override
  String get avolKindMontage => 'Montage';

  @override
  String get avolKindMagic => 'Magic';

  @override
  String get avolKindFilm => 'Phim';

  @override
  String get avolStrip => 'Cảnh';

  @override
  String get avolSceneHere => 'Cảnh ở playhead';

  @override
  String get avolSceneAuto => 'tự nhận';

  @override
  String get avolSceneManual => 'đặt tay';

  @override
  String get avolSceneReset => 'Về tự nhận';

  @override
  String get avolSceneNote =>
      'Đổi = đặt tay cho đoạn này (dấu ◤ trên dải Cảnh). Bấm Áp lại để nhạc đổi theo.';

  @override
  String get avolSceneNone => 'Chưa có cảnh ở playhead';

  @override
  String get avolPoint => 'Điểm đang chọn';

  @override
  String get avolPointNone =>
      'Bấm một điểm trên đường âm lượng để sửa. Alt+nhấp để thêm điểm.';

  @override
  String get avolPointNoneTouch =>
      'Chạm một điểm trên đường âm lượng để sửa. Nhấn giữ trên đường để thêm điểm.';

  @override
  String get avolPointTime => 'Thời điểm';

  @override
  String get avolPointLevel => 'Mức';

  @override
  String get avolPointDelete => 'Xoá điểm';

  @override
  String get avolPointSet => 'Đặt mức…';

  @override
  String get avolPointScene => 'Về mức theo cảnh';

  @override
  String get avolPointPrev => 'Điểm trước';

  @override
  String get avolPointNext => 'Điểm sau';

  @override
  String get avolPointAdd => 'Thêm điểm ở playhead';

  @override
  String get avolLess => 'Giảm 0,05';

  @override
  String get avolMore => 'Tăng 0,05';

  @override
  String get avolSilent => 'im lặng';

  @override
  String avolLevelAt(String level) {
    return 'Mức nhạc tại playhead: $level';
  }

  @override
  String avolChipScenes(int count) {
    return 'theo cảnh · $count điểm';
  }

  @override
  String avolChipVoice(int count) {
    return 'khi có giọng · $count điểm';
  }

  @override
  String avolChipManual(int count) {
    return '$count điểm';
  }

  @override
  String get avolChipStale => 'cảnh đã đổi';

  @override
  String avolDone(int count) {
    return 'Đã đặt $count điểm âm lượng';
  }

  @override
  String get avolNoSpeech => 'Không thấy đoạn nói nào';

  @override
  String avolUnheard(int count, String names) {
    return 'Không nghe được $count clip (mất tệp hoặc không đọc được), coi như im lặng: $names';
  }

  @override
  String avolSkipped(int count) {
    return '$count clip nhạc thay thế của vùng được giữ nguyên';
  }

  @override
  String avolKept(int count) {
    return 'giữ $count điểm sửa tay';
  }

  @override
  String get avolClamped => 'mức dưới lời nói được nâng lên 0,1';

  @override
  String get avolCleared => 'Đã xoá các điểm âm lượng';

  @override
  String get avolResetTitle => 'Đưa âm lượng clip nhạc về 100%?';

  @override
  String avolResetBody(String percent) {
    return 'Clip nhạc đang ở $percent%. Mức tự áp nhân với âm lượng này, nên nhạc sẽ nhỏ hơn bảng mức.';
  }

  @override
  String get avolResetYes => 'Đưa về 100%';

  @override
  String avolResetNo(String percent) {
    return 'Giữ $percent%';
  }

  @override
  String get avolKeepTitle => 'Áp lại theo cảnh hiện tại?';

  @override
  String avolKeepBody(int count) {
    return '$count điểm bạn đã sửa tay. Giữ các điểm đó hay dựng lại toàn bộ?';
  }

  @override
  String get avolOverwrite => 'Ghi đè tất cả';

  @override
  String get avolKeep => 'Giữ điểm sửa tay';

  @override
  String get avolEnabled => 'Dùng đường âm lượng';

  @override
  String get avolAll => 'Áp cho mọi clip nhạc';

  @override
  String avolSceneItem(String kind, String level) {
    return '$kind · mức $level';
  }

  @override
  String get errAvolOutdated =>
      'Video vẫn đang thay đổi. Dừng sửa rồi bấm Áp lại.';

  @override
  String get errAvolRunning => 'Đang tìm đoạn nói cho lần áp trước';

  @override
  String get errBadGain => 'Mức phải từ 0 đến 2';

  @override
  String get errPointGone => 'Điểm âm lượng này không còn nữa';

  @override
  String get errNoKeyframes => 'Clip chưa có điểm âm lượng';

  @override
  String get tsPhone =>
      'Tự dựng talkshow chỉ có trên máy tính (Windows, macOS)';

  @override
  String get tsNeedUpdate => 'Cần cập nhật app để tự dựng talkshow';

  @override
  String get tsSessions => 'Buổi live';

  @override
  String get tsNew => 'Buổi mới';

  @override
  String get tsPickFiles => 'Chọn tệp trên máy…';

  @override
  String get tsDrop => 'Thả tệp để tạo buổi live mới';

  @override
  String get tsDropNote =>
      'Thả một hoặc nhiều tệp vào cửa sổ để tạo buổi mới. Mỗi tệp = một buổi.';

  @override
  String get tsEmptyTitle => 'Chưa có buổi live nào';

  @override
  String get tsEmptyBody =>
      'Chọn tệp ghi buổi live (tối đa 4 giờ). App tìm từng câu hỏi và câu trả lời, bạn duyệt rồi mới tạo dự án.';

  @override
  String get tsAdding => 'Đang đọc tệp…';

  @override
  String tsAddFailed(String name, String reason) {
    return 'Không thêm được $name: $reason';
  }

  @override
  String get tsKnown => 'Nguồn này đã có trong danh sách buổi live';

  @override
  String get tsNoVideo => 'tệp không có hình';

  @override
  String get tsNoAudio => 'tệp không có tiếng';

  @override
  String get tsUnreadable => 'app không đọc được tệp này';

  @override
  String get tsStWaiting => 'Chờ bắt đầu';

  @override
  String get tsStQueued => 'Đang chờ';

  @override
  String get tsStAnalyzing => 'Đang phân tích';

  @override
  String get tsStInterrupted => 'Bị dừng giữa chừng';

  @override
  String get tsStReady => 'Sẵn sàng duyệt';

  @override
  String get tsStCreated => 'Đã tạo dự án';

  @override
  String get tsStNoQuestions => 'Không có câu hỏi';

  @override
  String get tsStNoSpeech => 'Không có lời nói';

  @override
  String get tsStFailed => 'Lỗi';

  @override
  String get tsStDamaged => 'Dữ liệu buổi bị hỏng';

  @override
  String get tsStTooLong => 'Dài quá 4 giờ';

  @override
  String tsQueuedNote(int count) {
    return 'Chạy sau $count buổi khác';
  }

  @override
  String tsReadyNote(int count, int flagged) {
    return '$count đề xuất · $flagged cần xem';
  }

  @override
  String get tsRunNext => 'Chạy buổi này kế tiếp';

  @override
  String get tsRelink => 'Liên kết lại nguồn…';

  @override
  String get tsDelete => 'Xoá buổi';

  @override
  String tsDeleteTitle(String name) {
    return 'Xoá buổi $name?';
  }

  @override
  String get tsDeleteBody =>
      'Các đề xuất và chỉnh sửa của buổi này sẽ mất. Tệp nguồn và dự án đã tạo giữ nguyên.';

  @override
  String get tsDamagedBody =>
      'Không đọc được dữ liệu duyệt của buổi này. Các buổi khác không ảnh hưởng. Xoá buổi rồi thêm lại tệp nguồn để làm lại.';

  @override
  String get tsDamagedDelete => 'Xoá dữ liệu hỏng';

  @override
  String get tsSource => 'Nguồn';

  @override
  String get tsLiveDate => 'Ngày live (giờ VN)';

  @override
  String get tsDateFromName => 'Lấy từ tên tệp. Sửa được.';

  @override
  String get tsDateFromFile => 'Lấy từ ngày của tệp — kiểm lại giúp. Sửa được.';

  @override
  String get tsDateTyped => 'Do bạn nhập';

  @override
  String get tsDateBad => 'Nhập ngày dạng MM/DD/YYYY';

  @override
  String tsNames(String project, String file) {
    return 'Tên sẽ dùng: $project và $file…';
  }

  @override
  String get tsFrame => 'Khung nguồn';

  @override
  String tsFrameWhole(String size) {
    return 'Nguồn $size → dùng nguyên khung.';
  }

  @override
  String tsFrameCrop(String size, String left, String right) {
    return 'Nguồn $size → giữ $left–$right% chiều ngang, không mã hoá lại.';
  }

  @override
  String get tsRules => 'Quy tắc…';

  @override
  String get tsRulesChanged => 'Đang dùng quy tắc đã sửa';

  @override
  String get tsRulesDefault => 'Đang dùng quy tắc mặc định';

  @override
  String get tsPreflight => 'Kiểm tra trước khi chạy';

  @override
  String get tsModelOk => 'Mô hình nhận dạng tiếng Việt đã có';

  @override
  String get tsModelMissing => 'Chưa có mô hình nhận dạng tiếng Việt';

  @override
  String tsDiskOk(String free) {
    return 'Chỗ trống trên ổ: $free';
  }

  @override
  String tsDiskLow(String free, String need) {
    return 'Ổ chỉ còn $free — cần ít nhất $need để phân tích';
  }

  @override
  String tsTooLong(String length) {
    return 'Nguồn dài $length — tự dựng hỗ trợ tối đa 4 giờ. Hãy cắt nguồn thành các phần ≤ 4 giờ rồi chạy từng phần.';
  }

  @override
  String get tsLocalNote =>
      'Chạy nền, xử lý trên máy, không gửi media đi đâu. Bạn vẫn dựng dự án khác được.';

  @override
  String get tsStart => 'Bắt đầu phân tích';

  @override
  String get tsResume => 'Chạy tiếp';

  @override
  String tsStartAll(int count) {
    return 'Bắt đầu tất cả ($count)';
  }

  @override
  String get tsInterruptedNote =>
      'App bị tắt khi đang phân tích. Phần đã nhận dạng được giữ lại, chạy tiếp sẽ nhanh hơn.';

  @override
  String tsAnalyzingTitle(String name) {
    return 'Đang phân tích buổi $name';
  }

  @override
  String tsQueuedTitle(String name) {
    return 'Buổi $name đang chờ';
  }

  @override
  String get tsBusyNote =>
      'Đang đợi việc nhận dạng khác của app xong rồi mới chạy.';

  @override
  String tsEtaMin(int count) {
    return 'Còn khoảng $count phút';
  }

  @override
  String get tsEtaSoon => 'Còn chưa tới 1 phút';

  @override
  String get tsStepSpeech => 'Nhận dạng lời nói có mốc từng từ';

  @override
  String get tsStepMeasure => 'Đo độ to và độ sáng khung hình';

  @override
  String get tsStepSave => 'Lưu kết quả';

  @override
  String get tsStepFind => 'Tìm câu hỏi và áp bộ quy tắc';

  @override
  String get tsCancel => 'Huỷ phân tích';

  @override
  String get tsCancelNote =>
      'Huỷ không tạo gì; kết quả dở dang không được dùng.';

  @override
  String get tsCancelling => 'Đang huỷ…';

  @override
  String tsCancelTitle(String name) {
    return 'Huỷ phân tích buổi $name?';
  }

  @override
  String get tsCancelBody =>
      'Không có gì được tạo. Kết quả nhận dạng lời nói đã có vẫn giữ để lần sau chạy nhanh hơn.';

  @override
  String get tsKeepGoing => 'Tiếp tục phân tích';

  @override
  String get tsBackground => 'Chạy nền & về Dự án';

  @override
  String tsFailed(String reason) {
    return 'Dừng phân tích: $reason. Kết quả dở dang không được dùng.';
  }

  @override
  String get tsRetry => 'Thử lại';

  @override
  String get tsErrMissing => 'không tìm thấy tệp nguồn';

  @override
  String get tsErrDisk => 'ổ đĩa đầy';

  @override
  String get tsErrModel => 'chưa có mô hình nhận dạng tiếng Việt';

  @override
  String tsErrOther(String code) {
    return 'không đọc được tệp nguồn ($code)';
  }

  @override
  String get tsOtherSource =>
      'Tệp này có nội dung khác nguồn đã phân tích nên không liên kết được.';

  @override
  String tsNoSpeechTitle(String name) {
    return 'Không có lời nói trong buổi $name';
  }

  @override
  String get tsNoSpeechBody =>
      'Không tạo clip. Có thể tạo một dự án 16:9 gồm toàn bộ nguồn để dựng tay.';

  @override
  String tsNoQTitle(String name) {
    return 'Không có câu hỏi nghe được trong buổi $name';
  }

  @override
  String get tsNoQBody => 'Có lời nói nhưng không khớp dấu hiệu câu hỏi nào.';

  @override
  String get tsWholeProject => 'Tạo dự án toàn nguồn';

  @override
  String tsSeeDropped(int count) {
    return 'Xem đã loại ($count)';
  }

  @override
  String get tsManualClip => 'Clip thủ công';

  @override
  String tsReadyTitle(String name) {
    return 'Buổi $name sẵn sàng duyệt';
  }

  @override
  String get tsReview => 'Duyệt đề xuất';

  @override
  String get tsOpenHighlight => 'Mở dự án highlight';

  @override
  String get tsOpenLong => 'Mở bản talkshow dài';

  @override
  String get tsOpenLive => 'Mở lại buổi live nguồn';

  @override
  String get tsFromMedia => 'Tự dựng talkshow từ file này';

  @override
  String tsSharedMutes(int count) {
    return 'Dự án khác của buổi này đã che $count chỗ mà ở đây còn nghe thấy.';
  }

  @override
  String get tsSharedTake => 'Che giống vậy';

  @override
  String get tsSharedLater => 'Để sau';

  @override
  String tsSharedMenu(int count) {
    return 'Che giống dự án khác của buổi này ($count)';
  }

  @override
  String get tsOpenSource => 'Mở dự án toàn nguồn';

  @override
  String tsMadeNames(String names) {
    return 'Đã tạo: $names';
  }

  @override
  String get tsProjectGone => 'Dự án này không còn trong danh sách';

  @override
  String tsBarRunning(String name, int percent) {
    return 'Phân tích buổi $name: $percent%';
  }

  @override
  String tsBarReady(String name, int count) {
    return 'Buổi $name sẵn sàng duyệt · $count đề xuất';
  }

  @override
  String tsBarNone(String name) {
    return 'Buổi $name: không có câu hỏi nào';
  }

  @override
  String tsBarFailed(String name) {
    return 'Phân tích buổi $name bị lỗi';
  }

  @override
  String get tsOpen => 'Mở';

  @override
  String get tsRulesTitle => 'Quy tắc tự dựng';

  @override
  String get tsRulesNote =>
      'Dùng chung cho mọi buổi trên máy này. Buổi đã duyệt chỉ đổi khi bấm “Chạy lại bộ quy tắc”.';

  @override
  String get tsRBrightness => 'Phân loại khung hình theo độ sáng';

  @override
  String get tsRDark => 'Là nói chuyện khi độ sáng dưới';

  @override
  String get tsRMin => 'Ngắn nhất (giây)';

  @override
  String get tsRShort => 'Vào mục “Ngắn” khi dưới (giây)';

  @override
  String get tsRMax => 'Gắn cờ dài khi quá (giây)';

  @override
  String get tsRHead => 'Đệm trước chữ đầu (giây)';

  @override
  String get tsRTail => 'Đệm sau chữ cuối (giây)';

  @override
  String get tsRLimit => 'Giới hạn số clip chọn sẵn';

  @override
  String get tsRLimitN => 'Nhiều nhất';

  @override
  String get tsRCrop => 'Khung cắt cho nguồn ngang rộng hơn 16:9';

  @override
  String get tsRCropAuto => 'Tự lấy 16:9 ở giữa';

  @override
  String get tsRCropHand => 'Giữ từ … đến … % chiều ngang';

  @override
  String get tsRWords => 'Danh sách từ';

  @override
  String get tsRWordsNote => 'Mỗi dòng một mục. Dấu * thay cho 0–3 từ.';

  @override
  String get tsRNames => 'Từ điển tên riêng';

  @override
  String get tsRNamesNote =>
      'Mỗi dòng: nghe được = viết đúng. Ví dụ: Bi Bô, Bi Bo = BiBo';

  @override
  String tsRNamesBad(int line) {
    return 'Dòng $line chưa đúng dạng “nghe được = viết đúng”';
  }

  @override
  String get tsROrder => 'Cần: ngắn nhất ≤ mục “Ngắn” ≤ gắn cờ dài';

  @override
  String get tsRReset => 'Về mặc định';

  @override
  String get tsRSave => 'Lưu';

  @override
  String get tsWStrong => 'Dấu hiệu câu hỏi mạnh';

  @override
  String get tsWWeak => 'Dấu hiệu câu hỏi yếu';

  @override
  String get tsWLead => 'Chữ đầu câu bỏ đi';

  @override
  String get tsWTrail => 'Chữ cuối bỏ đi';

  @override
  String get tsWAnswerEnd => 'Chuyển sang chuyện khác (kết thúc câu trả lời)';

  @override
  String get tsWSong => 'Trả lời bằng bài hát';

  @override
  String get tsWDrop => 'Tự loại (các từ cùng có mặt, nối bằng dấu +)';

  @override
  String get tsWSuggest => 'Gợi ý loại';

  @override
  String get tsWPhone => 'Gọi điện';

  @override
  String get tsWEnd => 'Hết phần nói chuyện';

  @override
  String get tsWLong => 'Bỏ ở bản dài';

  @override
  String get tsProposals => 'Đề xuất highlight';

  @override
  String tsTabMain(int count) {
    return 'Đề xuất $count';
  }

  @override
  String tsTabShort(int count) {
    return 'Ngắn $count';
  }

  @override
  String tsTabDropped(int count) {
    return 'Đã loại $count';
  }

  @override
  String get tsTabShortTip => 'Ngắn — cân nhắc';

  @override
  String get tsFAll => 'Tất cả';

  @override
  String tsFFlagged(int count) {
    return 'Có cờ $count';
  }

  @override
  String tsFUnseen(int count) {
    return 'Chưa xem $count';
  }

  @override
  String tsPicked(int count, String length) {
    return 'Đã chọn $count · tổng $length';
  }

  @override
  String get tsPickAll => 'Chọn hết';

  @override
  String get tsPickNone => 'Bỏ chọn hết';

  @override
  String get tsNoneHere => 'Không có mục nào';

  @override
  String get tsNoneFilter => 'Không có mục nào khớp bộ lọc';

  @override
  String get tsRestore => 'Khôi phục';

  @override
  String tsFlOver(String length) {
    return 'Dài hơn $length';
  }

  @override
  String get tsFlNext => 'Mép cuối chạm câu kế';

  @override
  String get tsFlSong => 'Trả lời bằng bài hát';

  @override
  String get tsFlUnclear => 'Câu hỏi không rõ';

  @override
  String get tsFlAnti => 'Gợi ý loại: anti-fan';

  @override
  String get tsFlOne => 'Gợi ý loại: trả lời 1 câu';

  @override
  String get tsFlPhone => 'Gợi ý loại: gọi điện';

  @override
  String get tsFlEdge => 'Mép ước lượng — nghe lại';

  @override
  String get tsFlTitle => 'Chữ dài — nên rút gọn';

  @override
  String tsFlCuts(int count) {
    return '$count đoạn bỏ';
  }

  @override
  String get tsFlEdited => 'Đã chỉnh tay';

  @override
  String get tsFlManual => 'Thủ công';

  @override
  String get tsFlNoTitle => 'Chưa có chữ tiêu đề';

  @override
  String get tsFlStale => 'Không còn trong kết quả mới';

  @override
  String tsFlLimit(int count) {
    return 'Vượt giới hạn $count clip';
  }

  @override
  String get tsWhyGame => 'Trong phần không nói chuyện';

  @override
  String get tsWhyBefore => 'Trước câu hỏi đầu tiên';

  @override
  String get tsWhyAfter => 'Sau khi hết phần nói chuyện';

  @override
  String get tsWhyShort => 'Chat quá ngắn';

  @override
  String get tsWhyRecruit => 'Câu hỏi tuyển dụng';

  @override
  String get tsWhySong => 'Nhạc không phải trả lời';

  @override
  String get tsWhyNoQ => 'Không có câu hỏi';

  @override
  String get tsWhyOther => 'Bị quy tắc loại';

  @override
  String get tsModeHl => 'Highlight 9:16';

  @override
  String get tsModeSrc => 'Nguồn 16:9';

  @override
  String tsPiece(int n, int count, int cuts) {
    return 'Đoạn $n/$count · tự nhảy qua $cuts đoạn bỏ';
  }

  @override
  String get tsBuilding => 'Đang dựng hình xem trước…';

  @override
  String tsPreviewFailed(String reason) {
    return 'Không xem trước được: $reason';
  }

  @override
  String get tsNoPicture => 'Máy này chưa xem trước được hình';

  @override
  String get tsPlay => 'Phát / dừng';

  @override
  String get tsToStart => 'Về đầu clip';

  @override
  String get tsToEnd => 'Tới cuối clip';

  @override
  String get tsFrameBack => 'Lùi 1 khung';

  @override
  String get tsFrameNext => 'Tới 1 khung';

  @override
  String tsPos(String time) {
    return 'nguồn $time';
  }

  @override
  String tsDetail(int n, int count) {
    return 'Đề xuất $n / $count';
  }

  @override
  String get tsDetailNone =>
      'Chọn một đề xuất để xem, hoặc đặt I và O trên nguồn để tạo clip thủ công.';

  @override
  String get tsPrev => 'Đề xuất trước';

  @override
  String get tsNext => 'Đề xuất kế';

  @override
  String get tsTitleLabel => 'Chữ câu hỏi trên màn hình';

  @override
  String get tsTitleHint => 'Để trống nếu chưa có';

  @override
  String get tsTitleReset => 'Về đề xuất';

  @override
  String get tsTitleAuto => 'Lấy câu hỏi trong đoạn';

  @override
  String get tsTitleNone => 'Không nghe thấy câu hỏi nào trong đoạn này';

  @override
  String tsHeard(String text) {
    return 'Nghe được: “$text”';
  }

  @override
  String get tsEdgeStart => 'Mép đầu';

  @override
  String get tsEdgeEnd => 'Mép cuối';

  @override
  String get tsEdgeBad => 'Nhập giờ dạng 0:44:05.240';

  @override
  String get tsMinus10 => 'Lùi 10 ms';

  @override
  String get tsPlus10 => 'Tiến 10 ms';

  @override
  String get tsHear => 'Nghe quanh mép';

  @override
  String get tsAtPlayhead => 'Đặt tại con chạy';

  @override
  String tsCuts(int count) {
    return 'Đoạn bỏ ($count)';
  }

  @override
  String get tsCutsHint => 'Kéo chọn trên sóng âm rồi bấm Del để bỏ một đoạn.';

  @override
  String get tsCutDonate => 'đọc donate khác';

  @override
  String get tsCutSide => 'câu hỏi phụ';

  @override
  String get tsCutReplay => 'đọc lại donate';

  @override
  String get tsCutHand => 'bỏ tay';

  @override
  String get tsCutRemove => 'Bỏ đoạn này khỏi danh sách';

  @override
  String get tsCutDo => 'Bỏ đoạn đang chọn';

  @override
  String tsCutAdded(String seconds, String length) {
    return 'Đã thêm đoạn bỏ $seconds s · clip còn $length';
  }

  @override
  String get tsLength => 'Thời lượng';

  @override
  String tsLengthNote(String source, String cut) {
    return '$source nguồn − $cut s bỏ';
  }

  @override
  String get tsRemoveManual => 'Xoá clip thủ công';

  @override
  String tsManualAdded(String length) {
    return 'Đã thêm clip thủ công · $length';
  }

  @override
  String tsMarkIn(String time) {
    return 'Đã đặt đầu clip tại $time. Tới cuối đoạn rồi bấm O.';
  }

  @override
  String tsMarkOut(String time) {
    return 'Đã đặt cuối clip tại $time. Tới đầu đoạn rồi bấm I.';
  }

  @override
  String get tsWholeLive => 'Cả buổi';

  @override
  String get tsTierDetail => 'Chi tiết';

  @override
  String get tsTalk => 'Nói chuyện';

  @override
  String get tsGame => 'Không nói chuyện';

  @override
  String tsTalkRange(String start, String end) {
    return 'Phần nói chuyện chính $start → $end';
  }

  @override
  String get tsTalkRangeNote => 'Kéo ngoặc để sửa. Dùng cho bản talkshow dài.';

  @override
  String get tsNoTalk =>
      'Không thấy đoạn khung hình tối nào nên cả buổi được coi là nói chuyện.';

  @override
  String get tsSnap => 'Mép không cắt chữ';

  @override
  String get tsZoomIn => 'Phóng to';

  @override
  String get tsZoomOut => 'Thu nhỏ';

  @override
  String get tsZoomClip => 'Vừa clip';

  @override
  String tsPadStart(String word, String seconds) {
    return 'trước chữ đầu “$word” $seconds s';
  }

  @override
  String tsPadEnd(String word, String seconds) {
    return 'sau chữ cuối “$word” $seconds s';
  }

  @override
  String tsGapNext(String seconds) {
    return 'cách chữ sau $seconds s';
  }

  @override
  String tsCutsWord(String word) {
    return 'Mép đang cắt vào chữ “$word”';
  }

  @override
  String get tsTouches => 'Mép cuối rơi vào câu hỏi kế tiếp.';

  @override
  String tsMoveBefore(String word) {
    return 'Dời về trước “$word”';
  }

  @override
  String tsMoveAfter(String word) {
    return 'Dời ra sau “$word”';
  }

  @override
  String get tsNoWords => 'Không có chữ nào quanh đây';

  @override
  String get tsGone =>
      'Kết quả phân tích của buổi này đã bị xoá khỏi kho. Phân tích lại để xem chữ và sóng âm; các chỉnh sửa của bạn được giữ.';

  @override
  String get tsAgain => 'Phân tích lại';

  @override
  String get tsNarrow => 'Mở rộng cửa sổ để duyệt';

  @override
  String get tsPaneList => 'Danh sách';

  @override
  String get tsPaneDetail => 'Chi tiết';

  @override
  String get tsRerun => 'Chạy lại bộ quy tắc…';

  @override
  String get tsRerunTitle => 'Chạy lại bộ quy tắc';

  @override
  String get tsRerunBody =>
      'Áp trên kết quả phân tích đã lưu, không phân tích lại nguồn. Là một bước hoàn tác.';

  @override
  String tsRerunEdited(int count) {
    return '$count đề xuất bạn đã chỉnh tay';
  }

  @override
  String get tsRerunKeep => 'Giữ bản đã chỉnh (khuyên dùng)';

  @override
  String get tsRerunReplace => 'Thay bằng kết quả mới';

  @override
  String get tsRerunManual => 'Clip thủ công luôn được giữ.';

  @override
  String get tsRerunDo => 'Chạy lại';

  @override
  String tsRerunDone(int count) {
    return 'Đã chạy lại: $count đề xuất';
  }

  @override
  String tsCreate(int count) {
    return 'Tạo dự án ($count)';
  }

  @override
  String tsCreateTitle(String name) {
    return 'Tạo dự án từ buổi $name';
  }

  @override
  String tsCreateHl(String name) {
    return 'Highlight 9:16 · $name';
  }

  @override
  String tsCreateHlNote(int count, String length) {
    return '$count clip · tổng $length · 1080×1920 30 fps · chữ tiêu đề và phụ đề theo mẫu highlight';
  }

  @override
  String tsCreateLong(String name) {
    return 'Talkshow dài 16:9 · $name';
  }

  @override
  String tsCreateLongNote(String start, String end, String length) {
    return '$start → $end · còn $length sau khi bỏ phần không nói chuyện, đoạn đọc mật khẩu, chờ và gọi điện · không có chữ';
  }

  @override
  String get tsCreateNoHl => 'Chưa chọn đề xuất nào';

  @override
  String get tsCreateNoLong => 'Không có phần nói chuyện để dựng bản dài';

  @override
  String tsCreateMany(int count) {
    return 'Một dự án chứa tối đa $count clip. Bỏ chọn bớt.';
  }

  @override
  String tsCreateUnseen(int count) {
    return '$count đề xuất có cờ chưa xem';
  }

  @override
  String get tsCreateSee => 'Xem các mục này';

  @override
  String tsCreateTaken(String wanted, String name) {
    return '$wanted đã có → sẽ dùng $name';
  }

  @override
  String tsCreateUntitled(int count) {
    return '$count clip thủ công chưa có chữ → app tự tìm câu hỏi trong đoạn khi tạo (không chặn)';
  }

  @override
  String get tsCreateCopy => 'Không chép media, dùng nguồn gốc';

  @override
  String get tsCreateScan =>
      'Lần đầu mở dự án highlight, app tự quét từ tục rồi mở phần duyệt — không tự áp dụng.';

  @override
  String tsCreateDo(int count) {
    return 'Tạo $count dự án';
  }

  @override
  String get tsCreating => 'Đang tạo dự án…';

  @override
  String tsDone(int count) {
    return 'Đã tạo $count dự án';
  }

  @override
  String tsDoneHl(String name, int count) {
    return '$name · $count clip highlight';
  }

  @override
  String tsDoneLong(String name, String length) {
    return '$name · $length · 16:9';
  }

  @override
  String tsDoneRenamed(String wanted, String name) {
    return 'Tên đã đổi vì trùng: $wanted → $name';
  }

  @override
  String tsDoneUntitled(String codes) {
    return 'Chưa có chữ tiêu đề: $codes';
  }

  @override
  String get tsDoneBack => 'Về danh sách buổi';

  @override
  String tsCreateError(String reason) {
    return 'Không tạo được dự án: $reason';
  }

  @override
  String get tsSaveError =>
      'Không lưu được thay đổi vào ổ đĩa. App sẽ thử lại ở lần sửa kế tiếp.';

  @override
  String get tsKeys => 'Phím tắt';

  @override
  String get tsKeysBody =>
      '↑ ↓ đổi đề xuất · X chọn/bỏ · Space phát · ← → 1 khung (Shift 1 giây) · I O đặt mép · E đổi mép · Alt ← → 10 ms (Alt Shift 50 ms) · P nghe mép · Del đoạn bỏ · F2 sửa chữ · Mod Enter tạo dự án';

  @override
  String get tsCutSong => 'nhạc';

  @override
  String get parts => 'Phần';

  @override
  String get partOne => 'Phần';

  @override
  String partN(String n) {
    return 'Phần $n';
  }

  @override
  String get partSplit => 'Chia phần tại playhead';

  @override
  String get partSplitHint =>
      'Cắt bản dài thành hai phần, mỗi phần xuất một file. Timeline giữ nguyên.';

  @override
  String get partMerge => 'Gộp vào phần trước';

  @override
  String get partMergeNext => 'Gộp vào phần sau';

  @override
  String partSource(String range) {
    return 'nguồn $range';
  }

  @override
  String get partSourceLabel => 'Trong nguồn';

  @override
  String get partCodeHint => 'Số theo thứ tự các phần';

  @override
  String get partExportOne => 'Xuất phần này';

  @override
  String get partTooShort =>
      'Mỗi phần phải dài ít nhất 1 giây: dời playhead ra xa chỗ chia';

  @override
  String get partHasSubclips =>
      'Dự án đang có clip con nên không chia phần được';

  @override
  String exportParts(String count) {
    return 'Các phần ($count)';
  }

  @override
  String exportNParts(String count) {
    return 'Xuất $count phần';
  }

  @override
  String get thTitle => 'Thumbnail';

  @override
  String get thOpenTip => 'Làm thumbnail cho dự án này';

  @override
  String get thFromMedia => 'Làm thumbnail';

  @override
  String get thFromMediaAsk =>
      'Video này đang nằm trong dự án đang mở. Làm thumbnail ở đâu?';

  @override
  String get thHere => 'Dự án đang mở';

  @override
  String get thNewProject => 'Tạo dự án mới';

  @override
  String get thPart => 'Thumbnail của phần này';

  @override
  String thPartName(String n) {
    return 'Phần $n';
  }

  @override
  String get thBack => 'Dự án';

  @override
  String get thVariants => 'Phương án';

  @override
  String thVariantName(String n) {
    return 'Phương án $n';
  }

  @override
  String thCopyName(String n) {
    return '$n (bản sao)';
  }

  @override
  String get thAddVariant => 'Thêm phương án trống';

  @override
  String get thVariantsFull => 'Đã đủ 12 phương án';

  @override
  String get thLayersFull => 'Đã đủ 20 lớp trong phương án này';

  @override
  String get thChoose => 'Đánh dấu đã chọn';

  @override
  String get thDuplicate => 'Nhân bản';

  @override
  String get thRename => 'Đổi tên';

  @override
  String get thDelete => 'Xoá';

  @override
  String get thTemplates => 'Mẫu bố cục';

  @override
  String get thTemplateApply => 'Áp cho phương án này';

  @override
  String get thTemplateNew => 'Tạo phương án mới';

  @override
  String get thTemplateSave => 'Lưu thành mẫu…';

  @override
  String get thTemplateSaveTitle => 'Lưu phương án thành mẫu';

  @override
  String get thTemplateSaveHint =>
      'Khung hình và chữ thành chỗ trống để điền lại. Logo và hình khối được giữ.';

  @override
  String get thTemplateKeepText => 'Giữ nguyên chữ';

  @override
  String get thTemplateName => 'Tên mẫu';

  @override
  String get thTemplateNameTaken => 'Tên này đã có';

  @override
  String thTemplateDeleteAsk(String n) {
    return 'Xoá mẫu “$n”? Không khôi phục được. Các phương án đã làm từ mẫu vẫn còn.';
  }

  @override
  String thTemplateBlank(String n) {
    return 'Khung trống $n';
  }

  @override
  String get thCreator => 'Creator';

  @override
  String get thAll => 'Tất cả';

  @override
  String thNoTemplates(String n) {
    return 'Chưa có mẫu cho $n. Lưu phương án hiện tại thành mẫu.';
  }

  @override
  String get thAuto => 'Gợi ý tự động · Sắp có';

  @override
  String get thEmptyTitle => 'Chưa có phương án nào';

  @override
  String get thEmptyText =>
      'Chọn một mẫu bên dưới hoặc bắt đầu với khung trống.';

  @override
  String get thStartBlank => 'Bắt đầu trống';

  @override
  String get thTooNew =>
      'Bộ thumbnail này do bản app mới hơn tạo. Cập nhật app để mở.';

  @override
  String get thAddText => 'Chữ';

  @override
  String get thAddImage => 'Logo / ảnh';

  @override
  String get thAddShape => 'Hình khối';

  @override
  String get thShapeRect => 'Hình chữ nhật';

  @override
  String get thShapeRound => 'Bo góc';

  @override
  String get thShapeEllipse => 'Hình tròn';

  @override
  String get thNewText => 'Nhập câu chữ';

  @override
  String get thSnap => 'Hút vào cạnh và tâm (giữ Alt để tạm tắt)';

  @override
  String get thGrid => 'Lưới căn';

  @override
  String get thCovered => 'Vùng hay bị che';

  @override
  String get thCoveredTime => 'Thời lượng video';

  @override
  String get thEmptyPhoto => 'Chọn khung hình';

  @override
  String get thEmptyWords => 'Nhập câu chữ';

  @override
  String get thLayers => 'Lớp';

  @override
  String get thLayerPhoto => 'Khung hình';

  @override
  String get thLayerPerson => 'Người';

  @override
  String get thLayerImage => 'Ảnh';

  @override
  String get thLayerShape => 'Hình khối';

  @override
  String get thLayerFade => 'Dải tối';

  @override
  String get thLayerText => 'Chữ';

  @override
  String get thHide => 'Ẩn / hiện';

  @override
  String get thLock => 'Khoá';

  @override
  String get thUnlock => 'Mở khoá';

  @override
  String get thUp => 'Lên một lớp';

  @override
  String get thDown => 'Xuống một lớp';

  @override
  String get thTop => 'Lên trên cùng';

  @override
  String get thBottom => 'Xuống dưới cùng';

  @override
  String get thNothing => 'Chọn một lớp để sửa, hoặc chỉnh nền bên dưới.';

  @override
  String get thPlace => 'Vị trí và kích thước';

  @override
  String get thWidth => 'Rộng';

  @override
  String get thHeight => 'Cao';

  @override
  String get thRatio => 'Khoá tỉ lệ';

  @override
  String get thScale => 'Cỡ';

  @override
  String get thRotate => 'Góc xoay';

  @override
  String get thOpacity => 'Độ đậm';

  @override
  String get thFlipX => 'Lật ngang';

  @override
  String get thFlipY => 'Lật dọc';

  @override
  String get thCrop => 'Cắt xén';

  @override
  String get thLeft => 'Trái';

  @override
  String get thRight => 'Phải';

  @override
  String get thTopSide => 'Trên';

  @override
  String get thBottomSide => 'Dưới';

  @override
  String get thFadeEdges => 'Mờ dần mép';

  @override
  String get thUpscaled => 'Ảnh có thể bị vỡ: đang phóng quá 2 lần cỡ gốc';

  @override
  String get thFrameLost =>
      'Không đổi khung được: file nguồn không còn ở chỗ cũ';

  @override
  String get thContent => 'Nội dung';

  @override
  String get thWordColours => 'Màu từng từ';

  @override
  String get thWordHint => 'Bấm vào từ để đổi màu riêng';

  @override
  String get thWordReset => 'Về màu chung';

  @override
  String get thFont => 'Font chữ';

  @override
  String get thFontMissing =>
      'Máy này không có font này, đang dùng font của app';

  @override
  String get thFontSearch => 'Tìm font';

  @override
  String get thSize => 'Cỡ chữ';

  @override
  String get thUpper => 'In hoa';

  @override
  String get thAlignLeft => 'Căn trái';

  @override
  String get thAlignCenter => 'Căn giữa';

  @override
  String get thAlignRight => 'Căn phải';

  @override
  String get thColour => 'Màu';

  @override
  String get thGradient => 'Chuyển màu';

  @override
  String get thAngle => 'Hướng';

  @override
  String get thOutline => 'Viền';

  @override
  String get thShadow => 'Bóng mềm';

  @override
  String get thBlock => 'Bóng khối';

  @override
  String get thPlate => 'Nền chữ';

  @override
  String get thBlur => 'Độ nhoè';

  @override
  String get thRadius => 'Bo góc';

  @override
  String get thPad => 'Lề';

  @override
  String get thLineHeight => 'Dòng';

  @override
  String get thSpacing => 'Giãn chữ';

  @override
  String get thCurve => 'Độ cong';

  @override
  String get thSameWidth => 'Các dòng cùng bề rộng';

  @override
  String get thBox => 'Hộp chữ';

  @override
  String get thBoxFree => 'Tự do';

  @override
  String get thBoxWrap => 'Tự xuống dòng';

  @override
  String get thBoxShrink => 'Thu vừa khung';

  @override
  String get thBadWord => 'Có từ trong danh sách từ cấm';

  @override
  String get thCover => 'Che thành “piu”';

  @override
  String get thIgnore => 'Bỏ qua';

  @override
  String get thBackground => 'Nền';

  @override
  String get thBgColour => 'Màu';

  @override
  String get thBgGradient => 'Chuyển màu';

  @override
  String get thBgImage => 'Ảnh';

  @override
  String get thBgBlur => 'Mờ ảnh chính';

  @override
  String get thPickImage => 'Chọn ảnh…';

  @override
  String get thFrames => 'Lấy khung hình';

  @override
  String get thRaw => 'Khung gốc';

  @override
  String get thRawTip =>
      'Hình của video gốc, đúng độ phân giải, không chữ và phụ đề';

  @override
  String get thBuilt => 'Khung đã dựng';

  @override
  String get thBuiltTip => 'Đúng như khung xem trước, có chữ, phụ đề và bố cục';

  @override
  String get thVideo => 'Video';

  @override
  String get thNoVideo => 'Dự án chưa có video nào để lấy khung hình';

  @override
  String get thFrameBack => 'Lùi 1 khung';

  @override
  String get thFrameNext => 'Tới 1 khung';

  @override
  String get thSecondBack => 'Lùi 1 giây';

  @override
  String get thSecondNext => 'Tới 1 giây';

  @override
  String get thTake => 'Thêm làm lớp ảnh';

  @override
  String get thSwap => 'Đổi khung cho lớp đang chọn';

  @override
  String get thPicture => 'Ảnh từ máy…';

  @override
  String get thPictureSwap => 'Đổi ảnh…';

  @override
  String get thCutoutHint => 'Muốn chỉ hiện người: nhập ảnh PNG đã tách nền.';

  @override
  String get thCompare => 'So sánh';

  @override
  String get thCompareHint => 'Chọn 2 đến 6 phương án';

  @override
  String get thFullSize => 'Cỡ thật';

  @override
  String get thExport => 'Xuất ảnh…';

  @override
  String get thExportTitle => 'Xuất ảnh thumbnail';

  @override
  String thExportDo(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Xuất $n ảnh',
    );
    return '$_temp0';
  }

  @override
  String get thFormat => 'Định dạng';

  @override
  String get thQuality => 'Chất lượng';

  @override
  String get thLimit => 'Giới hạn';

  @override
  String get thFolder => 'Thư mục';

  @override
  String get thFolderPick => 'Đổi…';

  @override
  String thEmptyWarn(int n) {
    return 'Còn $n ô chưa điền';
  }

  @override
  String get thEmptyVariant => 'Phương án này chưa có gì';

  @override
  String thOverPng(String a, String b) {
    return 'Ảnh PNG $a MB vượt giới hạn $b MB';
  }

  @override
  String thOverJpg(String a, String b) {
    return 'Ảnh JPG vẫn $a MB ở chất lượng thấp nhất, vượt giới hạn $b MB. Nên bớt chi tiết hoặc chọn kích thước nhỏ hơn.';
  }

  @override
  String get thSavePng => 'Lưu PNG';

  @override
  String get thToJpg => 'Chuyển sang JPG';

  @override
  String get thSaveAnyway => 'Vẫn lưu';

  @override
  String get thSkip => 'Bỏ qua';

  @override
  String thDone(String a, String b) {
    return 'Đã lưu $a · $b';
  }

  @override
  String thLowered(int n) {
    return 'đã giảm chất lượng còn $n';
  }

  @override
  String thExportFailed(String n) {
    return 'Không lưu được “$n”. Kiểm tra thư mục và chỗ trống trên ổ đĩa.';
  }

  @override
  String get thReveal => 'Mở thư mục';

  @override
  String get thClose => 'Đóng';

  @override
  String get thFailFrame => 'Không lấy được khung hình này';

  @override
  String get thFailPicture => 'Không mở được ảnh này';

  @override
  String get thFailSave =>
      'Chưa lưu được bộ thumbnail. App sẽ thử lại ở thay đổi tiếp theo.';

  @override
  String get dlDialogTitle => 'Tải video từ link';

  @override
  String get dlPhone =>
      'Tải từ link hiện chỉ có trên máy tính. Hãy tải trên máy tính rồi chuyển gói dự án sang điện thoại.';

  @override
  String get dlNeedUpdate => 'Bản app này chưa kèm trình tải video.';

  @override
  String get dlFromLink => 'Từ link';

  @override
  String get dlReading => 'Đang đọc thông tin video…';

  @override
  String dlSkipped(int n) {
    return 'Mỗi lần tối đa 20 link — đã bỏ qua $n link.';
  }

  @override
  String get dlNoLinks => 'Chưa có link nào. Mỗi dòng một link video YouTube.';

  @override
  String get dlLive => 'Bản ghi livestream';

  @override
  String get dlQuality => 'Chất lượng';

  @override
  String dlAbout(String size) {
    return 'khoảng $size';
  }

  @override
  String dlHigher(int h) {
    return 'Bản ${h}p của video này app chưa mở được nên không có trong danh sách.';
  }

  @override
  String get dlSoundOnly => 'Chỉ tải âm thanh';

  @override
  String get dlSubtitles => 'Tải kèm phụ đề tiếng Việt có sẵn';

  @override
  String get dlAfter => 'Sau khi tải xong';

  @override
  String get dlAfterNew => 'Tạo dự án mới (9:16)';

  @override
  String get dlAfterThis => 'Thêm vào dự án đang mở';

  @override
  String get dlAfterTalkshow => 'Tự dựng talkshow';

  @override
  String get dlAfterThumbnail => 'Làm thumbnail';

  @override
  String get dlAfterSave => 'Chỉ lưu';

  @override
  String get dlRights =>
      'Tôi xác nhận video này thuộc kênh của creator mà team đang edit hoặc team có quyền sử dụng. Autocut là công cụ nội bộ, không dùng để tải video của người khác.';

  @override
  String dlMarkTeam(String name) {
    return 'Đánh dấu $name là kênh của team (lần sau không hỏi lại)';
  }

  @override
  String get dlTeamChannel => 'Kênh của team';

  @override
  String dlFolderFree(String folder, String size) {
    return '$folder · còn trống $size';
  }

  @override
  String dlLowSpace(String need, String free) {
    return 'Ổ đĩa có thể không đủ chỗ: cần khoảng $need, còn $free.';
  }

  @override
  String dlStart(int n) {
    return 'Tải $n video';
  }

  @override
  String get dlUse => 'Dùng tệp đã có';

  @override
  String get dlAgain => 'Tải lại';

  @override
  String dlExists(String q, String date) {
    return 'Đã tải ở $q ngày $date, tệp vẫn còn.';
  }

  @override
  String get dlPending => 'Video này đang nằm trong danh sách tải.';

  @override
  String get dlQueued => 'Đang chờ';

  @override
  String get dlPaused => 'Tạm dừng';

  @override
  String dlMerging(int n) {
    return 'Đang ghép hình và tiếng… $n%';
  }

  @override
  String get dlStarting => 'Đang bắt đầu…';

  @override
  String dlOf(String a, String b) {
    return '$a/$b';
  }

  @override
  String dlSpeed(String size) {
    return '$size/s';
  }

  @override
  String dlLeft(String time) {
    return 'còn $time';
  }

  @override
  String dlLeftSeconds(int n) {
    return '$n giây';
  }

  @override
  String dlLeftMinutes(int n) {
    return '$n phút';
  }

  @override
  String dlLeftHours(int h, int m) {
    return '$h giờ $m phút';
  }

  @override
  String get dlWaitNetwork => 'Chờ mạng. Có mạng lại app tự tải tiếp.';

  @override
  String dlRetrySoon(int n, int all) {
    return 'Mất kết nối, đang thử lại (lần $n/$all)…';
  }

  @override
  String get dlWaitUpdate => 'Tạm dừng — chờ cập nhật app';

  @override
  String get dlPause => 'Tạm dừng';

  @override
  String get dlResume => 'Tiếp tục';

  @override
  String get dlFirst => 'Tải trước';

  @override
  String dlCancelTitle(String name) {
    return 'Huỷ tải “$name”?';
  }

  @override
  String get dlCancelBody => 'Phần đã tải sẽ bị xoá.';

  @override
  String get dlCancelYes => 'Huỷ tải';

  @override
  String get dlHide => 'Bỏ khỏi danh sách';

  @override
  String get dlOpenFolder => 'Mở thư mục';

  @override
  String get dlMore => 'Thao tác khác';

  @override
  String get dlDone => 'Xong';

  @override
  String get dlDoneAdded => 'Đã thêm vào dự án';

  @override
  String get dlDoneTalkshow => 'Đã có trong Tự dựng talkshow';

  @override
  String get dlNoSubtitles => 'Không lấy được phụ đề';

  @override
  String get dlActNew => 'Tạo dự án';

  @override
  String get dlActThis => 'Thêm vào dự án';

  @override
  String get dlNotOpen =>
      'Dự án đó chưa mở. Mở dự án rồi bấm lại, hoặc tạo dự án mới.';

  @override
  String get dlGone => 'Tệp không còn ở chỗ cũ.';

  @override
  String get dlHistory => 'Lịch sử tải';

  @override
  String get dlHistoryEmpty => 'Chưa tải video nào.';

  @override
  String dlHistoryAt(String at) {
    return 'Tải lúc $at';
  }

  @override
  String get dlTraceTeam => 'kênh của team';

  @override
  String dlTraceUser(String at) {
    return 'đã xác nhận quyền lúc $at';
  }

  @override
  String dlTraceLive(String date) {
    return 'live ngày $date';
  }

  @override
  String dlTracePublished(String date) {
    return 'ngày đăng $date';
  }

  @override
  String get dlDeleteFile => 'Xoá tệp…';

  @override
  String dlDeleteTitle(String name) {
    return 'Xoá tệp “$name”?';
  }

  @override
  String get dlDeleteBody =>
      'Tệp bị xoá hẳn khỏi máy. Dự án đang dùng tệp này sẽ báo thiếu media.';

  @override
  String get dlDeleteYes => 'Xoá tệp';

  @override
  String get dlDeleteFailed => 'Không xoá được tệp. Có thể tệp đang được dùng.';

  @override
  String get dlCopyLink => 'Sao chép link';

  @override
  String get dlSettings => 'Cài đặt tải';

  @override
  String get dlSetQuality => 'Chất lượng mặc định';

  @override
  String dlSetUpTo(int h) {
    return 'Cao nhất ≤ ${h}p';
  }

  @override
  String get dlSetAtOnce => 'Số video tải cùng lúc';

  @override
  String get dlSetFolder => 'Thư mục tải';

  @override
  String get dlSetChange => 'Đổi…';

  @override
  String get dlSetNames => 'Đặt tên tệp';

  @override
  String get dlSetByDate => 'Theo ngày live';

  @override
  String get dlSetByTitle => 'Theo tiêu đề';

  @override
  String get dlSetTeam => 'Kênh của team';

  @override
  String get dlSetTeamEmpty => 'Chưa đánh dấu kênh nào.';

  @override
  String dlSetTool(String v) {
    return 'Trình tải: yt-dlp $v';
  }

  @override
  String get dlErrNetwork => 'Không có mạng.';

  @override
  String get dlErrPrivate =>
      'Video này ở chế độ riêng tư. Autocut chỉ tải được video công khai.';

  @override
  String get dlErrMembers =>
      'Video này chỉ dành cho hội viên của kênh. Autocut chỉ tải được video công khai.';

  @override
  String get dlErrAge =>
      'Video này giới hạn độ tuổi, cần đăng nhập mới xem được. Autocut chỉ tải được video công khai.';

  @override
  String get dlErrLogin =>
      'Video không công khai hoặc cần đăng nhập. Autocut chỉ tải được video công khai.';

  @override
  String get dlErrUnavailable => 'Video không tồn tại hoặc đã bị xoá.';

  @override
  String get dlErrRegion => 'Video bị giới hạn khu vực.';

  @override
  String get dlErrLive =>
      'Livestream đang phát hoặc YouTube chưa xử lý xong bản ghi — chưa hỗ trợ, hãy đợi khi kết thúc.';

  @override
  String get dlErrUpcoming => 'Video chưa phát. Hãy thử lại sau khi phát xong.';

  @override
  String get dlErrBlocked =>
      'YouTube đang tạm chặn máy này vì có quá nhiều yêu cầu. Hãy thử lại sau ít phút.';

  @override
  String get dlErrFormat => 'Video này không có bản hình H.264 mà app mở được.';

  @override
  String get dlErrAudio => 'Tệp tải về không có âm thanh hoặc thiếu âm thanh.';

  @override
  String get dlErrShort => 'Tệp tải về ngắn hơn video gốc.';

  @override
  String get dlErrDisk => 'Hết chỗ trống trên ổ đĩa. Dọn bớt rồi bấm Tiếp tục.';

  @override
  String get dlErrFolder => 'Không ghi được vào thư mục tải.';

  @override
  String get dlErrOutdated =>
      'Trình tải video cần được cập nhật — vui lòng cập nhật app / liên hệ người phụ trách';

  @override
  String get dlErrSource =>
      'Không đọc được video này, dù các video khác vẫn tải được. Thử lại sau, hoặc tải bằng cách khác rồi nhập tệp vào app.';

  @override
  String get dlErrMerge => 'Không ghép được hình và tiếng.';

  @override
  String get dlErrInvalid => 'Link không hợp lệ hoặc không phải video YouTube.';

  @override
  String get dlErrPlaylist =>
      'Chưa hỗ trợ danh sách phát hoặc cả kênh. Hãy dán link từng video.';

  @override
  String get dlOutdatedHint =>
      'Trong lúc chờ, tải video bằng cách khác rồi nhập tệp vào app.';

  @override
  String get dlCopyReport => 'Sao chép thông tin lỗi';

  @override
  String get dlCopied => 'Đã sao chép';

  @override
  String dlBarActive(int n) {
    return 'Đang tải $n video';
  }

  @override
  String dlBarActivePct(int n, int pct) {
    return 'Đang tải $n video · $pct%';
  }

  @override
  String get dlBarShow => 'Xem';

  @override
  String get mgenOpen => 'Tạo nhạc từ mô tả';

  @override
  String get mgenFilter => 'Tự tạo';

  @override
  String get mgenTitle => 'Tạo nhạc nền';

  @override
  String get mgenDescribe => 'Mô tả nhạc bạn muốn';

  @override
  String get mgenHint => 'Ví dụ: vui tươi, có guitar, đi biển mùa hè';

  @override
  String get mgenMood => 'Kiểu nhạc vlog';

  @override
  String get mgenTravel => 'Du lịch, vui tươi';

  @override
  String get mgenChill => 'Lo-fi thư giãn';

  @override
  String get mgenFood => 'Ăn uống, dí dỏm';

  @override
  String get mgenCinematic => 'Điện ảnh, cảm xúc';

  @override
  String get mgenReview => 'Review, funky';

  @override
  String get mgenCalm => 'Nhẹ nhàng, gia đình';

  @override
  String get mgenLength => 'Độ dài';

  @override
  String get mgenLocal =>
      'Nhạc không lời, tạo ngay trên máy này, mô tả không gửi đi đâu. Máy sẽ chạy nặng trong lúc tạo.';

  @override
  String get mgenMake => 'Tạo nhạc';

  @override
  String get mgenMakeAnother => 'Tạo bài khác';

  @override
  String get mgenStop => 'Dừng';

  @override
  String get mgenBackground => 'Chạy nền';

  @override
  String get mgenMade => 'Vừa tạo (đã lưu trong Nhạc của tôi)';

  @override
  String get mgenCompose => 'Đang soạn nhạc';

  @override
  String get mgenSound => 'Đang tạo âm thanh';

  @override
  String get mgenFinish => 'Đang hoàn thiện';

  @override
  String get mgenLeftSeconds => 'còn dưới 1 phút';

  @override
  String get mgenBlockMissing =>
      'Máy này chưa có bộ tạo nhạc nên chưa dùng được.';

  @override
  String get mgenBlockMemory =>
      'Máy này không đủ bộ nhớ để tạo nhạc (cần RAM từ 8 GB).';

  @override
  String get mgenErrorMemory =>
      'Không đủ bộ nhớ trống. Đóng bớt ứng dụng khác rồi thử lại.';

  @override
  String get mgenErrorDisk => 'Không ghi được file, có thể ổ đĩa đã đầy.';

  @override
  String get mgenErrorFailed =>
      'Tạo nhạc không thành công. Thử lại, hoặc chọn độ dài ngắn hơn.';

  @override
  String mgenSeconds(int n) {
    return '$n giây';
  }

  @override
  String mgenMinutes(int n) {
    return '$n phút';
  }

  @override
  String mgenLeftMinutes(int n) {
    return 'còn khoảng $n phút';
  }

  @override
  String mgenEstimate(int n) {
    return 'Máy này cần khoảng $n phút cho độ dài đã chọn.';
  }

  @override
  String get mgenAbout =>
      'Độ dài chỉ gần đúng: bộ tạo nhạc trên máy này tự quyết bài dài bao nhiêu.';

  @override
  String get mgenSlow =>
      'Lần đầu chưa ước tính được. Mỗi phút nhạc cần khoảng 3 phút nếu dùng được card đồ hoạ, 10 phút nếu không; cứ để chạy nền và làm việc khác.';

  @override
  String get musicImportShort => 'Nhập';

  @override
  String get musicExtractShort => 'Trích';
}
