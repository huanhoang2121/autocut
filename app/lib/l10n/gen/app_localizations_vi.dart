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
}
