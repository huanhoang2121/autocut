import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In vi, this message translates to:
  /// **'Autocut'**
  String get appTitle;

  /// No description provided for @navProjects.
  ///
  /// In vi, this message translates to:
  /// **'Dự án'**
  String get navProjects;

  /// No description provided for @navDownloads.
  ///
  /// In vi, this message translates to:
  /// **'Tải về'**
  String get navDownloads;

  /// No description provided for @navMyMusic.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc của tôi'**
  String get navMyMusic;

  /// No description provided for @navBannedWords.
  ///
  /// In vi, this message translates to:
  /// **'Từ cấm & dữ liệu học'**
  String get navBannedWords;

  /// No description provided for @navTalkshowAuto.
  ///
  /// In vi, this message translates to:
  /// **'Tự dựng talkshow'**
  String get navTalkshowAuto;

  /// No description provided for @navSettings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get navSettings;

  /// No description provided for @internalBuild.
  ///
  /// In vi, this message translates to:
  /// **'Bản nội bộ {version}'**
  String internalBuild(String version);

  /// No description provided for @searchProjects.
  ///
  /// In vi, this message translates to:
  /// **'Tìm dự án (không dấu được)'**
  String get searchProjects;

  /// No description provided for @importPackage.
  ///
  /// In vi, this message translates to:
  /// **'Nhập gói…'**
  String get importPackage;

  /// No description provided for @newProject.
  ///
  /// In vi, this message translates to:
  /// **'Dự án mới'**
  String get newProject;

  /// No description provided for @creatorLabel.
  ///
  /// In vi, this message translates to:
  /// **'Creator'**
  String get creatorLabel;

  /// No description provided for @creatorNone.
  ///
  /// In vi, this message translates to:
  /// **'Không gắn'**
  String get creatorNone;

  /// No description provided for @importFromLink.
  ///
  /// In vi, this message translates to:
  /// **'Nhập từ link'**
  String get importFromLink;

  /// No description provided for @importFromLinkHint.
  ///
  /// In vi, this message translates to:
  /// **'tối đa 20 link, mỗi dòng một link'**
  String get importFromLinkHint;

  /// No description provided for @pasteLinkHint.
  ///
  /// In vi, this message translates to:
  /// **'Dán link video YouTube của kênh team…'**
  String get pasteLinkHint;

  /// No description provided for @linkRightsNotice.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ video thuộc kênh creator team đang edit hoặc team có quyền dùng.'**
  String get linkRightsNotice;

  /// No description provided for @analyze.
  ///
  /// In vi, this message translates to:
  /// **'Phân tích'**
  String get analyze;

  /// No description provided for @dropFilesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kéo tệp vào đây'**
  String get dropFilesTitle;

  /// No description provided for @dropFilesDescription.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án 9:16 và nhập luôn'**
  String get dropFilesDescription;

  /// No description provided for @chooseFiles.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tệp…'**
  String get chooseFiles;

  /// No description provided for @recent.
  ///
  /// In vi, this message translates to:
  /// **'Gần đây'**
  String get recent;

  /// No description provided for @projectCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} dự án'**
  String projectCount(int count);

  /// No description provided for @noProjectsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có dự án nào'**
  String get noProjectsTitle;

  /// No description provided for @noProjectsDescription.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một tỉ lệ ở trên để tạo dự án đầu tiên.'**
  String get noProjectsDescription;

  /// No description provided for @downloadsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tải về'**
  String get downloadsTitle;

  /// No description provided for @noDownloads.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mục tải nào'**
  String get noDownloads;

  /// No description provided for @themeDark.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get themeLight;

  /// No description provided for @toggleTheme.
  ///
  /// In vi, this message translates to:
  /// **'Đổi theme sáng/tối'**
  String get toggleTheme;

  /// No description provided for @backToProjects.
  ///
  /// In vi, this message translates to:
  /// **'Dự án'**
  String get backToProjects;

  /// No description provided for @savedJustNow.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu · vừa xong'**
  String get savedJustNow;

  /// No description provided for @undo.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get undo;

  /// No description provided for @redo.
  ///
  /// In vi, this message translates to:
  /// **'Làm lại'**
  String get redo;

  /// No description provided for @export.
  ///
  /// In vi, this message translates to:
  /// **'Xuất'**
  String get export;

  /// No description provided for @railMedia.
  ///
  /// In vi, this message translates to:
  /// **'Media'**
  String get railMedia;

  /// No description provided for @railMusic.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc'**
  String get railMusic;

  /// No description provided for @railText.
  ///
  /// In vi, this message translates to:
  /// **'Chữ'**
  String get railText;

  /// No description provided for @railSubtitles.
  ///
  /// In vi, this message translates to:
  /// **'Phụ đề'**
  String get railSubtitles;

  /// No description provided for @railRegions.
  ///
  /// In vi, this message translates to:
  /// **'Vùng'**
  String get railRegions;

  /// No description provided for @railBannedWords.
  ///
  /// In vi, this message translates to:
  /// **'Từ cấm'**
  String get railBannedWords;

  /// No description provided for @mediaPanelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Media'**
  String get mediaPanelTitle;

  /// No description provided for @importMedia.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tệp'**
  String get importMedia;

  /// No description provided for @mediaPanelEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có media. Nhập tệp hoặc kéo thả vào đây.'**
  String get mediaPanelEmpty;

  /// No description provided for @previewLabel.
  ///
  /// In vi, this message translates to:
  /// **'Preview'**
  String get previewLabel;

  /// No description provided for @inspectorEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chọn clip hoặc vùng để xem thuộc tính'**
  String get inspectorEmpty;

  /// No description provided for @play.
  ///
  /// In vi, this message translates to:
  /// **'Phát'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get pause;

  /// No description provided for @toStart.
  ///
  /// In vi, this message translates to:
  /// **'Về đầu'**
  String get toStart;

  /// No description provided for @toEnd.
  ///
  /// In vi, this message translates to:
  /// **'Tới cuối'**
  String get toEnd;

  /// No description provided for @prevFrame.
  ///
  /// In vi, this message translates to:
  /// **'Lùi 1 khung'**
  String get prevFrame;

  /// No description provided for @nextFrame.
  ///
  /// In vi, this message translates to:
  /// **'Tiến 1 khung'**
  String get nextFrame;

  /// No description provided for @toolSelect.
  ///
  /// In vi, this message translates to:
  /// **'Chọn'**
  String get toolSelect;

  /// No description provided for @toolMuteWord.
  ///
  /// In vi, this message translates to:
  /// **'Tắt tiếng từ'**
  String get toolMuteWord;

  /// No description provided for @toolMusicRegion.
  ///
  /// In vi, this message translates to:
  /// **'Vùng nhạc'**
  String get toolMusicRegion;

  /// No description provided for @actionSplit.
  ///
  /// In vi, this message translates to:
  /// **'Cắt'**
  String get actionSplit;

  /// No description provided for @actionDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get actionDelete;

  /// No description provided for @actionDuplicate.
  ///
  /// In vi, this message translates to:
  /// **'Nhân bản'**
  String get actionDuplicate;

  /// No description provided for @snap.
  ///
  /// In vi, this message translates to:
  /// **'Snap'**
  String get snap;

  /// No description provided for @zoomIn.
  ///
  /// In vi, this message translates to:
  /// **'Phóng to'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In vi, this message translates to:
  /// **'Thu nhỏ'**
  String get zoomOut;

  /// No description provided for @trackMain.
  ///
  /// In vi, this message translates to:
  /// **'Chính'**
  String get trackMain;

  /// No description provided for @trackAudio.
  ///
  /// In vi, this message translates to:
  /// **'Âm 1'**
  String get trackAudio;

  /// No description provided for @trackText.
  ///
  /// In vi, this message translates to:
  /// **'Chữ 1'**
  String get trackText;

  /// No description provided for @trackSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Phụ đề'**
  String get trackSubtitle;

  /// No description provided for @trackOverlay.
  ///
  /// In vi, this message translates to:
  /// **'Lớp 1'**
  String get trackOverlay;

  /// No description provided for @timelineEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Timeline — kéo media vào đây (FE-6)'**
  String get timelineEmpty;

  /// No description provided for @overviewBar.
  ///
  /// In vi, this message translates to:
  /// **'Thanh tổng quan'**
  String get overviewBar;

  /// No description provided for @exportTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xuất video'**
  String get exportTitle;

  /// No description provided for @exportFileName.
  ///
  /// In vi, this message translates to:
  /// **'Tên tệp'**
  String get exportFileName;

  /// No description provided for @exportFolder.
  ///
  /// In vi, this message translates to:
  /// **'Thư mục'**
  String get exportFolder;

  /// No description provided for @exportResolution.
  ///
  /// In vi, this message translates to:
  /// **'Độ phân giải'**
  String get exportResolution;

  /// No description provided for @exportFps.
  ///
  /// In vi, this message translates to:
  /// **'Khung/giây'**
  String get exportFps;

  /// No description provided for @exportQuality.
  ///
  /// In vi, this message translates to:
  /// **'Chất lượng'**
  String get exportQuality;

  /// No description provided for @qualityLow.
  ///
  /// In vi, this message translates to:
  /// **'Thấp'**
  String get qualityLow;

  /// No description provided for @qualityRecommended.
  ///
  /// In vi, this message translates to:
  /// **'Khuyến nghị'**
  String get qualityRecommended;

  /// No description provided for @qualityHigh.
  ///
  /// In vi, this message translates to:
  /// **'Cao'**
  String get qualityHigh;

  /// No description provided for @exportEncoder.
  ///
  /// In vi, this message translates to:
  /// **'Bộ mã hoá'**
  String get exportEncoder;

  /// No description provided for @encoderFast.
  ///
  /// In vi, this message translates to:
  /// **'Nhanh (phần cứng)'**
  String get encoderFast;

  /// No description provided for @encoderFastDescription.
  ///
  /// In vi, this message translates to:
  /// **'Mặc định. Dùng bộ mã hoá của máy, xuất nhanh nhất.'**
  String get encoderFastDescription;

  /// No description provided for @encoderQuality.
  ///
  /// In vi, this message translates to:
  /// **'Chất lượng cao (chậm hơn)'**
  String get encoderQuality;

  /// No description provided for @encoderQualityDescription.
  ///
  /// In vi, this message translates to:
  /// **'Giữ chi tiết tốt hơn ở cùng dung lượng. Xuất lâu hơn.'**
  String get encoderQualityDescription;

  /// No description provided for @preflightTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra trước khi xuất'**
  String get preflightTitle;

  /// No description provided for @preflightPlaceholder.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách kiểm tra sẽ có ở FE-9.'**
  String get preflightPlaceholder;

  /// No description provided for @cancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ'**
  String get cancel;

  /// No description provided for @engineLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang khởi động engine…'**
  String get engineLoading;

  /// No description provided for @engineError.
  ///
  /// In vi, this message translates to:
  /// **'Không khởi động được engine: {message}'**
  String engineError(String message);

  /// No description provided for @engineFakeBadge.
  ///
  /// In vi, this message translates to:
  /// **'Engine giả'**
  String get engineFakeBadge;

  /// No description provided for @trackAudioN.
  ///
  /// In vi, this message translates to:
  /// **'Âm {n}'**
  String trackAudioN(int n);

  /// No description provided for @trackOverlayN.
  ///
  /// In vi, this message translates to:
  /// **'Lớp {n}'**
  String trackOverlayN(int n);

  /// No description provided for @trackTextN.
  ///
  /// In vi, this message translates to:
  /// **'Chữ {n}'**
  String trackTextN(int n);

  /// No description provided for @muteTrack.
  ///
  /// In vi, this message translates to:
  /// **'Tắt tiếng track'**
  String get muteTrack;

  /// No description provided for @selectedCount.
  ///
  /// In vi, this message translates to:
  /// **'Đã chọn {n}'**
  String selectedCount(int n);

  /// No description provided for @zoomFit.
  ///
  /// In vi, this message translates to:
  /// **'Vừa khung'**
  String get zoomFit;

  /// No description provided for @defaultProjectName.
  ///
  /// In vi, this message translates to:
  /// **'Dự án {date}'**
  String defaultProjectName(String date);

  /// No description provided for @duplicateName.
  ///
  /// In vi, this message translates to:
  /// **'{name} (bản sao)'**
  String duplicateName(String name);

  /// No description provided for @menuOpen.
  ///
  /// In vi, this message translates to:
  /// **'Mở'**
  String get menuOpen;

  /// No description provided for @menuRename.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên'**
  String get menuRename;

  /// No description provided for @menuDuplicate.
  ///
  /// In vi, this message translates to:
  /// **'Nhân bản'**
  String get menuDuplicate;

  /// No description provided for @menuDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá…'**
  String get menuDelete;

  /// No description provided for @projectMenu.
  ///
  /// In vi, this message translates to:
  /// **'Tuỳ chọn dự án'**
  String get projectMenu;

  /// No description provided for @renameTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên dự án'**
  String get renameTitle;

  /// No description provided for @nameEmptyError.
  ///
  /// In vi, this message translates to:
  /// **'Tên dự án không được để trống'**
  String get nameEmptyError;

  /// No description provided for @save.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get save;

  /// No description provided for @deleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá dự án?'**
  String get deleteTitle;

  /// No description provided for @deleteMessage.
  ///
  /// In vi, this message translates to:
  /// **'Xoá \"{name}\"? Tệp media gốc trên máy không bị xoá.'**
  String deleteMessage(String name);

  /// No description provided for @delete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get delete;

  /// No description provided for @timeJustNow.
  ///
  /// In vi, this message translates to:
  /// **'vừa xong'**
  String get timeJustNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In vi, this message translates to:
  /// **'{n} phút trước'**
  String timeMinutesAgo(int n);

  /// No description provided for @timeHoursAgo.
  ///
  /// In vi, this message translates to:
  /// **'{n} giờ trước'**
  String timeHoursAgo(int n);

  /// No description provided for @timeYesterday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua {time}'**
  String timeYesterday(String time);

  /// No description provided for @projectNeedsUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Cần cập nhật app'**
  String get projectNeedsUpdate;

  /// No description provided for @projectUnreadable.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được dự án'**
  String get projectUnreadable;

  /// No description provided for @sampleClips.
  ///
  /// In vi, this message translates to:
  /// **'Thêm 10 clip mẫu'**
  String get sampleClips;

  /// No description provided for @sampleClipsPerf.
  ///
  /// In vi, this message translates to:
  /// **'Thêm 200 clip mẫu'**
  String get sampleClipsPerf;

  /// No description provided for @sampleHint.
  ///
  /// In vi, this message translates to:
  /// **'Engine giả: dùng clip mẫu để thử timeline nhanh.'**
  String get sampleHint;

  /// No description provided for @projectOpenError.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được dự án: {message}'**
  String projectOpenError(String message);

  /// No description provided for @actionFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không thực hiện được thao tác ({code})'**
  String actionFailed(String code);

  /// No description provided for @projectsLoadError.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được danh sách dự án: {message}'**
  String projectsLoadError(String message);

  /// No description provided for @mediaSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm trong media (không dấu cũng được)'**
  String get mediaSearchHint;

  /// No description provided for @mediaInUse.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng'**
  String get mediaInUse;

  /// No description provided for @mediaKindVideo.
  ///
  /// In vi, this message translates to:
  /// **'Video'**
  String get mediaKindVideo;

  /// No description provided for @mediaKindImage.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh'**
  String get mediaKindImage;

  /// No description provided for @mediaKindAudio.
  ///
  /// In vi, this message translates to:
  /// **'Âm thanh'**
  String get mediaKindAudio;

  /// No description provided for @mediaOffline.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu tệp'**
  String get mediaOffline;

  /// No description provided for @mediaAddToTimeline.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào timeline'**
  String get mediaAddToTimeline;

  /// No description provided for @mediaNoMatch.
  ///
  /// In vi, this message translates to:
  /// **'Không có media khớp'**
  String get mediaNoMatch;

  /// No description provided for @importing.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhập {done}/{total}'**
  String importing(int done, int total);

  /// No description provided for @importResultAdded.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập {n} tệp'**
  String importResultAdded(int n);

  /// No description provided for @importResultReusedOne.
  ///
  /// In vi, this message translates to:
  /// **'Media đã có trong dự án: {name}'**
  String importResultReusedOne(String name);

  /// No description provided for @importResultReused.
  ///
  /// In vi, this message translates to:
  /// **'{n} media đã có trong dự án'**
  String importResultReused(int n);

  /// No description provided for @importResultFailed.
  ///
  /// In vi, this message translates to:
  /// **'{n} tệp không nhập được'**
  String importResultFailed(int n);

  /// No description provided for @importOverLimit.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ import được 200 file một lần — đã bỏ qua {n} file'**
  String importOverLimit(int n);

  /// No description provided for @importCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ nhập — giữ {n} tệp đã xong'**
  String importCancelled(int n);

  /// No description provided for @importErrUnsupported.
  ///
  /// In vi, this message translates to:
  /// **'Định dạng không hỗ trợ'**
  String get importErrUnsupported;

  /// No description provided for @importErrCorrupt.
  ///
  /// In vi, this message translates to:
  /// **'Tệp hỏng'**
  String get importErrCorrupt;

  /// No description provided for @importErrDrm.
  ///
  /// In vi, this message translates to:
  /// **'Tệp được bảo vệ'**
  String get importErrDrm;

  /// No description provided for @importErrNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy tệp'**
  String get importErrNotFound;

  /// No description provided for @importErrRead.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được tệp'**
  String get importErrRead;

  /// No description provided for @importFailuresHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get importFailuresHide;

  /// No description provided for @importSourceLibrary.
  ///
  /// In vi, this message translates to:
  /// **'Thư viện ảnh'**
  String get importSourceLibrary;

  /// No description provided for @importSourceFiles.
  ///
  /// In vi, this message translates to:
  /// **'Tệp'**
  String get importSourceFiles;

  /// No description provided for @permissionPhotosTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cần quyền truy cập ảnh'**
  String get permissionPhotosTitle;

  /// No description provided for @permissionPhotosBody.
  ///
  /// In vi, this message translates to:
  /// **'Autocut cần quyền đọc thư viện ảnh để nhập video. Mở Cài đặt › Autocut › Ảnh và chọn \"Tất cả ảnh\" hoặc \"Ảnh được chọn\" (chỉ những ảnh được chọn mới hiện).'**
  String get permissionPhotosBody;

  /// No description provided for @gotIt.
  ///
  /// In vi, this message translates to:
  /// **'Đã hiểu'**
  String get gotIt;

  /// No description provided for @emptyEditorDrop.
  ///
  /// In vi, this message translates to:
  /// **'Kéo tệp vào đây để bắt đầu'**
  String get emptyEditorDrop;

  /// No description provided for @emptyEditorFormats.
  ///
  /// In vi, this message translates to:
  /// **'Video MP4/MOV/MKV/FLV · ảnh · âm thanh, tối đa 200 tệp'**
  String get emptyEditorFormats;

  /// No description provided for @dropToImport.
  ///
  /// In vi, this message translates to:
  /// **'Thả để nhập vào kho media'**
  String get dropToImport;

  /// No description provided for @dropToTimeline.
  ///
  /// In vi, this message translates to:
  /// **'Thả để thêm vào timeline tại playhead'**
  String get dropToTimeline;

  /// No description provided for @clipKindVideo.
  ///
  /// In vi, this message translates to:
  /// **'Clip video'**
  String get clipKindVideo;

  /// No description provided for @clipKindImage.
  ///
  /// In vi, this message translates to:
  /// **'Clip ảnh'**
  String get clipKindImage;

  /// No description provided for @clipKindAudio.
  ///
  /// In vi, this message translates to:
  /// **'Clip âm thanh'**
  String get clipKindAudio;

  /// No description provided for @trackMainLong.
  ///
  /// In vi, this message translates to:
  /// **'Track chính'**
  String get trackMainLong;

  /// No description provided for @inspectorDuration.
  ///
  /// In vi, this message translates to:
  /// **'dài {duration}'**
  String inspectorDuration(String duration);

  /// No description provided for @inspectorSource.
  ///
  /// In vi, this message translates to:
  /// **'nguồn {size}'**
  String inspectorSource(String size);

  /// No description provided for @tabPicture.
  ///
  /// In vi, this message translates to:
  /// **'Hình'**
  String get tabPicture;

  /// No description provided for @tabAudio.
  ///
  /// In vi, this message translates to:
  /// **'Âm thanh'**
  String get tabAudio;

  /// No description provided for @frameLabel.
  ///
  /// In vi, this message translates to:
  /// **'Khung'**
  String get frameLabel;

  /// No description provided for @fitContain.
  ///
  /// In vi, this message translates to:
  /// **'Vừa khung'**
  String get fitContain;

  /// No description provided for @fitFill.
  ///
  /// In vi, this message translates to:
  /// **'Lấp đầy'**
  String get fitFill;

  /// No description provided for @positionLabel.
  ///
  /// In vi, this message translates to:
  /// **'Vị trí'**
  String get positionLabel;

  /// No description provided for @scaleLabel.
  ///
  /// In vi, this message translates to:
  /// **'Phóng'**
  String get scaleLabel;

  /// No description provided for @rotationLabel.
  ///
  /// In vi, this message translates to:
  /// **'Xoay'**
  String get rotationLabel;

  /// No description provided for @rotate90.
  ///
  /// In vi, this message translates to:
  /// **'90°'**
  String get rotate90;

  /// No description provided for @flipLabel.
  ///
  /// In vi, this message translates to:
  /// **'Lật'**
  String get flipLabel;

  /// No description provided for @flipHorizontal.
  ///
  /// In vi, this message translates to:
  /// **'Ngang'**
  String get flipHorizontal;

  /// No description provided for @flipVertical.
  ///
  /// In vi, this message translates to:
  /// **'Dọc'**
  String get flipVertical;

  /// No description provided for @cropLabel.
  ///
  /// In vi, this message translates to:
  /// **'Crop'**
  String get cropLabel;

  /// No description provided for @cropNone.
  ///
  /// In vi, this message translates to:
  /// **'Chưa crop'**
  String get cropNone;

  /// No description provided for @cropOpen.
  ///
  /// In vi, this message translates to:
  /// **'Crop…'**
  String get cropOpen;

  /// No description provided for @opacityLabel.
  ///
  /// In vi, this message translates to:
  /// **'Độ đục'**
  String get opacityLabel;

  /// No description provided for @resetTransform.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại'**
  String get resetTransform;

  /// No description provided for @applyToMainTrack.
  ///
  /// In vi, this message translates to:
  /// **'Áp cho mọi clip track chính'**
  String get applyToMainTrack;

  /// No description provided for @appliedToClips.
  ///
  /// In vi, this message translates to:
  /// **'Đã áp cho {n} clip'**
  String appliedToClips(int n);

  /// No description provided for @undoAction.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get undoAction;

  /// No description provided for @volumeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Âm lượng'**
  String get volumeLabel;

  /// No description provided for @volumeHint.
  ///
  /// In vi, this message translates to:
  /// **'0–400% · 400% ≈ +12 dB'**
  String get volumeHint;

  /// No description provided for @volumeReset.
  ///
  /// In vi, this message translates to:
  /// **'Về 100%'**
  String get volumeReset;

  /// No description provided for @muteLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tắt tiếng'**
  String get muteLabel;

  /// No description provided for @muteKeeps.
  ///
  /// In vi, this message translates to:
  /// **'Bật lại vẫn giữ {percent}%'**
  String muteKeeps(int percent);

  /// No description provided for @muteMixed.
  ///
  /// In vi, this message translates to:
  /// **'{n}/{total} đang tắt'**
  String muteMixed(int n, int total);

  /// No description provided for @detachAudio.
  ///
  /// In vi, this message translates to:
  /// **'Tách âm thanh ra track riêng'**
  String get detachAudio;

  /// No description provided for @detachAudioHint.
  ///
  /// In vi, this message translates to:
  /// **'Tạo clip âm cùng vị trí, tốc độ, âm lượng; clip video thành im lặng.'**
  String get detachAudioHint;

  /// No description provided for @detachNoAudio.
  ///
  /// In vi, this message translates to:
  /// **'Clip không có âm thanh'**
  String get detachNoAudio;

  /// No description provided for @detachAlready.
  ///
  /// In vi, this message translates to:
  /// **'Đây là âm đã tách'**
  String get detachAlready;

  /// No description provided for @valuesDiffer.
  ///
  /// In vi, this message translates to:
  /// **'Giá trị khác nhau'**
  String get valuesDiffer;

  /// No description provided for @multiPictureHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn 1 clip để chỉnh hình'**
  String get multiPictureHint;

  /// No description provided for @chipMuted.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt tiếng'**
  String get chipMuted;

  /// No description provided for @outsideFrame.
  ///
  /// In vi, this message translates to:
  /// **'Ngoài khung'**
  String get outsideFrame;

  /// No description provided for @previewHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo để di chuyển · kéo góc để phóng · Alt tạm tắt hút'**
  String get previewHint;

  /// No description provided for @previewHintTouch.
  ///
  /// In vi, this message translates to:
  /// **'Kéo 1 ngón: di chuyển · chụm: phóng · xoay 2 ngón: xoay'**
  String get previewHintTouch;

  /// No description provided for @snapCenterH.
  ///
  /// In vi, this message translates to:
  /// **'Căn giữa ngang'**
  String get snapCenterH;

  /// No description provided for @snapCenterV.
  ///
  /// In vi, this message translates to:
  /// **'Căn giữa dọc'**
  String get snapCenterV;

  /// No description provided for @snapEdgeLeft.
  ///
  /// In vi, this message translates to:
  /// **'Mép trái'**
  String get snapEdgeLeft;

  /// No description provided for @snapEdgeRight.
  ///
  /// In vi, this message translates to:
  /// **'Mép phải'**
  String get snapEdgeRight;

  /// No description provided for @snapEdgeTop.
  ///
  /// In vi, this message translates to:
  /// **'Mép trên'**
  String get snapEdgeTop;

  /// No description provided for @snapEdgeBottom.
  ///
  /// In vi, this message translates to:
  /// **'Mép dưới'**
  String get snapEdgeBottom;

  /// No description provided for @cropFree.
  ///
  /// In vi, this message translates to:
  /// **'Tự do'**
  String get cropFree;

  /// No description provided for @cropOriginal.
  ///
  /// In vi, this message translates to:
  /// **'Gốc'**
  String get cropOriginal;

  /// No description provided for @cropKeep.
  ///
  /// In vi, this message translates to:
  /// **'Vùng giữ {w} × {h} px · nguồn {sw} × {sh}'**
  String cropKeep(int w, int h, int sw, int sh);

  /// No description provided for @cropReset.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại crop'**
  String get cropReset;

  /// No description provided for @cropDone.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get cropDone;

  /// No description provided for @menuMute.
  ///
  /// In vi, this message translates to:
  /// **'Tắt tiếng'**
  String get menuMute;

  /// No description provided for @menuUnmute.
  ///
  /// In vi, this message translates to:
  /// **'Bật tiếng'**
  String get menuUnmute;

  /// No description provided for @menuVolume.
  ///
  /// In vi, this message translates to:
  /// **'Âm lượng…'**
  String get menuVolume;

  /// No description provided for @menuPicture.
  ///
  /// In vi, this message translates to:
  /// **'Hình…'**
  String get menuPicture;

  /// No description provided for @toolVolume.
  ///
  /// In vi, this message translates to:
  /// **'Âm lượng'**
  String get toolVolume;

  /// No description provided for @toolDetach.
  ///
  /// In vi, this message translates to:
  /// **'Tách âm'**
  String get toolDetach;

  /// No description provided for @toolPicture.
  ///
  /// In vi, this message translates to:
  /// **'Hình'**
  String get toolPicture;

  /// No description provided for @toolMedia.
  ///
  /// In vi, this message translates to:
  /// **'Media'**
  String get toolMedia;

  /// No description provided for @toolSpeed.
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ'**
  String get toolSpeed;

  /// No description provided for @closeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get closeLabel;

  /// No description provided for @errClipTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn quá ngắn'**
  String get errClipTooShort;

  /// No description provided for @errNoClipAtPlayhead.
  ///
  /// In vi, this message translates to:
  /// **'Không có clip tại playhead'**
  String get errNoClipAtPlayhead;

  /// No description provided for @errNoAudio.
  ///
  /// In vi, this message translates to:
  /// **'Clip không có âm thanh'**
  String get errNoAudio;

  /// No description provided for @errAlreadyDetached.
  ///
  /// In vi, this message translates to:
  /// **'Âm thanh đã được tách'**
  String get errAlreadyDetached;

  /// No description provided for @errCropTooSmall.
  ///
  /// In vi, this message translates to:
  /// **'Vùng crop tối thiểu 5% mỗi chiều'**
  String get errCropTooSmall;

  /// No description provided for @errNotImplemented.
  ///
  /// In vi, this message translates to:
  /// **'Engine hiện tại chưa hỗ trợ thao tác này'**
  String get errNotImplemented;

  /// No description provided for @errProjectLocked.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang mở ở cửa sổ khác'**
  String get errProjectLocked;

  /// No description provided for @importErrNotImplemented.
  ///
  /// In vi, this message translates to:
  /// **'Engine chưa đọc được media (bản chưa có FFmpeg)'**
  String get importErrNotImplemented;

  /// No description provided for @exportFolderChange.
  ///
  /// In vi, this message translates to:
  /// **'Đổi…'**
  String get exportFolderChange;

  /// No description provided for @exportFolderPick.
  ///
  /// In vi, this message translates to:
  /// **'Chọn thư mục xuất'**
  String get exportFolderPick;

  /// No description provided for @exportFileInfo.
  ///
  /// In vi, this message translates to:
  /// **'{size} · MP4 H.264 · AAC 48 kHz · ≈ {bytes}'**
  String exportFileInfo(String size, String bytes);

  /// No description provided for @exportEstimating.
  ///
  /// In vi, this message translates to:
  /// **'Đang ước tính dung lượng…'**
  String get exportEstimating;

  /// No description provided for @exportNameTaken.
  ///
  /// In vi, this message translates to:
  /// **'Đã có tệp trùng tên — sẽ lưu thành {name}'**
  String exportNameTaken(String name);

  /// No description provided for @exportNameInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Tên tệp không hợp lệ'**
  String get exportNameInvalid;

  /// No description provided for @encoderHwUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Máy này không có bộ mã hoá phần cứng hỗ trợ cấu hình đã chọn.'**
  String get encoderHwUnavailable;

  /// No description provided for @encoderSwUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Bản dựng này không có bộ mã hoá phần mềm (x264).'**
  String get encoderSwUnavailable;

  /// No description provided for @encoderAutoSelected.
  ///
  /// In vi, this message translates to:
  /// **'Được chọn tự động cho lần xuất này. Cài đặt mặc định không đổi.'**
  String get encoderAutoSelected;

  /// No description provided for @encoderSlowEta.
  ///
  /// In vi, this message translates to:
  /// **'Ước tính khoảng {time} (chế độ chậm)'**
  String encoderSlowEta(String time);

  /// No description provided for @preflightOffline.
  ///
  /// In vi, this message translates to:
  /// **'{n} clip thiếu tệp: {names}'**
  String preflightOffline(String n, String names);

  /// No description provided for @preflightOfflineDetail.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn đó sẽ xuất ra khung đen và im lặng.'**
  String get preflightOfflineDetail;

  /// No description provided for @preflightOfflineAccept.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn xuất'**
  String get preflightOfflineAccept;

  /// No description provided for @preflightOk.
  ///
  /// In vi, this message translates to:
  /// **'Không có gì cần chú ý'**
  String get preflightOk;

  /// No description provided for @preflightLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra…'**
  String get preflightLoading;

  /// No description provided for @exportDiskFree.
  ///
  /// In vi, this message translates to:
  /// **'Ổ {drive} còn {free} · máy không ngủ khi xuất'**
  String exportDiskFree(String drive, String free);

  /// No description provided for @exportDiskLow.
  ///
  /// In vi, this message translates to:
  /// **'Ổ {drive} chỉ còn {free}, cần khoảng {need}'**
  String exportDiskLow(String drive, String free, String need);

  /// No description provided for @exportEmptyTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Thêm clip vào track chính để xuất'**
  String get exportEmptyTooltip;

  /// No description provided for @exportRunningTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đang xuất…'**
  String get exportRunningTitle;

  /// No description provided for @exportEncoding.
  ///
  /// In vi, this message translates to:
  /// **'Đang mã hoá'**
  String get exportEncoding;

  /// No description provided for @exportEncodingSoftware.
  ///
  /// In vi, this message translates to:
  /// **'Đang mã hoá (phần mềm)'**
  String get exportEncodingSoftware;

  /// No description provided for @exportEta.
  ///
  /// In vi, this message translates to:
  /// **'còn ~{time}'**
  String exportEta(String time);

  /// No description provided for @exportLockedNote.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh sửa tạm khoá trong lúc xuất. Máy sẽ không ngủ.'**
  String get exportLockedNote;

  /// No description provided for @exportCancelRun.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ xuất'**
  String get exportCancelRun;

  /// No description provided for @exportCancelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ xuất?'**
  String get exportCancelTitle;

  /// No description provided for @exportCancelBody.
  ///
  /// In vi, this message translates to:
  /// **'Tệp đang xuất dở sẽ bị xoá. Dự án không thay đổi.'**
  String get exportCancelBody;

  /// No description provided for @exportContinue.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục xuất'**
  String get exportContinue;

  /// No description provided for @encoderSoftwareLabel.
  ///
  /// In vi, this message translates to:
  /// **'Phần mềm (Chất lượng cao)'**
  String get encoderSoftwareLabel;

  /// No description provided for @exportFallbackRuntime.
  ///
  /// In vi, this message translates to:
  /// **'Bộ mã hoá phần cứng gặp lỗi ở {pct}% — app đã tự chuyển sang bộ mã hoá phần mềm và xuất lại từ đầu. Chậm hơn, chất lượng không giảm.'**
  String exportFallbackRuntime(String pct);

  /// No description provided for @exportFallbackInit.
  ///
  /// In vi, this message translates to:
  /// **'Bộ mã hoá phần cứng gặp lỗi khi khởi động — app đã tự chuyển sang bộ mã hoá phần mềm. Chậm hơn, chất lượng không giảm.'**
  String get exportFallbackInit;

  /// No description provided for @exportDoneTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã xuất xong'**
  String get exportDoneTitle;

  /// No description provided for @exportDoneInfo.
  ///
  /// In vi, this message translates to:
  /// **'{file} · {size} · mất {time}'**
  String exportDoneInfo(String file, String size, String time);

  /// No description provided for @exportDoneFallback.
  ///
  /// In vi, this message translates to:
  /// **'Lần này đã xuất bằng bộ mã hoá phần mềm vì bộ mã hoá phần cứng gặp lỗi. Nếu lặp lại, chọn sẵn \"Chất lượng cao\".'**
  String get exportDoneFallback;

  /// No description provided for @exportOpenFile.
  ///
  /// In vi, this message translates to:
  /// **'Mở tệp'**
  String get exportOpenFile;

  /// No description provided for @exportOpenFolder.
  ///
  /// In vi, this message translates to:
  /// **'Mở thư mục'**
  String get exportOpenFolder;

  /// No description provided for @exportBackToEdit.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại dựng'**
  String get exportBackToEdit;

  /// No description provided for @exportFailedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không xuất được'**
  String get exportFailedTitle;

  /// No description provided for @exportFailedNote.
  ///
  /// In vi, this message translates to:
  /// **'Tệp dở đã được xoá; dự án không bị ảnh hưởng.'**
  String get exportFailedNote;

  /// No description provided for @exportChangeFolder.
  ///
  /// In vi, this message translates to:
  /// **'Đổi thư mục'**
  String get exportChangeFolder;

  /// No description provided for @exportRetry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get exportRetry;

  /// No description provided for @exportErrDiskFull.
  ///
  /// In vi, this message translates to:
  /// **'Ổ đĩa đã hết dung lượng.'**
  String get exportErrDiskFull;

  /// No description provided for @exportErrIo.
  ///
  /// In vi, this message translates to:
  /// **'Không ghi được tệp vào thư mục đã chọn.'**
  String get exportErrIo;

  /// No description provided for @exportErrEncoder.
  ///
  /// In vi, this message translates to:
  /// **'Bộ mã hoá không xuất được video với cấu hình này.'**
  String get exportErrEncoder;

  /// No description provided for @exportErrGpu.
  ///
  /// In vi, this message translates to:
  /// **'Không dùng được card đồ hoạ để dựng video.'**
  String get exportErrGpu;

  /// No description provided for @exportErrBusy.
  ///
  /// In vi, this message translates to:
  /// **'Đang có một lần xuất khác chạy.'**
  String get exportErrBusy;

  /// No description provided for @exportErrUnsupported.
  ///
  /// In vi, this message translates to:
  /// **'Máy này không hỗ trợ cấu hình đã chọn.'**
  String get exportErrUnsupported;

  /// No description provided for @exportErrNotImplemented.
  ///
  /// In vi, this message translates to:
  /// **'Engine trên nền tảng này chưa xuất được video.'**
  String get exportErrNotImplemented;

  /// No description provided for @durationSeconds.
  ///
  /// In vi, this message translates to:
  /// **'{s} giây'**
  String durationSeconds(String s);

  /// No description provided for @durationMinutes.
  ///
  /// In vi, this message translates to:
  /// **'{m} phút {s} giây'**
  String durationMinutes(String m, String s);

  /// No description provided for @addTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thêm tiêu đề'**
  String get addTitle;

  /// No description provided for @titleDefault.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tiêu đề'**
  String get titleDefault;

  /// No description provided for @tabText.
  ///
  /// In vi, this message translates to:
  /// **'Chữ'**
  String get tabText;

  /// No description provided for @clipKindTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề'**
  String get clipKindTitle;

  /// No description provided for @titleContent.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung (tối đa 2 dòng)'**
  String get titleContent;

  /// No description provided for @titleTooLong.
  ///
  /// In vi, this message translates to:
  /// **'Chữ tiêu đề dài — nên rút gọn'**
  String get titleTooLong;

  /// No description provided for @titleEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề không được để trống'**
  String get titleEmpty;

  /// No description provided for @errTextTooLong.
  ///
  /// In vi, this message translates to:
  /// **'Chữ quá dài (tối đa 1000 ký tự)'**
  String get errTextTooLong;

  /// No description provided for @errTrackLimit.
  ///
  /// In vi, this message translates to:
  /// **'Đã đạt số track tối đa'**
  String get errTrackLimit;

  /// No description provided for @errFontNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy font trên máy này'**
  String get errFontNotFound;

  /// No description provided for @fontLabel.
  ///
  /// In vi, this message translates to:
  /// **'Font'**
  String get fontLabel;

  /// No description provided for @weightLabel.
  ///
  /// In vi, this message translates to:
  /// **'Độ đậm'**
  String get weightLabel;

  /// No description provided for @menuFont.
  ///
  /// In vi, this message translates to:
  /// **'Font…'**
  String get menuFont;

  /// No description provided for @fontPickerTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn font'**
  String get fontPickerTitle;

  /// No description provided for @fontSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm font — gõ tên, không cần dấu'**
  String get fontSearchHint;

  /// No description provided for @fontPreviewLabel.
  ///
  /// In vi, this message translates to:
  /// **'Xem trước'**
  String get fontPreviewLabel;

  /// No description provided for @fontPreviewSample.
  ///
  /// In vi, this message translates to:
  /// **'Câu mẫu'**
  String get fontPreviewSample;

  /// No description provided for @fontPreviewText.
  ///
  /// In vi, this message translates to:
  /// **'Chữ đang chọn'**
  String get fontPreviewText;

  /// No description provided for @fontGroupRecent.
  ///
  /// In vi, this message translates to:
  /// **'Gần đây'**
  String get fontGroupRecent;

  /// No description provided for @fontGroupBold.
  ///
  /// In vi, this message translates to:
  /// **'Đậm dày · tiêu đề'**
  String get fontGroupBold;

  /// No description provided for @fontGroupSans.
  ///
  /// In vi, this message translates to:
  /// **'Không chân'**
  String get fontGroupSans;

  /// No description provided for @fontGroupSerif.
  ///
  /// In vi, this message translates to:
  /// **'Có chân'**
  String get fontGroupSerif;

  /// No description provided for @fontGroupHand.
  ///
  /// In vi, this message translates to:
  /// **'Viết tay'**
  String get fontGroupHand;

  /// No description provided for @fontGroupDecor.
  ///
  /// In vi, this message translates to:
  /// **'Trang trí · gothic'**
  String get fontGroupDecor;

  /// No description provided for @fontSystemScanning.
  ///
  /// In vi, this message translates to:
  /// **'Đang quét font trên máy…'**
  String get fontSystemScanning;

  /// No description provided for @fontRescan.
  ///
  /// In vi, this message translates to:
  /// **'Làm mới'**
  String get fontRescan;

  /// No description provided for @fontRescanning.
  ///
  /// In vi, this message translates to:
  /// **'Đang quét…'**
  String get fontRescanning;

  /// No description provided for @fontSystemError.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được font trên máy'**
  String get fontSystemError;

  /// No description provided for @fontAppError.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được font của app'**
  String get fontAppError;

  /// No description provided for @retry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get retry;

  /// No description provided for @fontClearSearch.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tìm'**
  String get fontClearSearch;

  /// No description provided for @fontSourceApp.
  ///
  /// In vi, this message translates to:
  /// **'App'**
  String get fontSourceApp;

  /// No description provided for @fontSourceSystem.
  ///
  /// In vi, this message translates to:
  /// **'Máy'**
  String get fontSourceSystem;

  /// No description provided for @fontNoVietnamese.
  ///
  /// In vi, this message translates to:
  /// **'Ă! Thiếu dấu'**
  String get fontNoVietnamese;

  /// No description provided for @fontReplaced.
  ///
  /// In vi, this message translates to:
  /// **'⇄ Font thay thế'**
  String get fontReplaced;

  /// No description provided for @fontReplacedNote.
  ///
  /// In vi, this message translates to:
  /// **'Mở trên máy có font gốc sẽ tự hiện lại đúng font.'**
  String get fontReplacedNote;

  /// No description provided for @fontOneWeight.
  ///
  /// In vi, this message translates to:
  /// **'Font chỉ có 1 độ đậm'**
  String get fontOneWeight;

  /// No description provided for @fontKeysHint.
  ///
  /// In vi, this message translates to:
  /// **'↑↓ thử · Enter chọn · Esc huỷ'**
  String get fontKeysHint;

  /// No description provided for @fontDone.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get fontDone;

  /// No description provided for @missingGlyphTitle.
  ///
  /// In vi, this message translates to:
  /// **'Font thiếu chữ có dấu tiếng Việt'**
  String get missingGlyphTitle;

  /// No description provided for @missingGlyphOther.
  ///
  /// In vi, this message translates to:
  /// **'Chọn font khác'**
  String get missingGlyphOther;

  /// No description provided for @missingGlyphUse.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn dùng'**
  String get missingGlyphUse;

  /// No description provided for @missingFontsView.
  ///
  /// In vi, this message translates to:
  /// **'Xem'**
  String get missingFontsView;

  /// No description provided for @missingFontsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Font trong dự án không có trên máy'**
  String get missingFontsTitle;

  /// No description provided for @weight100.
  ///
  /// In vi, this message translates to:
  /// **'Rất mảnh'**
  String get weight100;

  /// No description provided for @weight200.
  ///
  /// In vi, this message translates to:
  /// **'Mảnh hơn'**
  String get weight200;

  /// No description provided for @weight300.
  ///
  /// In vi, this message translates to:
  /// **'Mảnh'**
  String get weight300;

  /// No description provided for @weight400.
  ///
  /// In vi, this message translates to:
  /// **'Thường'**
  String get weight400;

  /// No description provided for @weight500.
  ///
  /// In vi, this message translates to:
  /// **'Vừa'**
  String get weight500;

  /// No description provided for @weight600.
  ///
  /// In vi, this message translates to:
  /// **'Đậm vừa'**
  String get weight600;

  /// No description provided for @weight700.
  ///
  /// In vi, this message translates to:
  /// **'Đậm'**
  String get weight700;

  /// No description provided for @weight800.
  ///
  /// In vi, this message translates to:
  /// **'Rất đậm'**
  String get weight800;

  /// No description provided for @weight900.
  ///
  /// In vi, this message translates to:
  /// **'Đen'**
  String get weight900;

  /// No description provided for @fontGroupApp.
  ///
  /// In vi, this message translates to:
  /// **'Font của app · {n}'**
  String fontGroupApp(int n);

  /// No description provided for @fontGroupSystem.
  ///
  /// In vi, this message translates to:
  /// **'Font trên máy · {n}'**
  String fontGroupSystem(int n);

  /// No description provided for @fontWeights.
  ///
  /// In vi, this message translates to:
  /// **'{n} độ đậm'**
  String fontWeights(int n);

  /// No description provided for @fontNoResult.
  ///
  /// In vi, this message translates to:
  /// **'Không có font nào tên “{q}”'**
  String fontNoResult(String q);

  /// No description provided for @fontTrying.
  ///
  /// In vi, this message translates to:
  /// **'Đang thử: {font}'**
  String fontTrying(String font);

  /// No description provided for @fontWeightChanged.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi độ đậm {from} → {to} (font không có {from})'**
  String fontWeightChanged(int from, int to);

  /// No description provided for @missingGlyphBody.
  ///
  /// In vi, this message translates to:
  /// **'Font “{font}” không có đủ chữ có dấu tiếng Việt. Các chữ bị thiếu có thể hiện sai hoặc thành ô trống trong video.'**
  String missingGlyphBody(String font);

  /// No description provided for @missingFontsNotice.
  ///
  /// In vi, this message translates to:
  /// **'Dự án dùng {n} font không có trên máy này: {names} — {m} lớp chữ đang hiển thị bằng font thay thế'**
  String missingFontsNotice(int n, String names, int m);

  /// No description provided for @missingFontsLayers.
  ///
  /// In vi, this message translates to:
  /// **'{m} lớp chữ'**
  String missingFontsLayers(int m);

  /// No description provided for @aiTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kênh điều khiển cho AI'**
  String get aiTitle;

  /// No description provided for @aiIntro.
  ///
  /// In vi, this message translates to:
  /// **'Cho trợ lý AI hoặc script trên chính máy này đọc và sửa dự án đang mở. Mọi thay đổi hiện ngay và hoàn tác được.'**
  String get aiIntro;

  /// No description provided for @aiModeOff.
  ///
  /// In vi, this message translates to:
  /// **'Tắt'**
  String get aiModeOff;

  /// No description provided for @aiModeRead.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đọc'**
  String get aiModeRead;

  /// No description provided for @aiModeEdit.
  ///
  /// In vi, this message translates to:
  /// **'Đọc và sửa'**
  String get aiModeEdit;

  /// No description provided for @aiPrivacy.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý AI bạn kết nối có thể gửi dữ liệu đọc được (tên clip, phụ đề, ảnh chụp preview) tới dịch vụ của nó — chỉ kết nối trợ lý bạn tin cậy.'**
  String get aiPrivacy;

  /// No description provided for @aiStarting.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật…'**
  String get aiStarting;

  /// No description provided for @aiOn.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật · {n} kết nối'**
  String aiOn(int n);

  /// No description provided for @aiFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không bật được: {error}'**
  String aiFailed(String error);

  /// No description provided for @aiAskOnConnect.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi khi có kết nối mới'**
  String get aiAskOnConnect;

  /// No description provided for @aiToken.
  ///
  /// In vi, this message translates to:
  /// **'Mã truy cập'**
  String get aiToken;

  /// No description provided for @aiTokenHint.
  ///
  /// In vi, this message translates to:
  /// **'Công cụ autocut trên máy này tự đọc mã. Chỉ cần tới khi tự viết công cụ khác.'**
  String get aiTokenHint;

  /// No description provided for @aiShow.
  ///
  /// In vi, this message translates to:
  /// **'Hiện'**
  String get aiShow;

  /// No description provided for @aiHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get aiHide;

  /// No description provided for @aiCopy.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép'**
  String get aiCopy;

  /// No description provided for @aiCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép'**
  String get aiCopied;

  /// No description provided for @aiNewToken.
  ///
  /// In vi, this message translates to:
  /// **'Tạo mã mới'**
  String get aiNewToken;

  /// No description provided for @aiConnectHow.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối'**
  String get aiConnectHow;

  /// No description provided for @aiConnectClaude.
  ///
  /// In vi, this message translates to:
  /// **'Claude Code — chạy một lần trong terminal:'**
  String get aiConnectClaude;

  /// No description provided for @aiConnectJson.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý khác hỗ trợ MCP — cấu hình:'**
  String get aiConnectJson;

  /// No description provided for @aiConnectCli.
  ///
  /// In vi, this message translates to:
  /// **'Script — thử trong terminal:'**
  String get aiConnectCli;

  /// No description provided for @aiCliMissing.
  ///
  /// In vi, this message translates to:
  /// **'Bản app này chưa kèm công cụ autocut ({path}).'**
  String aiCliMissing(String path);

  /// No description provided for @aiLog.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký'**
  String get aiLog;

  /// No description provided for @aiLogEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lệnh nào'**
  String get aiLogEmpty;

  /// No description provided for @aiLogExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất nhật ký…'**
  String get aiLogExport;

  /// No description provided for @aiLogExported.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {path}'**
  String aiLogExported(String path);

  /// No description provided for @aiActive.
  ///
  /// In vi, this message translates to:
  /// **'AI đang điều khiển: {names}'**
  String aiActive(String names);

  /// No description provided for @aiDisconnect.
  ///
  /// In vi, this message translates to:
  /// **'Ngắt kết nối'**
  String get aiDisconnect;

  /// No description provided for @aiExporting.
  ///
  /// In vi, this message translates to:
  /// **'AI đang xuất {name} · {percent}%'**
  String aiExporting(String name, int percent);

  /// No description provided for @aiExportFallback.
  ///
  /// In vi, this message translates to:
  /// **'bộ mã hoá phần cứng lỗi, đang dùng phần mềm'**
  String get aiExportFallback;

  /// No description provided for @aiConfirmTitle.
  ///
  /// In vi, this message translates to:
  /// **'{client} muốn:'**
  String aiConfirmTitle(String client);

  /// No description provided for @aiConfirmConnect.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối với Autocut'**
  String get aiConfirmConnect;

  /// No description provided for @aiConfirmDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá {n} clip ({duration}, {percent}% thời lượng)'**
  String aiConfirmDelete(int n, String duration, int percent);

  /// No description provided for @aiConfirmAspect.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tỉ lệ khung hình sang {value}'**
  String aiConfirmAspect(String value);

  /// No description provided for @aiConfirmFps.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tốc độ khung hình sang {value}'**
  String aiConfirmFps(String value);

  /// No description provided for @aiConfirmRelink.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết lại media với file có thời lượng khác (clip có thể bị cắt ngắn)'**
  String get aiConfirmRelink;

  /// No description provided for @aiConfirmOpen.
  ///
  /// In vi, this message translates to:
  /// **'Đóng dự án hiện tại và mở “{value}”'**
  String aiConfirmOpen(String value);

  /// No description provided for @aiConfirmClose.
  ///
  /// In vi, this message translates to:
  /// **'Lưu và đóng dự án “{value}”'**
  String aiConfirmClose(String value);

  /// No description provided for @aiConfirmExporting.
  ///
  /// In vi, this message translates to:
  /// **'Video AI đang xuất dở sẽ bị dừng.'**
  String get aiConfirmExporting;

  /// No description provided for @aiConfirmUndo.
  ///
  /// In vi, this message translates to:
  /// **'Có thể hoàn tác sau đó. Tự từ chối nếu không trả lời trong 60 giây.'**
  String get aiConfirmUndo;

  /// No description provided for @aiConfirmTimeout.
  ///
  /// In vi, this message translates to:
  /// **'Tự từ chối nếu không trả lời trong 60 giây.'**
  String get aiConfirmTimeout;

  /// No description provided for @aiConfirmRemember.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép loại này đến khi đóng app'**
  String get aiConfirmRemember;

  /// No description provided for @aiAllow.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép'**
  String get aiAllow;

  /// No description provided for @aiDeny.
  ///
  /// In vi, this message translates to:
  /// **'Từ chối'**
  String get aiDeny;

  /// No description provided for @subclips.
  ///
  /// In vi, this message translates to:
  /// **'Clip con'**
  String get subclips;

  /// No description provided for @subclipCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo clip con'**
  String get subclipCreate;

  /// No description provided for @subclipAutocut.
  ///
  /// In vi, this message translates to:
  /// **'Autocut highlight'**
  String get subclipAutocut;

  /// No description provided for @subclipAutocutShort.
  ///
  /// In vi, this message translates to:
  /// **'Autocut'**
  String get subclipAutocutShort;

  /// No description provided for @subclipExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất…'**
  String get subclipExport;

  /// No description provided for @subclipExportOne.
  ///
  /// In vi, this message translates to:
  /// **'Xuất clip này'**
  String get subclipExportOne;

  /// No description provided for @subclipRemove.
  ///
  /// In vi, this message translates to:
  /// **'Xoá clip con'**
  String get subclipRemove;

  /// No description provided for @subclipRemoveHint.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ bỏ đánh dấu, timeline giữ nguyên'**
  String get subclipRemoveHint;

  /// No description provided for @subclipRename.
  ///
  /// In vi, this message translates to:
  /// **'Đổi title'**
  String get subclipRename;

  /// No description provided for @subclipTitle.
  ///
  /// In vi, this message translates to:
  /// **'Title'**
  String get subclipTitle;

  /// No description provided for @subclipTitleAuto.
  ///
  /// In vi, this message translates to:
  /// **'Theo chữ tiêu đề trên hình'**
  String get subclipTitleAuto;

  /// No description provided for @subclipPosition.
  ///
  /// In vi, this message translates to:
  /// **'Vị trí'**
  String get subclipPosition;

  /// No description provided for @subclipDuration.
  ///
  /// In vi, this message translates to:
  /// **'Thời lượng'**
  String get subclipDuration;

  /// No description provided for @subclipStatus.
  ///
  /// In vi, this message translates to:
  /// **'Trạng thái'**
  String get subclipStatus;

  /// No description provided for @subclipEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có clip con'**
  String get subclipEmpty;

  /// No description provided for @subclipEmptyHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo trên dải “Clip con” của timeline (hoặc đặt điểm đầu I, điểm cuối O) rồi bấm “Tạo clip con”.'**
  String get subclipEmptyHint;

  /// No description provided for @subclipStripHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo ở đây để chọn đoạn'**
  String get subclipStripHint;

  /// No description provided for @subclipNeedRange.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một đoạn trên timeline trước'**
  String get subclipNeedRange;

  /// No description provided for @subclipNotAdjacent.
  ///
  /// In vi, this message translates to:
  /// **'Chọn các clip liền nhau trên cùng một khoảng thời gian'**
  String get subclipNotAdjacent;

  /// No description provided for @subclipRange.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn đang chọn'**
  String get subclipRange;

  /// No description provided for @subclipRangeClear.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ chọn đoạn'**
  String get subclipRangeClear;

  /// No description provided for @subclipOverlap.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng chọn chồng lên clip con {code}'**
  String subclipOverlap(String code);

  /// No description provided for @subclipTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Clip con phải dài ít nhất 1 giây'**
  String get subclipTooShort;

  /// No description provided for @subclipLimit.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 200 clip con trong một dự án'**
  String get subclipLimit;

  /// No description provided for @subclipGone.
  ///
  /// In vi, this message translates to:
  /// **'{count} clip con đã bị xoá vì không còn nội dung'**
  String subclipGone(String count);

  /// No description provided for @subclipLocked.
  ///
  /// In vi, this message translates to:
  /// **'Mã đã khoá sau lần xuất đầu'**
  String get subclipLocked;

  /// No description provided for @subclipUnlocked.
  ///
  /// In vi, this message translates to:
  /// **'Mã tạm, đổi theo thứ tự trên timeline'**
  String get subclipUnlocked;

  /// No description provided for @subclipRenumber.
  ///
  /// In vi, this message translates to:
  /// **'Đánh số lại theo thứ tự timeline'**
  String get subclipRenumber;

  /// No description provided for @subclipRenumberBody.
  ///
  /// In vi, this message translates to:
  /// **'Các mã HL đã khoá sẽ đổi theo thứ tự hiện tại và không còn khớp tên file đã xuất. Không hoàn tác được.'**
  String get subclipRenumberBody;

  /// No description provided for @subclipRenumberDo.
  ///
  /// In vi, this message translates to:
  /// **'Đánh số lại'**
  String get subclipRenumberDo;

  /// No description provided for @statusNever.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xuất'**
  String get statusNever;

  /// No description provided for @statusExported.
  ///
  /// In vi, this message translates to:
  /// **'Đã xuất'**
  String get statusExported;

  /// No description provided for @statusModified.
  ///
  /// In vi, this message translates to:
  /// **'Đã sửa sau khi xuất'**
  String get statusModified;

  /// No description provided for @statusFailed.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi lần trước'**
  String get statusFailed;

  /// No description provided for @flagNoTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có chữ tiêu đề'**
  String get flagNoTitle;

  /// No description provided for @flagTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Clip con ngắn hơn 1 giây'**
  String get flagTooShort;

  /// No description provided for @flagFontReplaced.
  ///
  /// In vi, this message translates to:
  /// **'Font thay thế'**
  String get flagFontReplaced;

  /// No description provided for @autocutDialogBody.
  ///
  /// In vi, this message translates to:
  /// **'Đưa đoạn này về khung highlight 9:16 (hình 16:9 ở giữa, nền đen) và đặt chữ tiêu đề. Không tự xuất.'**
  String get autocutDialogBody;

  /// No description provided for @autocutTitleLabel.
  ///
  /// In vi, this message translates to:
  /// **'Chữ tiêu đề (tối đa 2 dòng, để trống nếu chưa có)'**
  String get autocutTitleLabel;

  /// No description provided for @autocutNewProjectTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án highlight mới?'**
  String get autocutNewProjectTitle;

  /// No description provided for @autocutNewProjectBody.
  ///
  /// In vi, this message translates to:
  /// **'Dự án này không phải khung 9:16. Autocut sẽ tạo dự án “{name}” chỉ gồm đoạn đang chọn; dự án này giữ nguyên.'**
  String autocutNewProjectBody(String name);

  /// No description provided for @autocutNewProjectDo.
  ///
  /// In vi, this message translates to:
  /// **'Tạo và mở'**
  String get autocutNewProjectDo;

  /// No description provided for @autocutDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã Autocut {code}'**
  String autocutDone(String code);

  /// No description provided for @titleFontAll.
  ///
  /// In vi, this message translates to:
  /// **'Áp font này cho mọi chữ tiêu đề clip con trong dự án'**
  String get titleFontAll;

  /// No description provided for @titleFontAllDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi font {count} chữ tiêu đề'**
  String titleFontAllDone(String count);

  /// No description provided for @exportWhole.
  ///
  /// In vi, this message translates to:
  /// **'Cả dự án thành 1 file'**
  String get exportWhole;

  /// No description provided for @exportSubclips.
  ///
  /// In vi, this message translates to:
  /// **'Các clip con ({count})'**
  String exportSubclips(String count);

  /// No description provided for @exportPickNeeded.
  ///
  /// In vi, this message translates to:
  /// **'Cần xuất ({count})'**
  String exportPickNeeded(String count);

  /// No description provided for @exportPickAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả ({count})'**
  String exportPickAll(String count);

  /// No description provided for @exportPickNone.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ chọn'**
  String get exportPickNone;

  /// No description provided for @exportPicked.
  ///
  /// In vi, this message translates to:
  /// **'Đã chọn {n}/{total} · {time}'**
  String exportPicked(String n, String total, String time);

  /// No description provided for @exportNameTemplate.
  ///
  /// In vi, this message translates to:
  /// **'Tên file'**
  String get exportNameTemplate;

  /// No description provided for @exportNameTemplateHelp.
  ///
  /// In vi, this message translates to:
  /// **'Biến dùng được: {vars}'**
  String exportNameTemplateHelp(String vars);

  /// No description provided for @exportNameUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Không có biến {name}'**
  String exportNameUnknown(String name);

  /// No description provided for @exportNameUnclosed.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu dấu ngoặc cho “{brace}”'**
  String exportNameUnclosed(String brace);

  /// No description provided for @exportNameNoClip.
  ///
  /// In vi, this message translates to:
  /// **'Cần có HL hoặc title trong tên file, nếu không các clip sẽ trùng tên'**
  String get exportNameNoClip;

  /// No description provided for @exportNameExample.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: {name}'**
  String exportNameExample(String name);

  /// No description provided for @exportStartNumber.
  ///
  /// In vi, this message translates to:
  /// **'Số bắt đầu'**
  String get exportStartNumber;

  /// No description provided for @exportLiveDate.
  ///
  /// In vi, this message translates to:
  /// **'Ngày live'**
  String get exportLiveDate;

  /// No description provided for @exportLiveDateBad.
  ///
  /// In vi, this message translates to:
  /// **'Dạng MMDDYYYY, ví dụ 12232026'**
  String get exportLiveDateBad;

  /// No description provided for @exportNClips.
  ///
  /// In vi, this message translates to:
  /// **'Xuất {count} clip'**
  String exportNClips(String count);

  /// No description provided for @exportNewVersion.
  ///
  /// In vi, this message translates to:
  /// **'→ lưu bản mới {name} (không ghi đè)'**
  String exportNewVersion(String name);

  /// No description provided for @exportOfflineClips.
  ///
  /// In vi, this message translates to:
  /// **'{codes}: thiếu file media, các clip này sẽ báo lỗi; clip khác vẫn xuất'**
  String exportOfflineClips(String codes);

  /// No description provided for @batchTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đang xuất clip {i}/{n}'**
  String batchTitle(String i, String n);

  /// No description provided for @batchOverall.
  ///
  /// In vi, this message translates to:
  /// **'{pct}% cả lô'**
  String batchOverall(String pct);

  /// No description provided for @batchWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Chờ'**
  String get batchWaiting;

  /// No description provided for @batchSkipClip.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ clip này'**
  String get batchSkipClip;

  /// No description provided for @batchDrop.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ'**
  String get batchDrop;

  /// No description provided for @batchCancelAll.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ cả lô'**
  String get batchCancelAll;

  /// No description provided for @batchCancelBody.
  ///
  /// In vi, this message translates to:
  /// **'Clip đang xuất dở sẽ bị xoá file tạm. Clip đã xong giữ nguyên file.'**
  String get batchCancelBody;

  /// No description provided for @batchNote.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung xuất là dự án lúc bấm Xuất.'**
  String get batchNote;

  /// No description provided for @batchDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã xuất {ok}/{total} clip'**
  String batchDone(String ok, String total);

  /// No description provided for @batchSummary.
  ///
  /// In vi, this message translates to:
  /// **'{ok} xong · {skipped} bỏ qua · {failed} lỗi · {cancelled} huỷ'**
  String batchSummary(
    String ok,
    String skipped,
    String failed,
    String cancelled,
  );

  /// No description provided for @batchRetry.
  ///
  /// In vi, this message translates to:
  /// **'Xuất lại các clip lỗi ({count})'**
  String batchRetry(String count);

  /// No description provided for @batchSkipped.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua: đã xuất và không đổi'**
  String get batchSkipped;

  /// No description provided for @batchCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ'**
  String get batchCancelled;

  /// No description provided for @batchNotRun.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xuất: lô đã dừng'**
  String get batchNotRun;

  /// No description provided for @batchNameTaken.
  ///
  /// In vi, this message translates to:
  /// **'Trùng tên với file có sẵn — đổi title/mẫu tên hoặc chuyển file đi'**
  String get batchNameTaken;

  /// No description provided for @batchMediaOffline.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu file media trong clip này'**
  String get batchMediaOffline;

  /// No description provided for @capAuto.
  ///
  /// In vi, this message translates to:
  /// **'Phụ đề tự động'**
  String get capAuto;

  /// No description provided for @capAutoShort.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tự động'**
  String get capAutoShort;

  /// No description provided for @capAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm câu'**
  String get capAdd;

  /// No description provided for @capNewText.
  ///
  /// In vi, this message translates to:
  /// **'Phụ đề mới'**
  String get capNewText;

  /// No description provided for @capIntro.
  ///
  /// In vi, this message translates to:
  /// **'Nhận dạng tiếng Việt ngay trên máy, âm thanh không gửi đi đâu. Vẫn dựng tiếp được trong lúc chạy.'**
  String get capIntro;

  /// No description provided for @capScope.
  ///
  /// In vi, this message translates to:
  /// **'Phạm vi'**
  String get capScope;

  /// No description provided for @capScopeClips.
  ///
  /// In vi, this message translates to:
  /// **'Clip đang chọn ({n})'**
  String capScopeClips(String n);

  /// No description provided for @capScopeRange.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn đã đánh dấu / clip con'**
  String get capScopeRange;

  /// No description provided for @capScopeAll.
  ///
  /// In vi, this message translates to:
  /// **'Toàn bộ dự án'**
  String get capScopeAll;

  /// No description provided for @capWords.
  ///
  /// In vi, this message translates to:
  /// **'Số từ mỗi câu (tối đa)'**
  String get capWords;

  /// No description provided for @capWillReplace.
  ///
  /// In vi, this message translates to:
  /// **'Phạm vi này đã có {n} câu phụ đề, sẽ được thay bằng kết quả mới.'**
  String capWillReplace(String n);

  /// No description provided for @capKeepEdited.
  ///
  /// In vi, this message translates to:
  /// **'Giữ {n} câu viết hoặc sửa tay'**
  String capKeepEdited(String n);

  /// No description provided for @capCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo phụ đề'**
  String get capCreate;

  /// No description provided for @capReplaceDo.
  ///
  /// In vi, this message translates to:
  /// **'Thay thế'**
  String get capReplaceDo;

  /// No description provided for @capLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang nạp mô hình nhận dạng…'**
  String get capLoading;

  /// No description provided for @capRunning.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhận dạng {percent}'**
  String capRunning(String percent);

  /// No description provided for @capRunningEta.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhận dạng {percent} · còn khoảng {sec} giây'**
  String capRunningEta(String percent, String sec);

  /// No description provided for @capDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo {n} câu phụ đề.'**
  String capDone(String n);

  /// No description provided for @capStale.
  ///
  /// In vi, this message translates to:
  /// **'{n} clip đã thay đổi trong lúc chạy nên chưa có phụ đề.'**
  String capStale(String n);

  /// No description provided for @capNoSpeech.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy lời nói trong phạm vi đã chọn.'**
  String get capNoSpeech;

  /// No description provided for @capQuestion.
  ///
  /// In vi, this message translates to:
  /// **'Câu hỏi nghe được: “{q}”'**
  String capQuestion(String q);

  /// No description provided for @capUseAsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đặt làm tiêu đề'**
  String get capUseAsTitle;

  /// No description provided for @capModelMissing.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu mô hình nhận dạng ({reason}). Cần cài lại hoặc cập nhật app.'**
  String capModelMissing(String reason);

  /// No description provided for @capUnsupported.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị này chưa hỗ trợ phụ đề tự động.'**
  String get capUnsupported;

  /// No description provided for @capBusy.
  ///
  /// In vi, this message translates to:
  /// **'Đang có một lượt nhận dạng khác chạy.'**
  String get capBusy;

  /// No description provided for @capOverlap.
  ///
  /// In vi, this message translates to:
  /// **'Chỗ này đã có phụ đề khác'**
  String get capOverlap;

  /// No description provided for @capNotAdjacent.
  ///
  /// In vi, this message translates to:
  /// **'Các câu phải nằm liền nhau'**
  String get capNotAdjacent;

  /// No description provided for @capEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có phụ đề'**
  String get capEmpty;

  /// No description provided for @capEmptyHint.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tự động từ lời nói, nhập file SRT, hoặc thêm câu tại vị trí đang phát.'**
  String get capEmptyHint;

  /// No description provided for @capImport.
  ///
  /// In vi, this message translates to:
  /// **'Nhập SRT'**
  String get capImport;

  /// No description provided for @capExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất SRT'**
  String get capExport;

  /// No description provided for @capImportReplace.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang có {n} câu phụ đề. Nhập file sẽ thay toàn bộ.'**
  String capImportReplace(String n);

  /// No description provided for @capImported.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập {n} câu.'**
  String capImported(String n);

  /// No description provided for @capImportedSkipped.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập {n} câu, bỏ qua {bad} chỗ lỗi (dòng {lines}).'**
  String capImportedSkipped(String n, String bad, String lines);

  /// No description provided for @capSrtBad.
  ///
  /// In vi, this message translates to:
  /// **'File không phải SRT UTF-8 hoặc không đọc được. Phụ đề không thay đổi.'**
  String get capSrtBad;

  /// No description provided for @capExported.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {name}'**
  String capExported(String name);

  /// No description provided for @capFindReplace.
  ///
  /// In vi, this message translates to:
  /// **'Tìm và thay thế'**
  String get capFindReplace;

  /// No description provided for @capFind.
  ///
  /// In vi, this message translates to:
  /// **'Tìm'**
  String get capFind;

  /// No description provided for @capReplaceWith.
  ///
  /// In vi, this message translates to:
  /// **'Thay bằng'**
  String get capReplaceWith;

  /// No description provided for @capReplaceAll.
  ///
  /// In vi, this message translates to:
  /// **'Thay tất cả'**
  String get capReplaceAll;

  /// No description provided for @capMatchCase.
  ///
  /// In vi, this message translates to:
  /// **'Phân biệt hoa thường'**
  String get capMatchCase;

  /// No description provided for @capIgnoreAccents.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua dấu khi tìm'**
  String get capIgnoreAccents;

  /// No description provided for @capReplaced.
  ///
  /// In vi, this message translates to:
  /// **'Đã thay {hits} chỗ trong {n} câu.'**
  String capReplaced(String hits, String n);

  /// No description provided for @capClear.
  ///
  /// In vi, this message translates to:
  /// **'Xoá toàn bộ phụ đề'**
  String get capClear;

  /// No description provided for @capClearBody.
  ///
  /// In vi, this message translates to:
  /// **'Xoá {n} câu phụ đề trên timeline. Hoàn tác được.'**
  String capClearBody(String n);

  /// No description provided for @capSplit.
  ///
  /// In vi, this message translates to:
  /// **'Tách tại con trỏ'**
  String get capSplit;

  /// No description provided for @capMerge.
  ///
  /// In vi, this message translates to:
  /// **'Gộp với câu sau'**
  String get capMerge;

  /// No description provided for @capEditTimes.
  ///
  /// In vi, this message translates to:
  /// **'Sửa thời gian'**
  String get capEditTimes;

  /// No description provided for @capStart.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu'**
  String get capStart;

  /// No description provided for @capEnd.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc'**
  String get capEnd;

  /// No description provided for @capTooWide.
  ///
  /// In vi, this message translates to:
  /// **'dài hơn 1 dòng, nên tách'**
  String get capTooWide;

  /// No description provided for @capFontAll.
  ///
  /// In vi, this message translates to:
  /// **'Dùng font này cho mọi phụ đề'**
  String get capFontAll;

  /// No description provided for @capEditInPanel.
  ///
  /// In vi, this message translates to:
  /// **'Sửa chữ trong panel Phụ đề'**
  String get capEditInPanel;

  /// No description provided for @capWithAutocut.
  ///
  /// In vi, this message translates to:
  /// **'Tạo phụ đề tự động'**
  String get capWithAutocut;

  /// No description provided for @capWithAutocutReplace.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn này đã có phụ đề. Bật để tạo lại, câu sửa tay được giữ.'**
  String get capWithAutocutReplace;

  /// No description provided for @capCacheTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kết quả nhận dạng đã lưu'**
  String get capCacheTitle;

  /// No description provided for @capCache.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng {mb} MB'**
  String capCache(String mb);

  /// No description provided for @capCacheHint.
  ///
  /// In vi, this message translates to:
  /// **'Giữ lại để tạo lại phụ đề không phải nhận dạng từ đầu.'**
  String get capCacheHint;

  /// No description provided for @capCacheClear.
  ///
  /// In vi, this message translates to:
  /// **'Xoá hết'**
  String get capCacheClear;

  /// No description provided for @capCacheClearBody.
  ///
  /// In vi, this message translates to:
  /// **'Xoá kết quả nhận dạng của mọi dự án. Phụ đề trên timeline không đổi; lần tạo sau phải nhận dạng lại từ đầu. Không hoàn tác được.'**
  String get capCacheClearBody;

  /// No description provided for @badScan.
  ///
  /// In vi, this message translates to:
  /// **'Quét từ tục'**
  String get badScan;

  /// No description provided for @badMuteHere.
  ///
  /// In vi, this message translates to:
  /// **'Tắt tiếng tại đây'**
  String get badMuteHere;

  /// No description provided for @badIntro.
  ///
  /// In vi, this message translates to:
  /// **'Nghe lại lời nói ngay trên máy để tìm từ tục. Chưa sửa gì cho tới khi bấm che.'**
  String get badIntro;

  /// No description provided for @badLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang nạp mô hình nhận dạng…'**
  String get badLoading;

  /// No description provided for @badRunning.
  ///
  /// In vi, this message translates to:
  /// **'Đang quét {percent}'**
  String badRunning(String percent);

  /// No description provided for @badNone.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy từ tục nào.'**
  String get badNone;

  /// No description provided for @badFound.
  ///
  /// In vi, this message translates to:
  /// **'Tìm thấy {n} chỗ. Nghe thử các chỗ “cần xem” rồi bấm che.'**
  String badFound(String n);

  /// No description provided for @badPending.
  ///
  /// In vi, this message translates to:
  /// **'Tìm thấy ({n})'**
  String badPending(String n);

  /// No description provided for @badRisky.
  ///
  /// In vi, this message translates to:
  /// **'cần xem: dễ bắt nhầm'**
  String get badRisky;

  /// No description provided for @badHinted.
  ///
  /// In vi, this message translates to:
  /// **'chỉ nghe thấy ở lượt nghe kỹ'**
  String get badHinted;

  /// No description provided for @badSkipped.
  ///
  /// In vi, this message translates to:
  /// **'lần trước đã bỏ qua'**
  String get badSkipped;

  /// No description provided for @badLiteral.
  ///
  /// In vi, this message translates to:
  /// **'cần xem: có thể nghĩa đen'**
  String get badLiteral;

  /// No description provided for @badEstimated.
  ///
  /// In vi, this message translates to:
  /// **'mép ước lượng'**
  String get badEstimated;

  /// No description provided for @badApply.
  ///
  /// In vi, this message translates to:
  /// **'Che {n} chỗ'**
  String badApply(String n);

  /// No description provided for @badApplied.
  ///
  /// In vi, this message translates to:
  /// **'Đã che {n} chỗ.'**
  String badApplied(String n);

  /// No description provided for @badAll.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hết'**
  String get badAll;

  /// No description provided for @badNoneChecked.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ chọn hết'**
  String get badNoneChecked;

  /// No description provided for @badHeavy.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn {range} chửi nhiều, máy dễ bỏ sót. Nên nghe lại cả đoạn.'**
  String badHeavy(String range);

  /// No description provided for @badListen.
  ///
  /// In vi, this message translates to:
  /// **'Nghe thử'**
  String get badListen;

  /// No description provided for @badEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa che chỗ nào'**
  String get badEmpty;

  /// No description provided for @badEmptyHint.
  ///
  /// In vi, this message translates to:
  /// **'Quét để tìm từ tục, hoặc đặt vị trí phát vào từ cần che rồi bấm M.'**
  String get badEmptyHint;

  /// No description provided for @mutesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đang che ({n})'**
  String mutesTitle(String n);

  /// No description provided for @muteStyle.
  ///
  /// In vi, this message translates to:
  /// **'Cách che'**
  String get muteStyle;

  /// No description provided for @muteSound.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng “piu”'**
  String get muteSound;

  /// No description provided for @muteSilence.
  ///
  /// In vi, this message translates to:
  /// **'Tắt hẳn'**
  String get muteSilence;

  /// No description provided for @muteReduce.
  ///
  /// In vi, this message translates to:
  /// **'Giảm nhỏ'**
  String get muteReduce;

  /// No description provided for @muteWhich.
  ///
  /// In vi, this message translates to:
  /// **'Âm thay thế'**
  String get muteWhich;

  /// No description provided for @muteLevel.
  ///
  /// In vi, this message translates to:
  /// **'Độ to {db} dB'**
  String muteLevel(String db);

  /// No description provided for @mutePercent.
  ///
  /// In vi, this message translates to:
  /// **'Còn {percent}%'**
  String mutePercent(String percent);

  /// No description provided for @soundPiu.
  ///
  /// In vi, this message translates to:
  /// **'Piu'**
  String get soundPiu;

  /// No description provided for @soundHorn.
  ///
  /// In vi, this message translates to:
  /// **'Còi'**
  String get soundHorn;

  /// No description provided for @soundDuck.
  ///
  /// In vi, this message translates to:
  /// **'Vịt'**
  String get soundDuck;

  /// No description provided for @soundBoing.
  ///
  /// In vi, this message translates to:
  /// **'Lò xo'**
  String get soundBoing;

  /// No description provided for @soundBeep.
  ///
  /// In vi, this message translates to:
  /// **'Bíp'**
  String get soundBeep;

  /// No description provided for @muteRestyle.
  ///
  /// In vi, this message translates to:
  /// **'Áp cách che này cho tất cả'**
  String get muteRestyle;

  /// No description provided for @muteRestyled.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi {n} chỗ.'**
  String muteRestyled(String n);

  /// No description provided for @muteRemoveAll.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ che tất cả'**
  String get muteRemoveAll;

  /// No description provided for @muteRemoveAllBody.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ che {n} chỗ trên timeline. Hoàn tác được.'**
  String muteRemoveAllBody(String n);

  /// No description provided for @muteRemove.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ che'**
  String get muteRemove;

  /// No description provided for @muteLeft.
  ///
  /// In vi, this message translates to:
  /// **'Nới thêm một tiếng bên trái'**
  String get muteLeft;

  /// No description provided for @muteRight.
  ///
  /// In vi, this message translates to:
  /// **'Nới thêm một tiếng bên phải'**
  String get muteRight;

  /// No description provided for @muteByHand.
  ///
  /// In vi, this message translates to:
  /// **'che tay'**
  String get muteByHand;

  /// No description provided for @muteNoSpeech.
  ///
  /// In vi, this message translates to:
  /// **'Không nghe thấy tiếng nói ở đây.'**
  String get muteNoSpeech;

  /// No description provided for @muteAlready.
  ///
  /// In vi, this message translates to:
  /// **'Chỗ này đã che rồi.'**
  String get muteAlready;

  /// No description provided for @muteTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn che quá ngắn (tối thiểu 20 ms).'**
  String get muteTooShort;

  /// No description provided for @muteNoClip.
  ///
  /// In vi, this message translates to:
  /// **'Không có clip có tiếng tại vị trí phát.'**
  String get muteNoClip;

  /// No description provided for @muteWholeSound.
  ///
  /// In vi, this message translates to:
  /// **'Hiện che cả tiếng của clip (gồm nhạc/game trong đoạn đó). Tách riêng giọng sẽ có sau.'**
  String get muteWholeSound;

  /// No description provided for @mregStart.
  ///
  /// In vi, this message translates to:
  /// **'Đầu'**
  String get mregStart;

  /// No description provided for @mregEnd.
  ///
  /// In vi, this message translates to:
  /// **'Cuối'**
  String get mregEnd;

  /// No description provided for @mregMusic.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc'**
  String get mregMusic;

  /// No description provided for @mregPurpose.
  ///
  /// In vi, this message translates to:
  /// **'Mục đích'**
  String get mregPurpose;

  /// No description provided for @mregStyle.
  ///
  /// In vi, this message translates to:
  /// **'Kiểu'**
  String get mregStyle;

  /// No description provided for @mregReduce.
  ///
  /// In vi, this message translates to:
  /// **'Giảm'**
  String get mregReduce;

  /// No description provided for @mregLeft.
  ///
  /// In vi, this message translates to:
  /// **'Còn lại'**
  String get mregLeft;

  /// No description provided for @mregFade.
  ///
  /// In vi, this message translates to:
  /// **'Fade'**
  String get mregFade;

  /// No description provided for @mregFadeNote.
  ///
  /// In vi, this message translates to:
  /// **'0–2000 ms, nằm ngoài hai mép vùng'**
  String get mregFadeNote;

  /// No description provided for @mregReplace.
  ///
  /// In vi, this message translates to:
  /// **'⇄ Thay nhạc'**
  String get mregReplace;

  /// No description provided for @mregListen.
  ///
  /// In vi, this message translates to:
  /// **'▶ Nghe thử'**
  String get mregListen;

  /// No description provided for @mregListenHint.
  ///
  /// In vi, this message translates to:
  /// **'Nghe từ trước 2 giây đến sau 2 giây'**
  String get mregListenHint;

  /// No description provided for @mregOriginalHint.
  ///
  /// In vi, this message translates to:
  /// **'giữ để nghe gốc'**
  String get mregOriginalHint;

  /// No description provided for @mregDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá vùng'**
  String get mregDelete;

  /// No description provided for @mregDeleteMany.
  ///
  /// In vi, this message translates to:
  /// **'Xoá {n} vùng'**
  String mregDeleteMany(String n);

  /// No description provided for @mregMany.
  ///
  /// In vi, this message translates to:
  /// **'{n} vùng nhạc'**
  String mregMany(String n);

  /// No description provided for @mregManyMixed.
  ///
  /// In vi, this message translates to:
  /// **'{n} vùng'**
  String mregManyMixed(String n);

  /// No description provided for @mregMixed.
  ///
  /// In vi, this message translates to:
  /// **'Đang chọn cả vùng nhạc và vùng từ cấm: chỉ đổi mục đích hoặc xoá được.'**
  String get mregMixed;

  /// No description provided for @mregWordNote.
  ///
  /// In vi, this message translates to:
  /// **'Kiểu che từ cấm chỉnh ở panel Từ cấm.'**
  String get mregWordNote;

  /// No description provided for @mregPickOne.
  ///
  /// In vi, this message translates to:
  /// **'Chọn 1 vùng để thay nhạc'**
  String get mregPickOne;

  /// No description provided for @mregOverlap.
  ///
  /// In vi, this message translates to:
  /// **'Có {n} vùng từ cấm nằm trong vùng này'**
  String mregOverlap(String n);

  /// No description provided for @mregVoice.
  ///
  /// In vi, this message translates to:
  /// **'Vùng nhạc tắt cả giọng nói và tiếng game trong đoạn này. Cần giữ giọng?'**
  String get mregVoice;

  /// No description provided for @mregSplit.
  ///
  /// In vi, this message translates to:
  /// **'Tách nhạc'**
  String get mregSplit;

  /// No description provided for @mregSoon.
  ///
  /// In vi, this message translates to:
  /// **'Sắp có'**
  String get mregSoon;

  /// No description provided for @mregReduceRisk.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc giảm nhỏ vẫn có thể bị nền tảng nhận ra.'**
  String get mregReduceRisk;

  /// No description provided for @mregNoSound.
  ///
  /// In vi, this message translates to:
  /// **'Clip này không có âm thanh'**
  String get mregNoSound;

  /// No description provided for @mregWidened.
  ///
  /// In vi, this message translates to:
  /// **'Vùng nhạc tối thiểu 0,5 giây'**
  String get mregWidened;

  /// No description provided for @mregMerged.
  ///
  /// In vi, this message translates to:
  /// **'Đã gộp {n} vùng nhạc'**
  String mregMerged(String n);

  /// No description provided for @mregNowMuted.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi sang Tắt hẳn: vùng nhạc không dùng âm thay thế'**
  String get mregNowMuted;

  /// No description provided for @mregNoSoundStyle.
  ///
  /// In vi, this message translates to:
  /// **'Vùng nhạc không dùng âm thay thế'**
  String get mregNoSoundStyle;

  /// No description provided for @mregNeedRange.
  ///
  /// In vi, this message translates to:
  /// **'Đặt điểm đầu bằng I và điểm cuối bằng O trước.'**
  String get mregNeedRange;

  /// No description provided for @mregCreate.
  ///
  /// In vi, this message translates to:
  /// **'♫ Tạo vùng nhạc'**
  String get mregCreate;

  /// No description provided for @mregCreateNow.
  ///
  /// In vi, this message translates to:
  /// **'Tạo'**
  String get mregCreateNow;

  /// No description provided for @mregToMusic.
  ///
  /// In vi, this message translates to:
  /// **'Đổi thành vùng nhạc'**
  String get mregToMusic;

  /// No description provided for @mregToWord.
  ///
  /// In vi, this message translates to:
  /// **'Đổi thành vùng từ cấm'**
  String get mregToWord;

  /// No description provided for @mregChange.
  ///
  /// In vi, this message translates to:
  /// **'Đổi…'**
  String get mregChange;

  /// No description provided for @mregClear.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ'**
  String get mregClear;

  /// No description provided for @mregLoop.
  ///
  /// In vi, this message translates to:
  /// **'Lặp lại cho đủ vùng'**
  String get mregLoop;

  /// No description provided for @mregDrift.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc thay thế lệch vùng'**
  String get mregDrift;

  /// No description provided for @mregRealign.
  ///
  /// In vi, this message translates to:
  /// **'Căn lại theo vùng'**
  String get mregRealign;

  /// No description provided for @mregFilterAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get mregFilterAll;

  /// No description provided for @mregEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có vùng nhạc. Bấm G rồi kéo trên sóng âm đoạn có nhạc.'**
  String get mregEmpty;

  /// No description provided for @mregReplaceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thay nhạc'**
  String get mregReplaceTitle;

  /// No description provided for @mregPickerRegion.
  ///
  /// In vi, this message translates to:
  /// **'Vùng {seconds} s · fade {ms} ms'**
  String mregPickerRegion(String seconds, String ms);

  /// No description provided for @mregMySongs.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc của tôi'**
  String get mregMySongs;

  /// No description provided for @mregFromClip.
  ///
  /// In vi, this message translates to:
  /// **'Trích từ clip…'**
  String get mregFromClip;

  /// No description provided for @mregOnline.
  ///
  /// In vi, this message translates to:
  /// **'Online · Sắp có'**
  String get mregOnline;

  /// No description provided for @mregImport.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tệp…'**
  String get mregImport;

  /// No description provided for @mregSourceNote.
  ///
  /// In vi, this message translates to:
  /// **'Mở bằng nguồn dùng gần nhất.'**
  String get mregSourceNote;

  /// No description provided for @mregSongLonger.
  ///
  /// In vi, this message translates to:
  /// **'Dài hơn vùng'**
  String get mregSongLonger;

  /// No description provided for @mregSongShorter.
  ///
  /// In vi, this message translates to:
  /// **'Ngắn hơn vùng {seconds} s'**
  String mregSongShorter(String seconds);

  /// No description provided for @mregLoopFill.
  ///
  /// In vi, this message translates to:
  /// **'Lặp lại để lấp đủ vùng'**
  String get mregLoopFill;

  /// No description provided for @mregTryIn.
  ///
  /// In vi, this message translates to:
  /// **'Nghe thử với vùng'**
  String get mregTryIn;

  /// No description provided for @mregUseSong.
  ///
  /// In vi, this message translates to:
  /// **'Dùng bài này'**
  String get mregUseSong;

  /// No description provided for @mregReplaced.
  ///
  /// In vi, this message translates to:
  /// **'Đã thay nhạc vùng {seconds} s'**
  String mregReplaced(String seconds);

  /// No description provided for @mregNoticeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trước khi thay nhạc'**
  String get mregNoticeTitle;

  /// No description provided for @mregNoticeRisk.
  ///
  /// In vi, this message translates to:
  /// **'Tắt hoặc thay nhạc giúp giảm khả năng video bị nền tảng nhận diện nhạc bản quyền, nhưng không đảm bảo video sẽ không bị đánh dấu. Phần nhạc còn sót (kể cả khi đã giảm nhỏ) vẫn có thể bị phát hiện.'**
  String get mregNoticeRisk;

  /// No description provided for @mregNoticeRights.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ dùng nhạc thay thế mà bạn có quyền sử dụng. Autocut không kiểm tra bản quyền của file nhạc bạn tự thêm hoặc trích từ clip.'**
  String get mregNoticeRights;

  /// No description provided for @mregNoticeHide.
  ///
  /// In vi, this message translates to:
  /// **'Không hiện lại'**
  String get mregNoticeHide;

  /// No description provided for @mregNoticeOk.
  ///
  /// In vi, this message translates to:
  /// **'Đã hiểu'**
  String get mregNoticeOk;

  /// No description provided for @musicLoop.
  ///
  /// In vi, this message translates to:
  /// **'Lặp tới cuối video'**
  String get musicLoop;

  /// No description provided for @errTooShortToLoop.
  ///
  /// In vi, this message translates to:
  /// **'Bài dưới 1 giây không lặp được'**
  String get errTooShortToLoop;

  /// No description provided for @errLoopNeedsMusic.
  ///
  /// In vi, this message translates to:
  /// **'Clip đang lặp chỉ dùng được vai trò Nhạc. Tắt lặp trước khi đổi vai trò.'**
  String get errLoopNeedsMusic;

  /// No description provided for @errNoSoundMode.
  ///
  /// In vi, this message translates to:
  /// **'Vùng nhạc chỉ tắt hẳn hoặc giảm được, không dùng âm thay thế.'**
  String get errNoSoundMode;

  /// No description provided for @errNotMusicRegion.
  ///
  /// In vi, this message translates to:
  /// **'Đây không phải vùng nhạc'**
  String get errNotMusicRegion;

  /// No description provided for @errNoRegionMusic.
  ///
  /// In vi, this message translates to:
  /// **'Vùng này chưa có nhạc thay thế'**
  String get errNoRegionMusic;

  /// No description provided for @errRegionGone.
  ///
  /// In vi, this message translates to:
  /// **'Vùng này không còn nữa'**
  String get errRegionGone;

  /// No description provided for @badList.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách từ cấm'**
  String get badList;

  /// No description provided for @badListHint.
  ///
  /// In vi, this message translates to:
  /// **'Dùng cho mọi dự án trên máy này. So khớp không phân biệt hoa thường.'**
  String get badListHint;

  /// No description provided for @badListAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm từ hoặc cụm từ (tối đa 5 tiếng)'**
  String get badListAdd;

  /// No description provided for @badListRisky.
  ///
  /// In vi, this message translates to:
  /// **'Dễ bắt nhầm'**
  String get badListRisky;

  /// No description provided for @badListRiskyHint.
  ///
  /// In vi, this message translates to:
  /// **'Từ này chỉ được đánh dấu “cần xem”, không tự chọn'**
  String get badListRiskyHint;

  /// No description provided for @badListReset.
  ///
  /// In vi, this message translates to:
  /// **'Về mặc định'**
  String get badListReset;

  /// No description provided for @badListResetBody.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ mọi thay đổi trong danh sách từ cấm trên máy này. Không hoàn tác được.'**
  String get badListResetBody;

  /// No description provided for @badListSpellings.
  ///
  /// In vi, this message translates to:
  /// **'cả: {list}'**
  String badListSpellings(String list);

  /// No description provided for @badEntryBad.
  ///
  /// In vi, this message translates to:
  /// **'Từ không hợp lệ: chỉ dùng chữ và số, tối đa 5 tiếng.'**
  String get badEntryBad;

  /// No description provided for @badEntryTwice.
  ///
  /// In vi, this message translates to:
  /// **'Từ này đã có trong danh sách.'**
  String get badEntryTwice;

  /// No description provided for @badListEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách từ cấm đang tắt hết. Bật ít nhất một từ rồi quét lại.'**
  String get badListEmpty;

  /// No description provided for @capShown.
  ///
  /// In vi, this message translates to:
  /// **'hiện: {text}'**
  String capShown(String text);

  /// No description provided for @layoutFlip.
  ///
  /// In vi, this message translates to:
  /// **'Lật ngang'**
  String get layoutFlip;

  /// No description provided for @layoutMenu.
  ///
  /// In vi, this message translates to:
  /// **'Bố cục nhiều vùng…'**
  String get layoutMenu;

  /// No description provided for @layoutLabel.
  ///
  /// In vi, this message translates to:
  /// **'Bố cục'**
  String get layoutLabel;

  /// No description provided for @layoutOpen.
  ///
  /// In vi, this message translates to:
  /// **'Nhiều vùng…'**
  String get layoutOpen;

  /// No description provided for @layoutCount.
  ///
  /// In vi, this message translates to:
  /// **'{n} vùng'**
  String layoutCount(String n);

  /// No description provided for @layoutTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bố cục nhiều vùng'**
  String get layoutTitle;

  /// No description provided for @layoutSource.
  ///
  /// In vi, this message translates to:
  /// **'Khung nguồn'**
  String get layoutSource;

  /// No description provided for @layoutSourceHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo chỗ trống để khoanh vùng · kéo vùng để dời · kéo mép để đổi cỡ'**
  String get layoutSourceHint;

  /// No description provided for @layoutCanvas.
  ///
  /// In vi, this message translates to:
  /// **'Khung {aspect}'**
  String layoutCanvas(String aspect);

  /// No description provided for @layoutCanvasHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo để đặt chỗ · kéo góc để phóng · Alt tắt hút'**
  String get layoutCanvasHint;

  /// No description provided for @layoutTemplates.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu bố cục'**
  String get layoutTemplates;

  /// No description provided for @layoutSplit11.
  ///
  /// In vi, this message translates to:
  /// **'Trên–dưới đều'**
  String get layoutSplit11;

  /// No description provided for @layoutSplit12.
  ///
  /// In vi, this message translates to:
  /// **'Trên nhỏ, dưới lớn'**
  String get layoutSplit12;

  /// No description provided for @layoutSideBySide.
  ///
  /// In vi, this message translates to:
  /// **'Hai người cạnh nhau'**
  String get layoutSideBySide;

  /// No description provided for @layoutPip.
  ///
  /// In vi, this message translates to:
  /// **'Khung nhỏ góc'**
  String get layoutPip;

  /// No description provided for @layoutWhole.
  ///
  /// In vi, this message translates to:
  /// **'Toàn khung'**
  String get layoutWhole;

  /// No description provided for @layoutRegions.
  ///
  /// In vi, this message translates to:
  /// **'Các vùng'**
  String get layoutRegions;

  /// No description provided for @layoutRegionN.
  ///
  /// In vi, this message translates to:
  /// **'Vùng {n}'**
  String layoutRegionN(int n);

  /// No description provided for @layoutEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có vùng. Kéo trên khung nguồn để khoanh, hoặc chọn một mẫu.'**
  String get layoutEmpty;

  /// No description provided for @layoutDraw.
  ///
  /// In vi, this message translates to:
  /// **'Vẽ vùng'**
  String get layoutDraw;

  /// No description provided for @layoutDrawHint.
  ///
  /// In vi, this message translates to:
  /// **'Vẽ được cả lên trên vùng đã có (R)'**
  String get layoutDrawHint;

  /// No description provided for @layoutFull.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 5 vùng mỗi clip'**
  String get layoutFull;

  /// No description provided for @layoutSwap.
  ///
  /// In vi, this message translates to:
  /// **'Đổi chỗ 2 vùng trên'**
  String get layoutSwap;

  /// No description provided for @layoutRename.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên'**
  String get layoutRename;

  /// No description provided for @layoutUp.
  ///
  /// In vi, this message translates to:
  /// **'Đưa lên trên'**
  String get layoutUp;

  /// No description provided for @layoutDown.
  ///
  /// In vi, this message translates to:
  /// **'Đưa xuống dưới'**
  String get layoutDown;

  /// No description provided for @layoutShow.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vùng'**
  String get layoutShow;

  /// No description provided for @layoutHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn vùng'**
  String get layoutHide;

  /// No description provided for @layoutRegionPart.
  ///
  /// In vi, this message translates to:
  /// **'Phần lấy từ khung nguồn (px)'**
  String get layoutRegionPart;

  /// No description provided for @layoutLayerPart.
  ///
  /// In vi, this message translates to:
  /// **'Vị trí trên khung mới'**
  String get layoutLayerPart;

  /// No description provided for @layoutRatioSlot.
  ///
  /// In vi, this message translates to:
  /// **'Theo ô'**
  String get layoutRatioSlot;

  /// No description provided for @layoutRadius.
  ///
  /// In vi, this message translates to:
  /// **'Bo góc'**
  String get layoutRadius;

  /// No description provided for @layoutBorder.
  ///
  /// In vi, this message translates to:
  /// **'Viền'**
  String get layoutBorder;

  /// No description provided for @layoutPresets.
  ///
  /// In vi, this message translates to:
  /// **'Bố cục đã lưu'**
  String get layoutPresets;

  /// No description provided for @layoutAllCreators.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get layoutAllCreators;

  /// No description provided for @layoutNoPresets.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có bố cục nào được lưu.'**
  String get layoutNoPresets;

  /// No description provided for @layoutPresetSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu bố cục này'**
  String get layoutPresetSave;

  /// No description provided for @layoutPresetName.
  ///
  /// In vi, this message translates to:
  /// **'Tên bố cục'**
  String get layoutPresetName;

  /// No description provided for @layoutPresetSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu “{name}”'**
  String layoutPresetSaved(String name);

  /// No description provided for @layoutPresetUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật từ clip này'**
  String get layoutPresetUpdate;

  /// No description provided for @layoutNameTaken.
  ///
  /// In vi, this message translates to:
  /// **'Creator này đã có bố cục trùng tên.'**
  String get layoutNameTaken;

  /// No description provided for @layoutDeleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bố cục “{name}”?'**
  String layoutDeleteTitle(String name);

  /// No description provided for @layoutDeleteBody.
  ///
  /// In vi, this message translates to:
  /// **'Clip đã dùng bố cục này không đổi.'**
  String get layoutDeleteBody;

  /// No description provided for @layoutMayShift.
  ///
  /// In vi, this message translates to:
  /// **'Video này khác tỉ lệ với video gốc của bố cục, các vùng có thể lệch. Kiểm tra lại nhé.'**
  String get layoutMayShift;

  /// No description provided for @layoutAspectTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bố cục này dành cho khung {aspect}'**
  String layoutAspectTitle(String aspect);

  /// No description provided for @layoutAspectBody.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang là khung {aspect}. Đổi khung cả dự án, hay giữ nguyên và áp theo tỉ lệ hiện tại?'**
  String layoutAspectBody(String aspect);

  /// No description provided for @layoutAspectKeep.
  ///
  /// In vi, this message translates to:
  /// **'Giữ khung hiện tại'**
  String get layoutAspectKeep;

  /// No description provided for @layoutAspectChange.
  ///
  /// In vi, this message translates to:
  /// **'Đổi sang {aspect}'**
  String layoutAspectChange(String aspect);

  /// No description provided for @layoutOthers.
  ///
  /// In vi, this message translates to:
  /// **'Áp cho clip khác'**
  String get layoutOthers;

  /// No description provided for @layoutCopySelected.
  ///
  /// In vi, this message translates to:
  /// **'{n} clip đang chọn'**
  String layoutCopySelected(String n);

  /// No description provided for @layoutCopyMain.
  ///
  /// In vi, this message translates to:
  /// **'Mọi clip trên track chính'**
  String get layoutCopyMain;

  /// No description provided for @layoutCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã áp cho {n} clip · bỏ qua {skipped} clip không có hình'**
  String layoutCopied(String n, String skipped);

  /// No description provided for @layoutClear.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ bố cục, hiện toàn khung'**
  String get layoutClear;

  /// No description provided for @layoutNeedClip.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một clip có hình trước.'**
  String get layoutNeedClip;

  /// No description provided for @layoutReplaceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thay vị trí và phần đã cắt của clip?'**
  String get layoutReplaceTitle;

  /// No description provided for @layoutReplaceBody.
  ///
  /// In vi, this message translates to:
  /// **'Bố cục nhiều vùng dùng thay cho vị trí, cỡ, xoay, lật và cắt khung hiện tại. Phần đã cắt thành vùng đầu tiên. Hoàn tác được.'**
  String get layoutReplaceBody;

  /// No description provided for @layoutReplaceOk.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get layoutReplaceOk;

  /// No description provided for @tabSpeed.
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ'**
  String get tabSpeed;

  /// No description provided for @menuSpeed.
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ…'**
  String get menuSpeed;

  /// No description provided for @speedRange.
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ từ 0,1x đến 100x'**
  String get speedRange;

  /// No description provided for @speedLimited.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa {speed}x để clip còn ≥ 0,1 giây'**
  String speedLimited(String speed);

  /// No description provided for @speedSlower.
  ///
  /// In vi, this message translates to:
  /// **'Chậm hơn'**
  String get speedSlower;

  /// No description provided for @speedFaster.
  ///
  /// In vi, this message translates to:
  /// **'Nhanh hơn'**
  String get speedFaster;

  /// No description provided for @speedKeepPitch.
  ///
  /// In vi, this message translates to:
  /// **'Giữ cao độ giọng'**
  String get speedKeepPitch;

  /// No description provided for @speedDistorts.
  ///
  /// In vi, this message translates to:
  /// **'Ngoài 0,5x–2x âm thanh có thể méo'**
  String get speedDistorts;

  /// No description provided for @speedRepeats.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn {fps} fps: chạy chậm sẽ lặp khung hình'**
  String speedRepeats(String fps);

  /// No description provided for @speedFit.
  ///
  /// In vi, this message translates to:
  /// **'Vừa với thời lượng'**
  String get speedFit;

  /// No description provided for @speedFitRange.
  ///
  /// In vi, this message translates to:
  /// **'Clip này đặt được từ {from} đến {to}'**
  String speedFitRange(String from, String to);

  /// No description provided for @speedApply.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng'**
  String get speedApply;

  /// No description provided for @speedLasts.
  ///
  /// In vi, this message translates to:
  /// **'Dài {from} s → {to} s'**
  String speedLasts(String from, String to);

  /// No description provided for @speedLastsSame.
  ///
  /// In vi, this message translates to:
  /// **'Dài {from} s'**
  String speedLastsSame(String from);

  /// No description provided for @speedMoved.
  ///
  /// In vi, this message translates to:
  /// **'Clip dài ra nên đã chuyển sang {track}'**
  String speedMoved(String track);

  /// No description provided for @speedNeedClip.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một clip video hoặc âm thanh để đổi tốc độ'**
  String get speedNeedClip;

  /// No description provided for @fadeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Fade'**
  String get fadeTitle;

  /// No description provided for @fadeIn.
  ///
  /// In vi, this message translates to:
  /// **'Fade vào'**
  String get fadeIn;

  /// No description provided for @fadeOut.
  ///
  /// In vi, this message translates to:
  /// **'Fade ra'**
  String get fadeOut;

  /// No description provided for @fadeInChip.
  ///
  /// In vi, this message translates to:
  /// **'Vào {s} s'**
  String fadeInChip(String s);

  /// No description provided for @fadeOutChip.
  ///
  /// In vi, this message translates to:
  /// **'Ra {s} s'**
  String fadeOutChip(String s);

  /// No description provided for @fadeInLimited.
  ///
  /// In vi, this message translates to:
  /// **'Đã giới hạn fade vào còn {s} giây'**
  String fadeInLimited(String s);

  /// No description provided for @fadeOutLimited.
  ///
  /// In vi, this message translates to:
  /// **'Đã giới hạn fade ra còn {s} giây'**
  String fadeOutLimited(String s);

  /// No description provided for @fadeRunning.
  ///
  /// In vi, this message translates to:
  /// **'Đang chạy {s} s vì clip ngắn'**
  String fadeRunning(String s);

  /// No description provided for @fadeMuted.
  ///
  /// In vi, this message translates to:
  /// **'Clip đang tắt tiếng'**
  String get fadeMuted;

  /// No description provided for @fadeMeet.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng về 0 ở chỗ nối hai clip'**
  String get fadeMeet;

  /// No description provided for @fadePastEnd.
  ///
  /// In vi, this message translates to:
  /// **'Fade ra nằm sau cuối video nên không nghe thấy'**
  String get fadePastEnd;

  /// No description provided for @fadeMatchEnd.
  ///
  /// In vi, this message translates to:
  /// **'Khớp cuối video'**
  String get fadeMatchEnd;

  /// No description provided for @fadeDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt fade cho {n} clip'**
  String fadeDone(String n);

  /// No description provided for @fadeDoneSkipped.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt fade cho {n} clip · bỏ qua {skipped} clip không có tiếng'**
  String fadeDoneSkipped(String n, String skipped);

  /// No description provided for @fadeDrag.
  ///
  /// In vi, this message translates to:
  /// **'Kéo trên clip'**
  String get fadeDrag;

  /// No description provided for @fadeDragZoom.
  ///
  /// In vi, this message translates to:
  /// **'Phóng to timeline để kéo'**
  String get fadeDragZoom;

  /// No description provided for @bgTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nền canvas'**
  String get bgTitle;

  /// No description provided for @menuBackground.
  ///
  /// In vi, this message translates to:
  /// **'Nền canvas…'**
  String get menuBackground;

  /// No description provided for @bgShort.
  ///
  /// In vi, this message translates to:
  /// **'Nền'**
  String get bgShort;

  /// No description provided for @bgChange.
  ///
  /// In vi, this message translates to:
  /// **'Đổi…'**
  String get bgChange;

  /// No description provided for @bgScopeClip.
  ///
  /// In vi, this message translates to:
  /// **'Clip này'**
  String get bgScopeClip;

  /// No description provided for @bgScopeClips.
  ///
  /// In vi, this message translates to:
  /// **'{n} clip'**
  String bgScopeClips(String n);

  /// No description provided for @bgScopeProject.
  ///
  /// In vi, this message translates to:
  /// **'Cả dự án'**
  String get bgScopeProject;

  /// No description provided for @bgApplyTo.
  ///
  /// In vi, this message translates to:
  /// **'Áp cho'**
  String get bgApplyTo;

  /// No description provided for @bgColor.
  ///
  /// In vi, this message translates to:
  /// **'Màu'**
  String get bgColor;

  /// No description provided for @bgBlur.
  ///
  /// In vi, this message translates to:
  /// **'Mờ'**
  String get bgBlur;

  /// No description provided for @bgImage.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh'**
  String get bgImage;

  /// No description provided for @bgHex.
  ///
  /// In vi, this message translates to:
  /// **'Mã màu'**
  String get bgHex;

  /// No description provided for @bgHexBad.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã dạng #RRGGBB'**
  String get bgHexBad;

  /// No description provided for @bgBlurAmount.
  ///
  /// In vi, this message translates to:
  /// **'Độ mờ'**
  String get bgBlurAmount;

  /// No description provided for @bgBlurHint.
  ///
  /// In vi, this message translates to:
  /// **'Lấy từ toàn khung hình gốc của clip.'**
  String get bgBlurHint;

  /// No description provided for @bgBlurNoClip.
  ///
  /// In vi, this message translates to:
  /// **'Thêm clip vào track chính để thấy nền mờ'**
  String get bgBlurNoClip;

  /// No description provided for @bgUsesProject.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng nền dự án'**
  String get bgUsesProject;

  /// No description provided for @bgUseProject.
  ///
  /// In vi, this message translates to:
  /// **'Dùng nền dự án'**
  String get bgUseProject;

  /// No description provided for @bgEverywhere.
  ///
  /// In vi, this message translates to:
  /// **'Áp cho mọi clip'**
  String get bgEverywhere;

  /// No description provided for @bgEverywhereDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã áp nền cho mọi clip'**
  String get bgEverywhereDone;

  /// No description provided for @bgOwnCount.
  ///
  /// In vi, this message translates to:
  /// **'Đang có {n} clip dùng nền riêng'**
  String bgOwnCount(String n);

  /// No description provided for @bgOwn.
  ///
  /// In vi, this message translates to:
  /// **'Riêng: {what}'**
  String bgOwn(String what);

  /// No description provided for @bgOfProject.
  ///
  /// In vi, this message translates to:
  /// **'Nền dự án: {what}'**
  String bgOfProject(String what);

  /// No description provided for @bgBlurOf.
  ///
  /// In vi, this message translates to:
  /// **'Mờ {px} px'**
  String bgBlurOf(String px);

  /// No description provided for @bgCovered.
  ///
  /// In vi, this message translates to:
  /// **'Clip này lấp kín khung nên chưa thấy nền.'**
  String get bgCovered;

  /// No description provided for @bgPick.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh nền'**
  String get bgPick;

  /// No description provided for @bgFromPool.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh trong dự án'**
  String get bgFromPool;

  /// No description provided for @bgImport.
  ///
  /// In vi, this message translates to:
  /// **'Nhập ảnh…'**
  String get bgImport;

  /// No description provided for @bgMissing.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy ảnh nền'**
  String get bgMissing;

  /// No description provided for @bgPresetMissing.
  ///
  /// In vi, this message translates to:
  /// **'Preset thiếu ảnh nền: {name}. Đang dùng nền đen.'**
  String bgPresetMissing(String name);

  /// No description provided for @errNoSpeed.
  ///
  /// In vi, this message translates to:
  /// **'Clip này không đổi được tốc độ.'**
  String get errNoSpeed;

  /// No description provided for @errBadBackground.
  ///
  /// In vi, this message translates to:
  /// **'Nền không hợp lệ.'**
  String get errBadBackground;

  /// No description provided for @errMediaNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy tệp trong dự án.'**
  String get errMediaNotFound;

  /// No description provided for @roleMusic.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc'**
  String get roleMusic;

  /// No description provided for @roleVoice.
  ///
  /// In vi, this message translates to:
  /// **'Giọng'**
  String get roleVoice;

  /// No description provided for @roleOther.
  ///
  /// In vi, this message translates to:
  /// **'Khác'**
  String get roleOther;

  /// No description provided for @roleTooltip.
  ///
  /// In vi, this message translates to:
  /// **'Vai trò âm thanh'**
  String get roleTooltip;

  /// No description provided for @roleNote.
  ///
  /// In vi, this message translates to:
  /// **'Quét từ tục và phụ đề tự động bỏ qua clip Nhạc.'**
  String get roleNote;

  /// No description provided for @musicPanelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc'**
  String get musicPanelTitle;

  /// No description provided for @musicImport.
  ///
  /// In vi, this message translates to:
  /// **'Nhập nhạc'**
  String get musicImport;

  /// No description provided for @musicImporting.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhập {done}/{total}'**
  String musicImporting(String done, String total);

  /// No description provided for @musicSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm bài nhạc'**
  String get musicSearchHint;

  /// No description provided for @musicEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có nhạc. Nhập tệp hoặc trích từ một video.'**
  String get musicEmpty;

  /// No description provided for @musicExtract.
  ///
  /// In vi, this message translates to:
  /// **'Trích từ clip'**
  String get musicExtract;

  /// No description provided for @musicNoMatch.
  ///
  /// In vi, this message translates to:
  /// **'Không có bài nào tên “{query}”'**
  String musicNoMatch(String query);

  /// No description provided for @musicNoneHere.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có bài nào ở mục này.'**
  String get musicNoneHere;

  /// No description provided for @musicClearSearch.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tìm'**
  String get musicClearSearch;

  /// No description provided for @musicRecent.
  ///
  /// In vi, this message translates to:
  /// **'Gần đây'**
  String get musicRecent;

  /// No description provided for @musicFavorites.
  ///
  /// In vi, this message translates to:
  /// **'Yêu thích'**
  String get musicFavorites;

  /// No description provided for @musicAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get musicAll;

  /// No description provided for @musicPlay.
  ///
  /// In vi, this message translates to:
  /// **'Nghe thử'**
  String get musicPlay;

  /// No description provided for @musicStop.
  ///
  /// In vi, this message translates to:
  /// **'Dừng nghe'**
  String get musicStop;

  /// No description provided for @musicPick.
  ///
  /// In vi, this message translates to:
  /// **'Chọn bài'**
  String get musicPick;

  /// No description provided for @musicMore.
  ///
  /// In vi, this message translates to:
  /// **'Thao tác khác'**
  String get musicMore;

  /// No description provided for @musicFavorite.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào yêu thích'**
  String get musicFavorite;

  /// No description provided for @musicUnfavorite.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ khỏi yêu thích'**
  String get musicUnfavorite;

  /// No description provided for @musicRename.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên…'**
  String get musicRename;

  /// No description provided for @musicRenameTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên bài'**
  String get musicRenameTitle;

  /// No description provided for @musicDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá khỏi Nhạc của tôi…'**
  String get musicDelete;

  /// No description provided for @musicDeleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá “{name}”?'**
  String musicDeleteTitle(String name);

  /// No description provided for @musicDeleteBody.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang dùng bài này vẫn phát và xuất được.'**
  String get musicDeleteBody;

  /// No description provided for @musicAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm tại playhead'**
  String get musicAdd;

  /// No description provided for @musicAddMany.
  ///
  /// In vi, this message translates to:
  /// **'Thêm {count} bài nối tiếp'**
  String musicAddMany(String count);

  /// No description provided for @musicReplaceNow.
  ///
  /// In vi, this message translates to:
  /// **'Thay bằng bài này'**
  String get musicReplaceNow;

  /// No description provided for @musicReplaceFor.
  ///
  /// In vi, this message translates to:
  /// **'Chọn bài thay cho “{name}”'**
  String musicReplaceFor(String name);

  /// No description provided for @musicAdded.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {count} bài'**
  String musicAdded(String count);

  /// No description provided for @musicAddedSkipped.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {count} bài, bỏ qua {skipped} bài vì đã hết video'**
  String musicAddedSkipped(String count, String skipped);

  /// No description provided for @musicIsBanned.
  ///
  /// In vi, this message translates to:
  /// **'“{name}” đang bị cấm dùng. Chưa thêm vào dự án.'**
  String musicIsBanned(String name);

  /// No description provided for @musicImportBanned.
  ///
  /// In vi, this message translates to:
  /// **'“{name}” đang bị cấm dùng. Chưa nhập.'**
  String musicImportBanned(String name);

  /// No description provided for @musicImported.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập {count} bài'**
  String musicImported(String count);

  /// No description provided for @musicExisting.
  ///
  /// In vi, this message translates to:
  /// **'{count} bài đã có sẵn'**
  String musicExisting(String count);

  /// No description provided for @musicFileFailed.
  ///
  /// In vi, this message translates to:
  /// **'{name}: {reason}'**
  String musicFileFailed(String name, String reason);

  /// No description provided for @musicDrm.
  ///
  /// In vi, this message translates to:
  /// **'Tệp được bảo vệ, không dùng được'**
  String get musicDrm;

  /// No description provided for @musicNoSound.
  ///
  /// In vi, this message translates to:
  /// **'Tệp không có tiếng'**
  String get musicNoSound;

  /// No description provided for @musicVideoFile.
  ///
  /// In vi, this message translates to:
  /// **'Đây là video. Dùng nút Trích từ clip.'**
  String get musicVideoFile;

  /// No description provided for @musicCopyright.
  ///
  /// In vi, this message translates to:
  /// **'Trích xuất nhạc từ video không làm bạn có quyền sử dụng bản nhạc đó. Chỉ dùng nhạc bạn có quyền sử dụng.'**
  String get musicCopyright;

  /// No description provided for @musicGroup.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc nền'**
  String get musicGroup;

  /// No description provided for @musicLevels.
  ///
  /// In vi, this message translates to:
  /// **'Mức nhanh'**
  String get musicLevels;

  /// No description provided for @levelMusicOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ có nhạc {percent}%'**
  String levelMusicOnly(String percent);

  /// No description provided for @levelNoSpeech.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh không lời {percent}%'**
  String levelNoSpeech(String percent);

  /// No description provided for @levelUnderVoice.
  ///
  /// In vi, this message translates to:
  /// **'Dưới lời nói {percent}%'**
  String levelUnderVoice(String percent);

  /// No description provided for @levelKeepOriginal.
  ///
  /// In vi, this message translates to:
  /// **'Giữ tiếng gốc {percent}%'**
  String levelKeepOriginal(String percent);

  /// No description provided for @musicLevelsNote.
  ///
  /// In vi, this message translates to:
  /// **'Nhiều mức trong một bài: cắt clip nhạc rồi đặt từng phần.'**
  String get musicLevelsNote;

  /// No description provided for @musicVoiceHint.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn có lời nói? Chọn Dưới lời nói 20%.'**
  String get musicVoiceHint;

  /// No description provided for @musicFit.
  ///
  /// In vi, this message translates to:
  /// **'Khớp cuối video'**
  String get musicFit;

  /// No description provided for @musicReplace.
  ///
  /// In vi, this message translates to:
  /// **'Thay bài…'**
  String get musicReplace;

  /// No description provided for @musicScenes.
  ///
  /// In vi, this message translates to:
  /// **'Âm lượng theo cảnh…'**
  String get musicScenes;

  /// No description provided for @musicLonger.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc dài hơn video {seconds} giây'**
  String musicLonger(String seconds);

  /// No description provided for @musicShorter.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc hết trước video {seconds} giây'**
  String musicShorter(String seconds);

  /// No description provided for @musicFitShort.
  ///
  /// In vi, this message translates to:
  /// **'Đã kéo hết bài, còn thiếu {seconds} giây'**
  String musicFitShort(String seconds);

  /// No description provided for @musicChipLonger.
  ///
  /// In vi, this message translates to:
  /// **'dài hơn {seconds} s'**
  String musicChipLonger(String seconds);

  /// No description provided for @musicChipBanned.
  ///
  /// In vi, this message translates to:
  /// **'Bị cấm'**
  String get musicChipBanned;

  /// No description provided for @musicClipBanned.
  ///
  /// In vi, this message translates to:
  /// **'Bài này đang bị cấm dùng. Thay bài khác trước khi xuất.'**
  String get musicClipBanned;

  /// No description provided for @extractTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trích nhạc từ clip'**
  String get extractTitle;

  /// No description provided for @extractIntro.
  ///
  /// In vi, this message translates to:
  /// **'Lấy phần âm thanh của video làm một bài trong Nhạc của tôi'**
  String get extractIntro;

  /// No description provided for @extractSource.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn'**
  String get extractSource;

  /// No description provided for @extractFromProject.
  ///
  /// In vi, this message translates to:
  /// **'Clip trong dự án'**
  String get extractFromProject;

  /// No description provided for @extractOtherFile.
  ///
  /// In vi, this message translates to:
  /// **'Tệp video khác…'**
  String get extractOtherFile;

  /// No description provided for @extractPickSource.
  ///
  /// In vi, this message translates to:
  /// **'Chọn clip trong dự án hoặc một tệp video.'**
  String get extractPickSource;

  /// No description provided for @extractNoClips.
  ///
  /// In vi, this message translates to:
  /// **'Dự án chưa có clip nào có âm thanh.'**
  String get extractNoClips;

  /// No description provided for @extractWholeFile.
  ///
  /// In vi, this message translates to:
  /// **'cả tệp'**
  String get extractWholeFile;

  /// No description provided for @extractIn.
  ///
  /// In vi, this message translates to:
  /// **'Điểm vào'**
  String get extractIn;

  /// No description provided for @extractOut.
  ///
  /// In vi, this message translates to:
  /// **'Điểm ra'**
  String get extractOut;

  /// No description provided for @extractSetIn.
  ///
  /// In vi, this message translates to:
  /// **'Đặt I'**
  String get extractSetIn;

  /// No description provided for @extractSetOut.
  ///
  /// In vi, this message translates to:
  /// **'Đặt O'**
  String get extractSetOut;

  /// No description provided for @extractBadTime.
  ///
  /// In vi, this message translates to:
  /// **'Nhập dạng phút:giây.mili giây, ví dụ 01:05.000'**
  String get extractBadTime;

  /// No description provided for @extractLength.
  ///
  /// In vi, this message translates to:
  /// **'Dài {seconds} s'**
  String extractLength(String seconds);

  /// No description provided for @extractTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn trích tối thiểu 1 giây'**
  String get extractTooShort;

  /// No description provided for @extractTooLong.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn trích tối đa 60 phút'**
  String get extractTooLong;

  /// No description provided for @extractListen.
  ///
  /// In vi, this message translates to:
  /// **'Nghe đoạn'**
  String get extractListen;

  /// No description provided for @extractListenEnd.
  ///
  /// In vi, this message translates to:
  /// **'3 s cuối'**
  String get extractListenEnd;

  /// No description provided for @extractFadeIn.
  ///
  /// In vi, this message translates to:
  /// **'Fade vào {ms} ms'**
  String extractFadeIn(String ms);

  /// No description provided for @extractFadeOut.
  ///
  /// In vi, this message translates to:
  /// **'Fade ra {ms} ms'**
  String extractFadeOut(String ms);

  /// No description provided for @extractName.
  ///
  /// In vi, this message translates to:
  /// **'Tên bài'**
  String get extractName;

  /// No description provided for @extractNote.
  ///
  /// In vi, this message translates to:
  /// **'Trích âm gốc ở tốc độ 1x, không gồm vùng tắt tiếng hay xử lý của dự án. Bài được lưu riêng, xoá video gốc không mất bài.'**
  String get extractNote;

  /// No description provided for @extractHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo trên sóng âm để chọn đoạn. Ctrl + cuộn để phóng.'**
  String get extractHint;

  /// No description provided for @extractHintTouch.
  ///
  /// In vi, this message translates to:
  /// **'Kéo hai cờ để chọn đoạn, kéo chỗ khác để cuộn.'**
  String get extractHintTouch;

  /// No description provided for @extractZoomIn.
  ///
  /// In vi, this message translates to:
  /// **'Phóng to'**
  String get extractZoomIn;

  /// No description provided for @extractZoomOut.
  ///
  /// In vi, this message translates to:
  /// **'Thu nhỏ'**
  String get extractZoomOut;

  /// No description provided for @extractZoomFit.
  ///
  /// In vi, this message translates to:
  /// **'Vừa'**
  String get extractZoomFit;

  /// No description provided for @extractHideNotice.
  ///
  /// In vi, this message translates to:
  /// **'Không hiện lại'**
  String get extractHideNotice;

  /// No description provided for @extractSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu vào Nhạc của tôi'**
  String get extractSave;

  /// No description provided for @extractSaveProject.
  ///
  /// In vi, this message translates to:
  /// **'Lưu & thêm vào dự án'**
  String get extractSaveProject;

  /// No description provided for @extractSaveReplace.
  ///
  /// In vi, this message translates to:
  /// **'Lưu & dùng làm nhạc thay thế'**
  String get extractSaveReplace;

  /// No description provided for @extractRunning.
  ///
  /// In vi, this message translates to:
  /// **'Đang trích… {percent}%'**
  String extractRunning(String percent);

  /// No description provided for @extractRunningEta.
  ///
  /// In vi, this message translates to:
  /// **'Đang trích… {percent}% · còn khoảng {seconds} giây'**
  String extractRunningEta(String percent, String seconds);

  /// No description provided for @extractUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Cần cập nhật app để trích nhạc'**
  String get extractUpdate;

  /// No description provided for @extractNoAudio.
  ///
  /// In vi, this message translates to:
  /// **'Video này không có âm thanh. Hãy chọn nguồn khác.'**
  String get extractNoAudio;

  /// No description provided for @extractDisk.
  ///
  /// In vi, this message translates to:
  /// **'Hết dung lượng nên đã dừng. Không tạo bài hỏng.'**
  String get extractDisk;

  /// No description provided for @extractFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không trích được: {reason}'**
  String extractFailed(String reason);

  /// No description provided for @extractSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu “{name}”'**
  String extractSaved(String name);

  /// No description provided for @extractSourceName.
  ///
  /// In vi, this message translates to:
  /// **'Trích từ clip: {name}'**
  String extractSourceName(String name);

  /// No description provided for @musicTabMine.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc của tôi'**
  String get musicTabMine;

  /// No description provided for @musicTabLog.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký & cấm'**
  String get musicTabLog;

  /// No description provided for @musicFilterFiles.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tệp'**
  String get musicFilterFiles;

  /// No description provided for @musicFilterClips.
  ///
  /// In vi, this message translates to:
  /// **'Trích từ clip'**
  String get musicFilterClips;

  /// No description provided for @musicSort.
  ///
  /// In vi, this message translates to:
  /// **'Sắp xếp'**
  String get musicSort;

  /// No description provided for @musicSortAdded.
  ///
  /// In vi, this message translates to:
  /// **'Mới thêm'**
  String get musicSortAdded;

  /// No description provided for @musicSortTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tên'**
  String get musicSortTitle;

  /// No description provided for @musicSortDuration.
  ///
  /// In vi, this message translates to:
  /// **'Thời lượng'**
  String get musicSortDuration;

  /// No description provided for @musicTotal.
  ///
  /// In vi, this message translates to:
  /// **'{count} bài · {size}'**
  String musicTotal(String count, String size);

  /// No description provided for @musicTotalKept.
  ///
  /// In vi, this message translates to:
  /// **'{size} đang được dự án giữ lại'**
  String musicTotalKept(String size);

  /// No description provided for @musicLicense.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú giấy phép…'**
  String get musicLicense;

  /// No description provided for @musicLicenseTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú giấy phép'**
  String get musicLicenseTitle;

  /// No description provided for @musicLicenseHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: đã mua, được dùng kiếm tiền'**
  String get musicLicenseHint;

  /// No description provided for @musicSource.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn và đường dẫn…'**
  String get musicSource;

  /// No description provided for @musicSourceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn của bài'**
  String get musicSourceTitle;

  /// No description provided for @musicSourceName.
  ///
  /// In vi, this message translates to:
  /// **'Tên nguồn'**
  String get musicSourceName;

  /// No description provided for @musicSourceUrl.
  ///
  /// In vi, this message translates to:
  /// **'Đường dẫn trang bài'**
  String get musicSourceUrl;

  /// No description provided for @mlogTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc bị cấm & nhật ký nguồn'**
  String get mlogTitle;

  /// No description provided for @mlogTitleShort.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký & nhạc cấm'**
  String get mlogTitleShort;

  /// No description provided for @mlogShared.
  ///
  /// In vi, this message translates to:
  /// **'Dùng chung cả team'**
  String get mlogShared;

  /// No description provided for @mlogYou.
  ///
  /// In vi, this message translates to:
  /// **'Bạn: {name} · {device}'**
  String mlogYou(String name, String device);

  /// No description provided for @mlogYouUnconfirmed.
  ///
  /// In vi, this message translates to:
  /// **'Bạn: {name} (chưa xác nhận) · {device}'**
  String mlogYouUnconfirmed(String name, String device);

  /// No description provided for @mlogNoName.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đặt tên'**
  String get mlogNoName;

  /// No description provided for @mlogImport.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tệp…'**
  String get mlogImport;

  /// No description provided for @mlogExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất tệp…'**
  String get mlogExport;

  /// No description provided for @mlogLastImport.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tệp gần nhất: {time} (từ tệp của {name}). Dữ liệu có thể cũ, hãy nhập tệp mới nhất trước khi đăng video.'**
  String mlogLastImport(String time, String name);

  /// No description provided for @mlogLastImportShort.
  ///
  /// In vi, this message translates to:
  /// **'Nhập gần nhất {time}'**
  String mlogLastImportShort(String time);

  /// No description provided for @mlogNeverImported.
  ///
  /// In vi, this message translates to:
  /// **'Chưa nhập tệp nào của team.'**
  String get mlogNeverImported;

  /// No description provided for @mlogSearch.
  ///
  /// In vi, this message translates to:
  /// **'Tìm tên bài, nghệ sĩ, nguồn'**
  String get mlogSearch;

  /// No description provided for @mlogAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả {count}'**
  String mlogAll(String count);

  /// No description provided for @mlogFilter.
  ///
  /// In vi, this message translates to:
  /// **'{status} {count}'**
  String mlogFilter(String status, String count);

  /// No description provided for @mlogBanned.
  ///
  /// In vi, this message translates to:
  /// **'Cấm'**
  String get mlogBanned;

  /// No description provided for @mlogUnbanned.
  ///
  /// In vi, this message translates to:
  /// **'Đã gỡ cấm'**
  String get mlogUnbanned;

  /// No description provided for @mlogNormal.
  ///
  /// In vi, this message translates to:
  /// **'Bình thường'**
  String get mlogNormal;

  /// No description provided for @mlogColStatus.
  ///
  /// In vi, this message translates to:
  /// **'Trạng thái'**
  String get mlogColStatus;

  /// No description provided for @mlogColSong.
  ///
  /// In vi, this message translates to:
  /// **'Bài · nghệ sĩ'**
  String get mlogColSong;

  /// No description provided for @mlogColSource.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn'**
  String get mlogColSource;

  /// No description provided for @mlogColChange.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi gần nhất'**
  String get mlogColChange;

  /// No description provided for @mlogColHere.
  ///
  /// In vi, this message translates to:
  /// **'Trên máy'**
  String get mlogColHere;

  /// No description provided for @mlogHasFile.
  ///
  /// In vi, this message translates to:
  /// **'có tệp'**
  String get mlogHasFile;

  /// No description provided for @mlogNoMatch.
  ///
  /// In vi, this message translates to:
  /// **'Không có bài khớp'**
  String get mlogNoMatch;

  /// No description provided for @mlogOpenFull.
  ///
  /// In vi, this message translates to:
  /// **'Mở đầy đủ'**
  String get mlogOpenFull;

  /// No description provided for @mlogClaim.
  ///
  /// In vi, this message translates to:
  /// **'Khiếu nại'**
  String get mlogClaim;

  /// No description provided for @mlogNote.
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú'**
  String get mlogNote;

  /// No description provided for @mlogDownloaded.
  ///
  /// In vi, this message translates to:
  /// **'Ngày tải'**
  String get mlogDownloaded;

  /// No description provided for @mlogHere.
  ///
  /// In vi, this message translates to:
  /// **'Trên máy này'**
  String get mlogHere;

  /// No description provided for @mlogFileHere.
  ///
  /// In vi, this message translates to:
  /// **'Có tệp'**
  String get mlogFileHere;

  /// No description provided for @mlogFileGone.
  ///
  /// In vi, this message translates to:
  /// **'Không có tệp'**
  String get mlogFileGone;

  /// No description provided for @mlogProjects.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang dùng'**
  String get mlogProjects;

  /// No description provided for @mlogNone.
  ///
  /// In vi, this message translates to:
  /// **'Không có'**
  String get mlogNone;

  /// No description provided for @mlogBan.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu bị khiếu nại…'**
  String get mlogBan;

  /// No description provided for @mlogUnban.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ cấm…'**
  String get mlogUnban;

  /// No description provided for @mlogEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa nguồn, ghi chú…'**
  String get mlogEdit;

  /// No description provided for @mlogOpenLog.
  ///
  /// In vi, this message translates to:
  /// **'Mở nhật ký & nhạc cấm'**
  String get mlogOpenLog;

  /// No description provided for @mlogHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử thay đổi'**
  String get mlogHistory;

  /// No description provided for @mlogHistoryNote.
  ///
  /// In vi, this message translates to:
  /// **'Giờ Việt Nam. Lịch sử chỉ thêm, không sửa, không xoá.'**
  String get mlogHistoryNote;

  /// No description provided for @mlogHistoryEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thay đổi trạng thái'**
  String get mlogHistoryEmpty;

  /// No description provided for @mlogLifted.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ cấm'**
  String get mlogLifted;

  /// No description provided for @mlogCheckClock.
  ///
  /// In vi, this message translates to:
  /// **'kiểm tra giờ'**
  String get mlogCheckClock;

  /// No description provided for @mlogTeamNote.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ cấm áp dụng cho cả team khi các máy nhập tệp.'**
  String get mlogTeamNote;

  /// No description provided for @mlogUnbanTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ cấm “{name}”?'**
  String mlogUnbanTitle(String name);

  /// No description provided for @mlogUnbanWarning.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ cấm sẽ áp dụng cho cả team khi các máy nhập file/đồng bộ. Bài này đã từng bị khiếu nại.'**
  String get mlogUnbanWarning;

  /// No description provided for @mlogLastBan.
  ///
  /// In vi, this message translates to:
  /// **'Cấm gần nhất: {who}'**
  String mlogLastBan(String who);

  /// No description provided for @mlogUnbanAction.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ cấm'**
  String get mlogUnbanAction;

  /// No description provided for @mlogBanTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu “{name}” bị khiếu nại'**
  String mlogBanTitle(String name);

  /// No description provided for @mlogPlatform.
  ///
  /// In vi, this message translates to:
  /// **'Nền tảng khiếu nại'**
  String get mlogPlatform;

  /// No description provided for @mlogBanDate.
  ///
  /// In vi, this message translates to:
  /// **'Ngày khiếu nại'**
  String get mlogBanDate;

  /// No description provided for @mlogBanWarning.
  ///
  /// In vi, this message translates to:
  /// **'Bài sẽ bị ẩn khỏi bộ chọn nhạc và tệp sẽ bị xoá khỏi Nhạc của tôi trên máy này. Dự án đang dùng vẫn giữ tệp.'**
  String get mlogBanWarning;

  /// No description provided for @mlogBanProjects.
  ///
  /// In vi, this message translates to:
  /// **'{count} dự án đang dùng sẽ hiện cảnh báo.'**
  String mlogBanProjects(String count);

  /// No description provided for @mlogBanAction.
  ///
  /// In vi, this message translates to:
  /// **'Cấm bài này'**
  String get mlogBanAction;

  /// No description provided for @mlogReason.
  ///
  /// In vi, this message translates to:
  /// **'Lý do (không bắt buộc)'**
  String get mlogReason;

  /// No description provided for @mlogYourName.
  ///
  /// In vi, this message translates to:
  /// **'Tên của bạn'**
  String get mlogYourName;

  /// No description provided for @mlogYourNameFrom.
  ///
  /// In vi, this message translates to:
  /// **'Lấy từ tài khoản máy, sửa được. Ghi vào lịch sử, cả team thấy.'**
  String get mlogYourNameFrom;

  /// No description provided for @mlogYourNameNeeded.
  ///
  /// In vi, this message translates to:
  /// **'Cần nhập tên một lần, 1–50 ký tự'**
  String get mlogYourNameNeeded;

  /// No description provided for @mlogDevice.
  ///
  /// In vi, this message translates to:
  /// **'Tên máy'**
  String get mlogDevice;

  /// No description provided for @mlogSignedBy.
  ///
  /// In vi, this message translates to:
  /// **'Ghi vào lịch sử: {who}'**
  String mlogSignedBy(String who);

  /// No description provided for @mlogIdentityTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tên của bạn và tên máy'**
  String get mlogIdentityTitle;

  /// No description provided for @mlogIdentityNote.
  ///
  /// In vi, this message translates to:
  /// **'Dùng cho các thay đổi từ nay về sau. Lịch sử đã ghi không đổi.'**
  String get mlogIdentityNote;

  /// No description provided for @mlogUnbanDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã gỡ cấm “{name}”'**
  String mlogUnbanDone(String name);

  /// No description provided for @mlogBanDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã cấm “{name}”'**
  String mlogBanDone(String name);

  /// No description provided for @mlogBlockedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bài này đang bị cấm'**
  String get mlogBlockedTitle;

  /// No description provided for @mlogBlockedBody.
  ///
  /// In vi, this message translates to:
  /// **'“{file}” trùng bài trong danh sách cấm: {song} ({claim}).'**
  String mlogBlockedBody(String file, String song, String claim);

  /// No description provided for @mlogBlockedSame.
  ///
  /// In vi, this message translates to:
  /// **'Âm thanh giống hệt bài bị cấm nên không thêm được. Muốn dùng lại thì gỡ cấm trong danh sách.'**
  String get mlogBlockedSame;

  /// No description provided for @mlogBlockedName.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ thêm khi đây là một bài khác trùng tên.'**
  String get mlogBlockedName;

  /// No description provided for @mlogShowHistory.
  ///
  /// In vi, this message translates to:
  /// **'Xem lịch sử'**
  String get mlogShowHistory;

  /// No description provided for @mlogAddAnyway.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn thêm'**
  String get mlogAddAnyway;

  /// No description provided for @mlogDoNotAdd.
  ///
  /// In vi, this message translates to:
  /// **'Không thêm'**
  String get mlogDoNotAdd;

  /// No description provided for @mlogSumTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập danh sách của team'**
  String get mlogSumTitle;

  /// No description provided for @mlogSumNothing.
  ///
  /// In vi, this message translates to:
  /// **'Không có thay đổi mới'**
  String get mlogSumNothing;

  /// No description provided for @mlogSumAdded.
  ///
  /// In vi, this message translates to:
  /// **'Bản ghi thêm mới'**
  String get mlogSumAdded;

  /// No description provided for @mlogSumUpdated.
  ///
  /// In vi, this message translates to:
  /// **'Bản ghi cập nhật'**
  String get mlogSumUpdated;

  /// No description provided for @mlogSumBanned.
  ///
  /// In vi, this message translates to:
  /// **'Bài mới bị cấm'**
  String get mlogSumBanned;

  /// No description provided for @mlogSumUnbanned.
  ///
  /// In vi, this message translates to:
  /// **'Bài được gỡ cấm'**
  String get mlogSumUnbanned;

  /// No description provided for @mlogSumConflicts.
  ///
  /// In vi, this message translates to:
  /// **'Xung đột đã xử lý'**
  String get mlogSumConflicts;

  /// No description provided for @mlogSumBad.
  ///
  /// In vi, this message translates to:
  /// **'Dòng lỗi (bỏ qua)'**
  String get mlogSumBad;

  /// No description provided for @mlogSumLines.
  ///
  /// In vi, this message translates to:
  /// **'{count} · dòng {lines}'**
  String mlogSumLines(String count, String lines);

  /// No description provided for @mlogSumOdd.
  ///
  /// In vi, this message translates to:
  /// **'{count} bản ghi có thời điểm muộn hơn giờ máy này trên 24 giờ. Kiểm tra giờ của máy kia:'**
  String mlogSumOdd(String count);

  /// No description provided for @mlogSumDone.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get mlogSumDone;

  /// No description provided for @mlogErrText.
  ///
  /// In vi, this message translates to:
  /// **'Tệp không phải văn bản UTF-8. Dữ liệu không đổi.'**
  String get mlogErrText;

  /// No description provided for @mlogErrHeader.
  ///
  /// In vi, this message translates to:
  /// **'Đây không phải tệp danh sách nhạc của Autocut. Dữ liệu không đổi.'**
  String get mlogErrHeader;

  /// No description provided for @mlogErrNewer.
  ///
  /// In vi, this message translates to:
  /// **'Tệp này của bản Autocut mới hơn. Cần cập nhật app. Dữ liệu không đổi.'**
  String get mlogErrNewer;

  /// No description provided for @mlogErrRead.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc hoặc không lưu được dữ liệu. Danh sách không đổi.'**
  String get mlogErrRead;

  /// No description provided for @mlogErrSave.
  ///
  /// In vi, this message translates to:
  /// **'Không ghi được tệp.'**
  String get mlogErrSave;

  /// No description provided for @mlogExported.
  ///
  /// In vi, this message translates to:
  /// **'Đã xuất {name}'**
  String mlogExported(String name);

  /// No description provided for @bannedInProject.
  ///
  /// In vi, this message translates to:
  /// **'Dự án dùng nhạc đã bị khiếu nại: {names}'**
  String bannedInProject(String names);

  /// No description provided for @bannedReplace.
  ///
  /// In vi, this message translates to:
  /// **'Thay nhạc'**
  String get bannedReplace;

  /// No description provided for @errNoMusic.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có clip nhạc nào để khớp.'**
  String get errNoMusic;

  /// No description provided for @errNoMainClip.
  ///
  /// In vi, this message translates to:
  /// **'Thêm video vào track chính trước.'**
  String get errNoMainClip;

  /// No description provided for @errNotAudio.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ clip âm thanh mới đặt được vai trò.'**
  String get errNotAudio;

  /// No description provided for @errMusicBanned.
  ///
  /// In vi, this message translates to:
  /// **'Bài này đang bị cấm dùng.'**
  String get errMusicBanned;

  /// No description provided for @errMusicTracks.
  ///
  /// In vi, this message translates to:
  /// **'Đã đủ 10 track âm thanh tại vị trí này.'**
  String get errMusicTracks;

  /// No description provided for @errRecordingGone.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy bản thu.'**
  String get errRecordingGone;

  /// No description provided for @voiceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thu âm'**
  String get voiceTitle;

  /// No description provided for @voiceMic.
  ///
  /// In vi, this message translates to:
  /// **'Micro'**
  String get voiceMic;

  /// No description provided for @voiceSystemMic.
  ///
  /// In vi, this message translates to:
  /// **'Theo hệ thống'**
  String get voiceSystemMic;

  /// No description provided for @voiceLevel.
  ///
  /// In vi, this message translates to:
  /// **'Mức âm thanh'**
  String get voiceLevel;

  /// No description provided for @voiceLevelOk.
  ///
  /// In vi, this message translates to:
  /// **'Mức vừa'**
  String get voiceLevelOk;

  /// No description provided for @voiceLevelHigh.
  ///
  /// In vi, this message translates to:
  /// **'Quá to'**
  String get voiceLevelHigh;

  /// No description provided for @voiceLevelTry.
  ///
  /// In vi, this message translates to:
  /// **'Nói thử để xem mức'**
  String get voiceLevelTry;

  /// No description provided for @voiceCountIn.
  ///
  /// In vi, this message translates to:
  /// **'Đếm ngược 3 giây'**
  String get voiceCountIn;

  /// No description provided for @voiceCountShort.
  ///
  /// In vi, this message translates to:
  /// **'Đếm 3 giây'**
  String get voiceCountShort;

  /// No description provided for @voiceHear.
  ///
  /// In vi, this message translates to:
  /// **'Nghe tiếng dự án (dùng tai nghe)'**
  String get voiceHear;

  /// No description provided for @voiceHearShort.
  ///
  /// In vi, this message translates to:
  /// **'Nghe tiếng dự án'**
  String get voiceHearShort;

  /// No description provided for @voiceOn.
  ///
  /// In vi, this message translates to:
  /// **'Bật'**
  String get voiceOn;

  /// No description provided for @voiceOff.
  ///
  /// In vi, this message translates to:
  /// **'Tắt'**
  String get voiceOff;

  /// No description provided for @voiceRecordAt.
  ///
  /// In vi, this message translates to:
  /// **'Thu từ playhead {time}'**
  String voiceRecordAt(String time);

  /// No description provided for @voiceRecord.
  ///
  /// In vi, this message translates to:
  /// **'Thu'**
  String get voiceRecord;

  /// No description provided for @voiceRecordAgain.
  ///
  /// In vi, this message translates to:
  /// **'Thu lần nữa'**
  String get voiceRecordAgain;

  /// No description provided for @voiceStop.
  ///
  /// In vi, this message translates to:
  /// **'Dừng'**
  String get voiceStop;

  /// No description provided for @voiceRecording.
  ///
  /// In vi, this message translates to:
  /// **'Đang thu {time}'**
  String voiceRecording(String time);

  /// No description provided for @voiceCounting.
  ///
  /// In vi, this message translates to:
  /// **'Chuẩn bị thu. Esc để huỷ.'**
  String get voiceCounting;

  /// No description provided for @voiceCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ đếm'**
  String get voiceCancel;

  /// No description provided for @voiceDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã thu “{name}” ({time})'**
  String voiceDone(String name, String time);

  /// No description provided for @voiceListen.
  ///
  /// In vi, this message translates to:
  /// **'Nghe lại'**
  String get voiceListen;

  /// No description provided for @voiceRedo.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ và thu lại'**
  String get voiceRedo;

  /// No description provided for @voiceFinish.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get voiceFinish;

  /// No description provided for @voiceClipName.
  ///
  /// In vi, this message translates to:
  /// **'Thu âm {number}'**
  String voiceClipName(String number);

  /// No description provided for @voiceBusyEditing.
  ///
  /// In vi, this message translates to:
  /// **'Đang thu. Bấm Dừng trước.'**
  String get voiceBusyEditing;

  /// No description provided for @voicePastEnd.
  ///
  /// In vi, this message translates to:
  /// **'Đã qua cuối video. Phần này sẽ không được xuất.'**
  String get voicePastEnd;

  /// No description provided for @voiceNoClips.
  ///
  /// In vi, this message translates to:
  /// **'Thêm video vào track chính để xuất được'**
  String get voiceNoClips;

  /// No description provided for @voiceDenied.
  ///
  /// In vi, this message translates to:
  /// **'Micro đang bị chặn.'**
  String get voiceDenied;

  /// No description provided for @voiceDeniedWindows.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt › Quyền riêng tư › Micro'**
  String get voiceDeniedWindows;

  /// No description provided for @voiceDeniedMac.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt hệ thống › Quyền riêng tư & Bảo mật › Micrô'**
  String get voiceDeniedMac;

  /// No description provided for @voiceDeniedIos.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt › Autocut › Micrô'**
  String get voiceDeniedIos;

  /// No description provided for @voiceDeniedOther.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt › Ứng dụng › Autocut › Quyền › Micrô'**
  String get voiceDeniedOther;

  /// No description provided for @voiceOpenSettings.
  ///
  /// In vi, this message translates to:
  /// **'Mở cài đặt'**
  String get voiceOpenSettings;

  /// No description provided for @voiceNoMic.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy micro. Cắm micro để bắt đầu.'**
  String get voiceNoMic;

  /// No description provided for @voiceMicBusy.
  ///
  /// In vi, this message translates to:
  /// **'Micro đang được ứng dụng khác sử dụng.'**
  String get voiceMicBusy;

  /// No description provided for @voiceOpenFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được micro.'**
  String get voiceOpenFailed;

  /// No description provided for @voiceUnsupported.
  ///
  /// In vi, this message translates to:
  /// **'Bản engine này chưa hỗ trợ thu âm.'**
  String get voiceUnsupported;

  /// No description provided for @voiceLowDisk.
  ///
  /// In vi, this message translates to:
  /// **'Máy còn {size} MB, thu được khoảng {minutes} phút.'**
  String voiceLowDisk(String size, String minutes);

  /// No description provided for @voiceStopDisk.
  ///
  /// In vi, this message translates to:
  /// **'Đã dừng vì máy hết dung lượng. Đã giữ phần đã thu.'**
  String get voiceStopDisk;

  /// No description provided for @voiceStopWrite.
  ///
  /// In vi, this message translates to:
  /// **'Đã dừng vì không ghi được tệp. Đã giữ phần đã thu.'**
  String get voiceStopWrite;

  /// No description provided for @voiceStopMic.
  ///
  /// In vi, this message translates to:
  /// **'Micro bị ngắt lúc {time}. Đã giữ phần đã thu.'**
  String voiceStopMic(String time);

  /// No description provided for @voiceStopInterrupted.
  ///
  /// In vi, this message translates to:
  /// **'Đã dừng thu vì app bị ngắt. Đã giữ phần đã thu.'**
  String get voiceStopInterrupted;

  /// No description provided for @voiceStopMax.
  ///
  /// In vi, this message translates to:
  /// **'Đã dừng ở 60 phút. Bấm Thu để thu tiếp.'**
  String get voiceStopMax;

  /// No description provided for @voiceBluetooth.
  ///
  /// In vi, this message translates to:
  /// **'Tai nghe Bluetooth có thể làm tiếng bị trễ hoặc kém nét. Lệch thì kéo clip cho khớp.'**
  String get voiceBluetooth;

  /// No description provided for @voiceSilent.
  ///
  /// In vi, this message translates to:
  /// **'Bản thu gần như không có tiếng. Kiểm tra micro.'**
  String get voiceSilent;

  /// No description provided for @voiceTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn thu quá ngắn nên đã bỏ.'**
  String get voiceTooShort;

  /// No description provided for @voiceLost.
  ///
  /// In vi, this message translates to:
  /// **'Đã khôi phục bản thu chưa lưu ({time}).'**
  String voiceLost(String time);

  /// No description provided for @voiceLostAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào timeline'**
  String get voiceLostAdd;

  /// No description provided for @voiceLostDrop.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ'**
  String get voiceLostDrop;

  /// No description provided for @errNoOutput.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được loa để phát.'**
  String get errNoOutput;

  /// No description provided for @errRecordingInUse.
  ///
  /// In vi, this message translates to:
  /// **'Bản thu này còn trên timeline.'**
  String get errRecordingInUse;

  /// No description provided for @tabMotion.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển động'**
  String get tabMotion;

  /// No description provided for @motionIn.
  ///
  /// In vi, this message translates to:
  /// **'Vào · {name}'**
  String motionIn(String name);

  /// No description provided for @motionOut.
  ///
  /// In vi, this message translates to:
  /// **'Ra · {name}'**
  String motionOut(String name);

  /// No description provided for @motionNone.
  ///
  /// In vi, this message translates to:
  /// **'Không'**
  String get motionNone;

  /// No description provided for @motionFade.
  ///
  /// In vi, this message translates to:
  /// **'Mờ dần'**
  String get motionFade;

  /// No description provided for @motionSlide.
  ///
  /// In vi, this message translates to:
  /// **'Trượt'**
  String get motionSlide;

  /// No description provided for @motionSlideUp.
  ///
  /// In vi, this message translates to:
  /// **'Trượt lên'**
  String get motionSlideUp;

  /// No description provided for @motionSlideDown.
  ///
  /// In vi, this message translates to:
  /// **'Trượt xuống'**
  String get motionSlideDown;

  /// No description provided for @motionSlideLeft.
  ///
  /// In vi, this message translates to:
  /// **'Trượt trái'**
  String get motionSlideLeft;

  /// No description provided for @motionSlideRight.
  ///
  /// In vi, this message translates to:
  /// **'Trượt phải'**
  String get motionSlideRight;

  /// No description provided for @motionZoom.
  ///
  /// In vi, this message translates to:
  /// **'Phóng to'**
  String get motionZoom;

  /// No description provided for @motionType.
  ///
  /// In vi, this message translates to:
  /// **'Gõ chữ'**
  String get motionType;

  /// No description provided for @motionOther.
  ///
  /// In vi, this message translates to:
  /// **'Kiểu khác'**
  String get motionOther;

  /// No description provided for @motionDirection.
  ///
  /// In vi, this message translates to:
  /// **'Hướng'**
  String get motionDirection;

  /// No description provided for @motionUp.
  ///
  /// In vi, this message translates to:
  /// **'Lên'**
  String get motionUp;

  /// No description provided for @motionDown.
  ///
  /// In vi, this message translates to:
  /// **'Xuống'**
  String get motionDown;

  /// No description provided for @motionLeft.
  ///
  /// In vi, this message translates to:
  /// **'Trái'**
  String get motionLeft;

  /// No description provided for @motionRight.
  ///
  /// In vi, this message translates to:
  /// **'Phải'**
  String get motionRight;

  /// No description provided for @motionLength.
  ///
  /// In vi, this message translates to:
  /// **'Thời lượng'**
  String get motionLength;

  /// No description provided for @motionTry.
  ///
  /// In vi, this message translates to:
  /// **'Xem thử'**
  String get motionTry;

  /// No description provided for @motionApplyToTrack.
  ///
  /// In vi, this message translates to:
  /// **'Áp chữ động cho mọi chữ trên track'**
  String get motionApplyToTrack;

  /// No description provided for @motionDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã áp cho {count} clip chữ'**
  String motionDone(String count);

  /// No description provided for @motionDoneLimited.
  ///
  /// In vi, this message translates to:
  /// **'Đã áp cho {count} clip chữ, {limited} clip bị giới hạn thời lượng'**
  String motionDoneLimited(String count, String limited);

  /// No description provided for @motionLimited.
  ///
  /// In vi, this message translates to:
  /// **'Clip chữ dài {length} s. Đã giới hạn còn {now} s.'**
  String motionLimited(String length, String now);

  /// No description provided for @motionRunning.
  ///
  /// In vi, this message translates to:
  /// **'Đang chạy {seconds} s vì clip ngắn'**
  String motionRunning(String seconds);

  /// No description provided for @motionTitleStill.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu Highlight vàng đứng yên suốt clip.'**
  String get motionTitleStill;

  /// No description provided for @motionNewer.
  ///
  /// In vi, this message translates to:
  /// **'Kiểu chuyển động này cần bản app mới hơn'**
  String get motionNewer;

  /// No description provided for @motionForTexts.
  ///
  /// In vi, this message translates to:
  /// **'Áp cho {count} clip chữ'**
  String motionForTexts(String count);

  /// No description provided for @layerTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lớp chồng'**
  String get layerTitle;

  /// No description provided for @layerOf.
  ///
  /// In vi, this message translates to:
  /// **'Lớp {n} / {total}'**
  String layerOf(String n, String total);

  /// No description provided for @layerUp.
  ///
  /// In vi, this message translates to:
  /// **'Lên một'**
  String get layerUp;

  /// No description provided for @layerDown.
  ///
  /// In vi, this message translates to:
  /// **'Xuống một'**
  String get layerDown;

  /// No description provided for @layerTop.
  ///
  /// In vi, this message translates to:
  /// **'Trên cùng'**
  String get layerTop;

  /// No description provided for @layerBottom.
  ///
  /// In vi, this message translates to:
  /// **'Dưới cùng'**
  String get layerBottom;

  /// No description provided for @layerSize.
  ///
  /// In vi, this message translates to:
  /// **'Cỡ'**
  String get layerSize;

  /// No description provided for @layerCover.
  ///
  /// In vi, this message translates to:
  /// **'Phủ suốt video'**
  String get layerCover;

  /// No description provided for @layerEndsBefore.
  ///
  /// In vi, this message translates to:
  /// **'Lớp hết trước video {seconds} giây'**
  String layerEndsBefore(String seconds);

  /// No description provided for @layerEndsAfter.
  ///
  /// In vi, this message translates to:
  /// **'Lớp dài hơn video {seconds} giây'**
  String layerEndsAfter(String seconds);

  /// No description provided for @layerPastEnd.
  ///
  /// In vi, this message translates to:
  /// **'Phần sau cuối video sẽ không được xuất'**
  String get layerPastEnd;

  /// No description provided for @layerNeedsMain.
  ///
  /// In vi, this message translates to:
  /// **'Thêm clip vào track chính để xuất được video'**
  String get layerNeedsMain;

  /// No description provided for @layerUseLayout.
  ///
  /// In vi, this message translates to:
  /// **'Muốn lấy nhiều vùng từ cùng clip? Dùng'**
  String get layerUseLayout;

  /// No description provided for @layerGoto.
  ///
  /// In vi, this message translates to:
  /// **'Tới lớp này'**
  String get layerGoto;

  /// No description provided for @layerPickOne.
  ///
  /// In vi, this message translates to:
  /// **'Chọn 1 lớp để chỉnh vị trí, xoay, crop, thứ tự'**
  String get layerPickOne;

  /// No description provided for @layerNew.
  ///
  /// In vi, this message translates to:
  /// **'Lớp mới'**
  String get layerNew;

  /// No description provided for @layerGapChip.
  ///
  /// In vi, this message translates to:
  /// **'lệch cuối video'**
  String get layerGapChip;

  /// No description provided for @layerSoundOnly.
  ///
  /// In vi, this message translates to:
  /// **'Tệp này chỉ có âm thanh.'**
  String get layerSoundOnly;

  /// No description provided for @layerAddToAudio.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào track Âm'**
  String get layerAddToAudio;

  /// No description provided for @layerPoolEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có media. Nhập ảnh hoặc video để chồng lên.'**
  String get layerPoolEmpty;

  /// No description provided for @layerPickMedia.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một ảnh hoặc video trong kho Media trước.'**
  String get layerPickMedia;

  /// No description provided for @layerAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm lớp chồng'**
  String get layerAdd;

  /// No description provided for @layerMenuPlace.
  ///
  /// In vi, this message translates to:
  /// **'Đặt vào góc…'**
  String get layerMenuPlace;

  /// No description provided for @layerToMain.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển xuống track chính'**
  String get layerToMain;

  /// No description provided for @mediaAddAsLayer.
  ///
  /// In vi, this message translates to:
  /// **'Thêm làm lớp chồng'**
  String get mediaAddAsLayer;

  /// No description provided for @toolLayer.
  ///
  /// In vi, this message translates to:
  /// **'Lớp'**
  String get toolLayer;

  /// No description provided for @opacityHidden.
  ///
  /// In vi, this message translates to:
  /// **'Hình đang ẩn hẳn, tiếng vẫn phát'**
  String get opacityHidden;

  /// No description provided for @anchorTopLeft.
  ///
  /// In vi, this message translates to:
  /// **'Góc trái trên'**
  String get anchorTopLeft;

  /// No description provided for @anchorTop.
  ///
  /// In vi, this message translates to:
  /// **'Giữa cạnh trên'**
  String get anchorTop;

  /// No description provided for @anchorTopRight.
  ///
  /// In vi, this message translates to:
  /// **'Góc phải trên'**
  String get anchorTopRight;

  /// No description provided for @anchorLeft.
  ///
  /// In vi, this message translates to:
  /// **'Giữa cạnh trái'**
  String get anchorLeft;

  /// No description provided for @anchorCenter.
  ///
  /// In vi, this message translates to:
  /// **'Chính giữa'**
  String get anchorCenter;

  /// No description provided for @anchorRight.
  ///
  /// In vi, this message translates to:
  /// **'Giữa cạnh phải'**
  String get anchorRight;

  /// No description provided for @anchorBottomLeft.
  ///
  /// In vi, this message translates to:
  /// **'Góc trái dưới'**
  String get anchorBottomLeft;

  /// No description provided for @anchorBottom.
  ///
  /// In vi, this message translates to:
  /// **'Giữa cạnh dưới'**
  String get anchorBottom;

  /// No description provided for @anchorBottomRight.
  ///
  /// In vi, this message translates to:
  /// **'Góc phải dưới'**
  String get anchorBottomRight;

  /// No description provided for @errLayerLimit.
  ///
  /// In vi, this message translates to:
  /// **'Đã đủ 10 lớp tại vị trí này.'**
  String get errLayerLimit;

  /// No description provided for @errNotText.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ áp được cho clip chữ'**
  String get errNotText;

  /// No description provided for @errNotVisual.
  ///
  /// In vi, this message translates to:
  /// **'Clip này không có hình'**
  String get errNotVisual;

  /// No description provided for @errNotOverlay.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ áp được cho lớp chồng'**
  String get errNotOverlay;

  /// No description provided for @errNotImage.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ áp được cho ảnh'**
  String get errNotImage;

  /// No description provided for @errBadValue.
  ///
  /// In vi, this message translates to:
  /// **'Giá trị không hợp lệ'**
  String get errBadValue;

  /// No description provided for @pkgExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất gói dự án…'**
  String get pkgExport;

  /// No description provided for @pkgExportTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xuất gói dự án'**
  String get pkgExportTitle;

  /// No description provided for @pkgExportSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Một tệp chứa dự án và media để mở trên máy khác'**
  String get pkgExportSubtitle;

  /// No description provided for @pkgImport.
  ///
  /// In vi, this message translates to:
  /// **'Nhập gói dự án…'**
  String get pkgImport;

  /// No description provided for @pkgImportTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập gói dự án'**
  String get pkgImportTitle;

  /// No description provided for @pkgNeedUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Cần cập nhật app để dùng gói dự án'**
  String get pkgNeedUpdate;

  /// No description provided for @pkgContents.
  ///
  /// In vi, this message translates to:
  /// **'{clips} clip · {media} tệp media'**
  String pkgContents(int clips, int media);

  /// No description provided for @pkgKind.
  ///
  /// In vi, this message translates to:
  /// **'Loại gói'**
  String get pkgKind;

  /// No description provided for @pkgFull.
  ///
  /// In vi, this message translates to:
  /// **'Đầy đủ'**
  String get pkgFull;

  /// No description provided for @pkgFullNote.
  ///
  /// In vi, this message translates to:
  /// **'Media gốc nguyên vẹn. Ở máy kia sửa và xuất được như máy này.'**
  String get pkgFullNote;

  /// No description provided for @pkgUsed.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đoạn được dùng'**
  String get pkgUsed;

  /// No description provided for @pkgUsedNote.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ phần timeline dùng, thêm 2 giây đệm mỗi bên. Ở máy kia không kéo clip dài hơn phần đệm và không chạy lại tự dựng được.'**
  String get pkgUsedNote;

  /// No description provided for @pkgNotYet.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có ở bản này'**
  String get pkgNotYet;

  /// No description provided for @pkgAbout.
  ///
  /// In vi, this message translates to:
  /// **'≈ {size}'**
  String pkgAbout(String size);

  /// No description provided for @pkgFolder.
  ///
  /// In vi, this message translates to:
  /// **'Lưu vào'**
  String get pkgFolder;

  /// No description provided for @pkgPickFolder.
  ///
  /// In vi, this message translates to:
  /// **'Chọn nơi lưu gói'**
  String get pkgPickFolder;

  /// No description provided for @pkgFree.
  ///
  /// In vi, this message translates to:
  /// **'còn {size}'**
  String pkgFree(String size);

  /// No description provided for @pkgFileName.
  ///
  /// In vi, this message translates to:
  /// **'Tên tệp'**
  String get pkgFileName;

  /// No description provided for @pkgNameReplaced.
  ///
  /// In vi, this message translates to:
  /// **'Ký tự không dùng được trong tên tệp đã đổi thành “_”'**
  String get pkgNameReplaced;

  /// No description provided for @pkgNameEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Hãy nhập tên tệp'**
  String get pkgNameEmpty;

  /// No description provided for @pkgThorough.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm kỹ gói sau khi xuất'**
  String get pkgThorough;

  /// No description provided for @pkgThoroughNote.
  ///
  /// In vi, this message translates to:
  /// **'Đọc lại toàn bộ gói để chắc không hỏng, lâu gần gấp đôi'**
  String get pkgThoroughNote;

  /// No description provided for @pkgChecks.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra trước khi xuất'**
  String get pkgChecks;

  /// No description provided for @pkgEstimating.
  ///
  /// In vi, this message translates to:
  /// **'Đang tính dung lượng…'**
  String get pkgEstimating;

  /// No description provided for @pkgMissing.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy {count} tệp media ({clips} clip): {names}'**
  String pkgMissing(int count, int clips, String names);

  /// No description provided for @pkgMissingNote.
  ///
  /// In vi, this message translates to:
  /// **'Xuất tiếp thì gói ghi các clip này là “thiếu tệp”; máy nhận liên kết lại được.'**
  String get pkgMissingNote;

  /// No description provided for @pkgDiskOk.
  ///
  /// In vi, this message translates to:
  /// **'Đủ chỗ: cần {need} (gồm 5% dự phòng), còn {free}'**
  String pkgDiskOk(String need, String free);

  /// No description provided for @pkgDiskLow.
  ///
  /// In vi, this message translates to:
  /// **'Không đủ chỗ ở nơi lưu này: cần {need} (gồm 5% dự phòng), còn {free}. Hãy chọn nơi khác.'**
  String pkgDiskLow(String need, String free);

  /// No description provided for @pkgTooLarge.
  ///
  /// In vi, this message translates to:
  /// **'Ổ này chỉ chứa được tệp tối đa {max}, gói nặng {size}. App không chia gói thành nhiều tệp, hãy chọn nơi khác.'**
  String pkgTooLarge(String max, String size);

  /// No description provided for @pkgPartial.
  ///
  /// In vi, this message translates to:
  /// **'Dự án này chỉ có một phần media nên không xuất được gói Đầy đủ.'**
  String get pkgPartial;

  /// No description provided for @pkgFullGone.
  ///
  /// In vi, this message translates to:
  /// **'Máy này không có media gốc đầy đủ'**
  String get pkgFullGone;

  /// No description provided for @pkgUsedHere.
  ///
  /// In vi, this message translates to:
  /// **'Phần media đang có trên máy'**
  String get pkgUsedHere;

  /// No description provided for @pkgPartialKept.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang dùng media một phần, gói vẫn ghi loại “media một phần”. Liên kết lại về media gốc ở máy có tệp gốc để bỏ giới hạn.'**
  String get pkgPartialKept;

  /// No description provided for @pkgWhole.
  ///
  /// In vi, this message translates to:
  /// **'{count} tệp vẫn đóng gói nguyên cả tệp, vì được dùng gần hết hoặc định dạng không tách được: {names}'**
  String pkgWhole(int count, String names);

  /// No description provided for @pkgSwitchUsed.
  ///
  /// In vi, this message translates to:
  /// **'Dùng “Chỉ đoạn được dùng” ({size})'**
  String pkgSwitchUsed(String size);

  /// No description provided for @pkgDonePartial.
  ///
  /// In vi, this message translates to:
  /// **'Gói chỉ có phần media quanh các đoạn được dùng. Muốn kéo clip dài hơn phần đệm cần media gốc.'**
  String get pkgDonePartial;

  /// No description provided for @pkgDoneWhole.
  ///
  /// In vi, this message translates to:
  /// **'Mọi tệp đều được đóng gói nguyên nên gói có đủ media.'**
  String get pkgDoneWhole;

  /// No description provided for @partialMedia.
  ///
  /// In vi, this message translates to:
  /// **'Media một phần'**
  String get partialMedia;

  /// No description provided for @partialMediaTip.
  ///
  /// In vi, this message translates to:
  /// **'Dự án nhập từ gói “Chỉ đoạn được dùng”, chỉ có phần media quanh đoạn đang dùng'**
  String get partialMediaTip;

  /// No description provided for @partialMediaLimit.
  ///
  /// In vi, this message translates to:
  /// **'Gói chỉ chứa một phần media — cần media gốc để làm thao tác này'**
  String get partialMediaLimit;

  /// No description provided for @trimPackageEnd.
  ///
  /// In vi, this message translates to:
  /// **'hết media trong gói'**
  String get trimPackageEnd;

  /// No description provided for @trimPackageEndBy.
  ///
  /// In vi, this message translates to:
  /// **'+{seconds} s · hết media trong gói'**
  String trimPackageEndBy(String seconds);

  /// No description provided for @pkgFonts.
  ///
  /// In vi, this message translates to:
  /// **'Dự án dùng {count} font trên máy ({names}). Font không đi kèm gói; máy nhận thiếu font sẽ hiển thị bằng font thay thế.'**
  String pkgFonts(int count, String names);

  /// No description provided for @pkgOpenNote.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang mở, sẽ được lưu trước khi đóng gói'**
  String get pkgOpenNote;

  /// No description provided for @pkgPrivacy.
  ///
  /// In vi, this message translates to:
  /// **'Gói chứa toàn bộ media và phụ đề của dự án, hãy cân nhắc nơi bạn gửi tệp. Gói không đặt mật khẩu.'**
  String get pkgPrivacy;

  /// No description provided for @pkgDoExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất gói'**
  String get pkgDoExport;

  /// No description provided for @pkgErrPlace.
  ///
  /// In vi, this message translates to:
  /// **'Không dùng được nơi lưu này. Hãy chọn thư mục khác.'**
  String get pkgErrPlace;

  /// No description provided for @pkgErrProject.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được dự án. Hãy mở dự án để kiểm tra rồi thử lại.'**
  String get pkgErrProject;

  /// No description provided for @pkgBusy.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi lần chỉ chạy một việc xuất hoặc nhập gói. Hãy chờ xong hoặc huỷ rồi thử lại.'**
  String get pkgBusy;

  /// No description provided for @pkgStepSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu dự án'**
  String get pkgStepSave;

  /// No description provided for @pkgStepCopy.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu dự án và media'**
  String get pkgStepCopy;

  /// No description provided for @pkgStepFinalize.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra nhanh'**
  String get pkgStepFinalize;

  /// No description provided for @pkgStepVerify.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm kỹ gói'**
  String get pkgStepVerify;

  /// No description provided for @pkgSaving.
  ///
  /// In vi, this message translates to:
  /// **'Đang lưu dự án…'**
  String get pkgSaving;

  /// No description provided for @pkgPacking.
  ///
  /// In vi, this message translates to:
  /// **'Đang đóng gói… {pct}%'**
  String pkgPacking(int pct);

  /// No description provided for @pkgVerifying.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra gói… {pct}%'**
  String pkgVerifying(int pct);

  /// No description provided for @pkgImporting.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhập… {pct}%'**
  String pkgImporting(int pct);

  /// No description provided for @pkgCancelling.
  ///
  /// In vi, this message translates to:
  /// **'Đang huỷ…'**
  String get pkgCancelling;

  /// No description provided for @pkgFinishing.
  ///
  /// In vi, this message translates to:
  /// **'Đang hoàn tất…'**
  String get pkgFinishing;

  /// No description provided for @pkgOf.
  ///
  /// In vi, this message translates to:
  /// **'{done} / {total}'**
  String pkgOf(String done, String total);

  /// No description provided for @pkgSpeed.
  ///
  /// In vi, this message translates to:
  /// **'{size}/giây'**
  String pkgSpeed(String size);

  /// No description provided for @pkgBackground.
  ///
  /// In vi, this message translates to:
  /// **'Chạy nền'**
  String get pkgBackground;

  /// No description provided for @pkgKeepOpen.
  ///
  /// In vi, this message translates to:
  /// **'Hãy giữ app mở cho đến khi xong.'**
  String get pkgKeepOpen;

  /// No description provided for @pkgCancelNote.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ sẽ xoá tệp đang ghi dở, dự án không đổi.'**
  String get pkgCancelNote;

  /// No description provided for @pkgCancelCheckNote.
  ///
  /// In vi, this message translates to:
  /// **'Gói đã ghi xong. Huỷ bước kiểm tra vẫn giữ gói.'**
  String get pkgCancelCheckNote;

  /// No description provided for @pkgCancelImportNote.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ sẽ xoá mọi thứ đã ghi, không để lại dự án dở.'**
  String get pkgCancelImportNote;

  /// No description provided for @pkgCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ, không để lại tệp dở'**
  String get pkgCancelled;

  /// No description provided for @pkgDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã xuất gói · {size}'**
  String pkgDone(String size);

  /// No description provided for @pkgDoneRenamed.
  ///
  /// In vi, this message translates to:
  /// **'Trùng tên nên đã lưu thành “{name}”.'**
  String pkgDoneRenamed(String name);

  /// No description provided for @pkgVerified.
  ///
  /// In vi, this message translates to:
  /// **'Gói đã được kiểm tra đầy đủ.'**
  String get pkgVerified;

  /// No description provided for @pkgVerifySkipped.
  ///
  /// In vi, this message translates to:
  /// **'Chưa kiểm tra kỹ gói vì bạn đã dừng bước kiểm tra.'**
  String get pkgVerifySkipped;

  /// No description provided for @pkgFinish.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get pkgFinish;

  /// No description provided for @pkgExportFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xuất được gói'**
  String get pkgExportFailed;

  /// No description provided for @pkgImportFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa nhập được gói'**
  String get pkgImportFailed;

  /// No description provided for @pkgExportAgain.
  ///
  /// In vi, this message translates to:
  /// **'Xuất lại'**
  String get pkgExportAgain;

  /// No description provided for @pkgErrSave.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được dự án nên chưa đóng gói. Kiểm tra dung lượng trống rồi thử lại.'**
  String get pkgErrSave;

  /// No description provided for @pkgErrDisk.
  ///
  /// In vi, this message translates to:
  /// **'Hết dung lượng giữa chừng. Đã dừng và xoá tệp dở, dự án không bị ảnh hưởng.'**
  String get pkgErrDisk;

  /// No description provided for @pkgErrTooLarge.
  ///
  /// In vi, this message translates to:
  /// **'Ổ này không chứa được tệp lớn như gói. Đã xoá tệp dở, hãy chọn nơi lưu khác.'**
  String get pkgErrTooLarge;

  /// No description provided for @pkgErrChanged.
  ///
  /// In vi, this message translates to:
  /// **'Một tệp media bị thay đổi trong lúc đóng gói nên đã dừng. Chờ tệp đó ghi xong rồi xuất lại.'**
  String get pkgErrChanged;

  /// No description provided for @pkgErrWrite.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc hoặc ghi được tệp. Kiểm tra ổ đĩa và nơi lưu rồi thử lại.'**
  String get pkgErrWrite;

  /// No description provided for @pkgErrOffline.
  ///
  /// In vi, this message translates to:
  /// **'Có tệp media vừa bị mất. Quay lại để xem tệp nào thiếu rồi quyết định.'**
  String get pkgErrOffline;

  /// No description provided for @pkgErrName.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được với tên này vì trùng với một tệp media của dự án. Hãy đổi tên hoặc nơi lưu.'**
  String get pkgErrName;

  /// No description provided for @pkgErrVerify.
  ///
  /// In vi, this message translates to:
  /// **'Gói vừa xuất bị lỗi khi đọc lại. Đã đổi tên thành “{name}” để không dùng nhầm, hãy xuất lại.'**
  String pkgErrVerify(String name);

  /// No description provided for @pkgErrVerifyParts.
  ///
  /// In vi, this message translates to:
  /// **'Phần hỏng: {names}'**
  String pkgErrVerifyParts(String names);

  /// No description provided for @pkgErrOther.
  ///
  /// In vi, this message translates to:
  /// **'Có lỗi khi xử lý gói. Hãy thử lại.'**
  String get pkgErrOther;

  /// No description provided for @pkgInspecting.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra gói…'**
  String get pkgInspecting;

  /// No description provided for @pkgNotPackage.
  ///
  /// In vi, this message translates to:
  /// **'Tệp không phải gói dự án hợp lệ. Hãy chọn tệp gói được xuất từ Autocut.'**
  String get pkgNotPackage;

  /// No description provided for @pkgTooNew.
  ///
  /// In vi, this message translates to:
  /// **'Gói được tạo bằng phiên bản app mới hơn, cần cập nhật app để mở.'**
  String get pkgTooNew;

  /// No description provided for @pkgTooNewFrom.
  ///
  /// In vi, this message translates to:
  /// **'Gói xuất từ Autocut {version}.'**
  String pkgTooNewFrom(String version);

  /// No description provided for @pkgDamaged.
  ///
  /// In vi, this message translates to:
  /// **'Gói bị hỏng hoặc chưa chép xong. Không tạo dự án. Hãy chép lại tệp từ máy nguồn.'**
  String get pkgDamaged;

  /// No description provided for @pkgReadError.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được tệp này. Kiểm tra ổ đĩa hoặc quyền đọc tệp rồi thử lại.'**
  String get pkgReadError;

  /// No description provided for @pkgFrom.
  ///
  /// In vi, this message translates to:
  /// **'Xuất từ'**
  String get pkgFrom;

  /// No description provided for @pkgMediaLabel.
  ///
  /// In vi, this message translates to:
  /// **'Media'**
  String get pkgMediaLabel;

  /// No description provided for @pkgFiles.
  ///
  /// In vi, this message translates to:
  /// **'{count} tệp'**
  String pkgFiles(int count);

  /// No description provided for @pkgNeed.
  ///
  /// In vi, this message translates to:
  /// **'Cần sau khi nhập'**
  String get pkgNeed;

  /// No description provided for @pkgRoomOk.
  ///
  /// In vi, this message translates to:
  /// **'Đủ chỗ: cần {need} và 1 GB dự phòng, máy còn {free}'**
  String pkgRoomOk(String need, String free);

  /// No description provided for @pkgRoomLow.
  ///
  /// In vi, this message translates to:
  /// **'Cần {need} (gồm 1 GB dự phòng), máy còn {free}. Hãy giải phóng bộ nhớ rồi thử lại.'**
  String pkgRoomLow(String need, String free);

  /// No description provided for @pkgExists.
  ///
  /// In vi, this message translates to:
  /// **'Máy này đã có dự án này. Sẽ tạo dự án mới “{name}”, dự án đang có giữ nguyên.'**
  String pkgExists(String name);

  /// No description provided for @pkgImportSuffix.
  ///
  /// In vi, this message translates to:
  /// **'nhập {date}'**
  String pkgImportSuffix(String date);

  /// No description provided for @pkgSourceMissing.
  ///
  /// In vi, this message translates to:
  /// **'{count} tệp media đã thiếu từ máy xuất, liên kết lại được sau khi nhập.'**
  String pkgSourceMissing(int count);

  /// No description provided for @pkgTruncated.
  ///
  /// In vi, this message translates to:
  /// **'Gói chưa chép xong nên có thể thiếu media. Nên chép lại tệp từ máy nguồn.'**
  String get pkgTruncated;

  /// No description provided for @pkgUnsupported.
  ///
  /// In vi, this message translates to:
  /// **'Dự án có phần bản app này chưa dùng được. Dữ liệu đó được giữ nguyên.'**
  String get pkgUnsupported;

  /// No description provided for @pkgDoImport.
  ///
  /// In vi, this message translates to:
  /// **'Nhập'**
  String get pkgDoImport;

  /// No description provided for @pkgOtherFile.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tệp khác…'**
  String get pkgOtherFile;

  /// No description provided for @pkgAskTitle.
  ///
  /// In vi, this message translates to:
  /// **'{count} tệp media trong gói bị hỏng'**
  String pkgAskTitle(int count);

  /// No description provided for @pkgAskNote.
  ///
  /// In vi, this message translates to:
  /// **'{clips} clip bị ảnh hưởng sẽ là “thiếu tệp”, liên kết lại sau được.'**
  String pkgAskNote(int clips);

  /// No description provided for @pkgAskCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ nhập'**
  String get pkgAskCancel;

  /// No description provided for @pkgAskRest.
  ///
  /// In vi, this message translates to:
  /// **'Nhập phần còn lại'**
  String get pkgAskRest;

  /// No description provided for @pkgImported.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhập “{name}”'**
  String pkgImported(String name);

  /// No description provided for @pkgSummaryMedia.
  ///
  /// In vi, this message translates to:
  /// **'{count} tệp media · {size}'**
  String pkgSummaryMedia(int count, String size);

  /// No description provided for @pkgReused.
  ///
  /// In vi, this message translates to:
  /// **'{count} tệp đã có sẵn trên máy, dùng lại'**
  String pkgReused(int count);

  /// No description provided for @pkgStillMissing.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu {count} tệp media ({clips} clip): {names}'**
  String pkgStillMissing(int count, int clips, String names);

  /// No description provided for @pkgFontsMissing.
  ///
  /// In vi, this message translates to:
  /// **'Máy này thiếu {count} font: {names}. Chữ hiển thị bằng font thay thế.'**
  String pkgFontsMissing(int count, String names);

  /// No description provided for @pkgOpenProject.
  ///
  /// In vi, this message translates to:
  /// **'Mở dự án'**
  String get pkgOpenProject;

  /// No description provided for @pkgDeleteAsk.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tệp gói để giải phóng {size}?'**
  String pkgDeleteAsk(String size);

  /// No description provided for @pkgDeleteNote.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đã có đủ dữ liệu trong app, tệp gói không còn cần trên máy này.'**
  String get pkgDeleteNote;

  /// No description provided for @pkgKeep.
  ///
  /// In vi, this message translates to:
  /// **'Giữ lại'**
  String get pkgKeep;

  /// No description provided for @pkgDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tệp gói'**
  String get pkgDelete;

  /// No description provided for @pkgDeleted.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá tệp gói, giải phóng {size}. Nếu bản gốc còn trong ứng dụng Tệp, hãy xoá ở đó.'**
  String pkgDeleted(String size);

  /// No description provided for @pkgDeleteFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không xoá được tệp gói. Hãy xoá bằng ứng dụng Tệp.'**
  String get pkgDeleteFailed;

  /// No description provided for @pkgErrImportDisk.
  ///
  /// In vi, this message translates to:
  /// **'Hết dung lượng giữa chừng. Đã dừng và xoá phần đã ghi, không tạo dự án.'**
  String get pkgErrImportDisk;

  /// No description provided for @pkgErrImportRead.
  ///
  /// In vi, this message translates to:
  /// **'Mất kết nối tới tệp gói hoặc không ghi được. Đã xoá phần đã ghi, hãy thử lại.'**
  String get pkgErrImportRead;

  /// No description provided for @pkgBarExport.
  ///
  /// In vi, this message translates to:
  /// **'Đang xuất gói “{name}” · {pct}%'**
  String pkgBarExport(String name, int pct);

  /// No description provided for @pkgBarImport.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhập “{name}” · {pct}%'**
  String pkgBarImport(String name, int pct);

  /// No description provided for @pkgBarAsk.
  ///
  /// In vi, this message translates to:
  /// **'Nhập “{name}”: có media hỏng, cần bạn chọn'**
  String pkgBarAsk(String name);

  /// No description provided for @pkgBarExported.
  ///
  /// In vi, this message translates to:
  /// **'Đã xuất gói “{name}”'**
  String pkgBarExported(String name);

  /// No description provided for @pkgBarFailed.
  ///
  /// In vi, this message translates to:
  /// **'Gói “{name}” gặp lỗi'**
  String pkgBarFailed(String name);

  /// No description provided for @pkgView.
  ///
  /// In vi, this message translates to:
  /// **'Xem'**
  String get pkgView;

  /// No description provided for @pkgOpenAsk.
  ///
  /// In vi, this message translates to:
  /// **'Mở “{name}”?'**
  String pkgOpenAsk(String name);

  /// No description provided for @pkgOpenAskNote.
  ///
  /// In vi, this message translates to:
  /// **'Dự án “{current}” đang mở sẽ được lưu và đóng.'**
  String pkgOpenAskNote(String current);

  /// No description provided for @pkgOpenExporting.
  ///
  /// In vi, this message translates to:
  /// **'Đang xuất video của dự án đang mở. Chờ xong rồi mở dự án này từ danh sách.'**
  String get pkgOpenExporting;

  /// No description provided for @pkgDrop.
  ///
  /// In vi, this message translates to:
  /// **'Thả để nhập gói dự án'**
  String get pkgDrop;

  /// No description provided for @pkgDropNote.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án mới từ gói, không ghi đè dự án đang có'**
  String get pkgDropNote;

  /// No description provided for @pkgDropOnly.
  ///
  /// In vi, this message translates to:
  /// **'Ở đây chỉ nhận tệp gói dự án (.acpkg)'**
  String get pkgDropOnly;

  /// No description provided for @pkgDropOne.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi lần nhập một gói, đang xem gói đầu tiên'**
  String get pkgDropOne;

  /// No description provided for @pkgDeleteMedia.
  ///
  /// In vi, this message translates to:
  /// **'Xoá luôn media đã nhập cùng gói'**
  String get pkgDeleteMedia;

  /// No description provided for @pkgDeleteMediaNote.
  ///
  /// In vi, this message translates to:
  /// **'Giải phóng {size}. Đây là bản sao app tạo khi nhập, không phải tệp gốc.'**
  String pkgDeleteMediaNote(String size);

  /// No description provided for @pkgDeleteChecking.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra media của dự án…'**
  String get pkgDeleteChecking;

  /// No description provided for @pkgDeletePacking.
  ///
  /// In vi, this message translates to:
  /// **'Đang xuất gói dự án này. Chờ xong hoặc huỷ rồi xoá.'**
  String get pkgDeletePacking;

  /// No description provided for @pkgFromPackage.
  ///
  /// In vi, this message translates to:
  /// **'Từ gói'**
  String get pkgFromPackage;

  /// No description provided for @pkgImportedAt.
  ///
  /// In vi, this message translates to:
  /// **'Nhập từ gói {time}'**
  String pkgImportedAt(String time);

  /// No description provided for @projectInfo.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin dự án'**
  String get projectInfo;

  /// No description provided for @relink.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết lại'**
  String get relink;

  /// No description provided for @relinkMenu.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết lại…'**
  String get relinkMenu;

  /// No description provided for @relinkTitle.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết lại tệp media'**
  String get relinkTitle;

  /// No description provided for @relinkHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tệp gốc của từng media. Các media khác có tệp gốc nằm cùng thư mục được liên kết luôn.'**
  String get relinkHint;

  /// No description provided for @relinkPick.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tệp…'**
  String get relinkPick;

  /// No description provided for @relinkRowDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã liên kết'**
  String get relinkRowDone;

  /// No description provided for @relinkDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã liên kết {count} tệp'**
  String relinkDone(int count);

  /// No description provided for @relinkCut.
  ///
  /// In vi, this message translates to:
  /// **'{count} clip bị cắt ngắn vì tệp mới ngắn hơn, cần kiểm tra lại'**
  String relinkCut(int count);

  /// No description provided for @relinkReading.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra tệp…'**
  String get relinkReading;

  /// No description provided for @relinkFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không liên kết được'**
  String get relinkFailed;

  /// No description provided for @relinkUnreadable.
  ///
  /// In vi, this message translates to:
  /// **'{name}: {reason}.'**
  String relinkUnreadable(String name, String reason);

  /// No description provided for @relinkOtherLengthTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thời lượng khác file cũ'**
  String get relinkOtherLengthTitle;

  /// No description provided for @relinkOtherLength.
  ///
  /// In vi, this message translates to:
  /// **'File mới dài {now} — khác file cũ {was} (lệch {seconds} giây). Điểm cắt có thể không còn đúng nội dung.'**
  String relinkOtherLength(String now, String was, String seconds);

  /// No description provided for @relinkOtherFileTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đây là tệp khác'**
  String get relinkOtherFileTitle;

  /// No description provided for @relinkOtherFile.
  ///
  /// In vi, this message translates to:
  /// **'{file} không phải tệp gốc của {name}, chỉ có thời lượng khớp. Hình và tiếng có thể khác với lúc dựng.'**
  String relinkOtherFile(String file, String name);

  /// No description provided for @relinkOtherKind.
  ///
  /// In vi, this message translates to:
  /// **'{name} là {want}, còn {file} là {got}. Hãy chọn tệp cùng loại.'**
  String relinkOtherKind(String name, String want, String file, String got);

  /// No description provided for @relinkUse.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn dùng'**
  String get relinkUse;

  /// No description provided for @relinkOther.
  ///
  /// In vi, this message translates to:
  /// **'Chọn file khác'**
  String get relinkOther;

  /// No description provided for @relinkExporting.
  ///
  /// In vi, this message translates to:
  /// **'Đang xuất video. Chờ xuất xong hoặc huỷ rồi liên kết lại.'**
  String get relinkExporting;

  /// No description provided for @relinkPacking.
  ///
  /// In vi, this message translates to:
  /// **'Đang xuất gói dự án này. Chờ xong hoặc huỷ rồi liên kết lại.'**
  String get relinkPacking;

  /// No description provided for @missingMediaBanner.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, =0{Thiếu tệp media} other{{count} clip thiếu tệp}}'**
  String missingMediaBanner(int count);

  /// No description provided for @avolVoice.
  ///
  /// In vi, this message translates to:
  /// **'Giảm nhạc khi có giọng'**
  String get avolVoice;

  /// No description provided for @avolVoiceHint.
  ///
  /// In vi, this message translates to:
  /// **'Khi có người nói, nhạc còn {level}'**
  String avolVoiceHint(String level);

  /// No description provided for @avolTitle.
  ///
  /// In vi, this message translates to:
  /// **'Âm lượng theo cảnh'**
  String get avolTitle;

  /// No description provided for @avolModeVoice.
  ///
  /// In vi, this message translates to:
  /// **'Khi có giọng'**
  String get avolModeVoice;

  /// No description provided for @avolModeScenes.
  ///
  /// In vi, this message translates to:
  /// **'Theo cảnh'**
  String get avolModeScenes;

  /// No description provided for @avolNeedUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Cần cập nhật app để tự chỉnh âm lượng nhạc'**
  String get avolNeedUpdate;

  /// No description provided for @avolSearching.
  ///
  /// In vi, this message translates to:
  /// **'Đang tìm đoạn nói… {percent}%'**
  String avolSearching(String percent);

  /// No description provided for @avolApplied.
  ///
  /// In vi, this message translates to:
  /// **'✓ Đã áp · {count} điểm'**
  String avolApplied(int count);

  /// No description provided for @avolManual.
  ///
  /// In vi, this message translates to:
  /// **'{count} điểm đặt tay'**
  String avolManual(int count);

  /// No description provided for @avolEdited.
  ///
  /// In vi, this message translates to:
  /// **'đã chỉnh tay'**
  String get avolEdited;

  /// No description provided for @avolIntroVoice.
  ///
  /// In vi, this message translates to:
  /// **'App tìm những đoạn có người nói rồi hạ nhạc ở đó. Việc này chạy trên máy, trong lúc đó vẫn dựng được.'**
  String get avolIntroVoice;

  /// No description provided for @avolIntroScenes.
  ///
  /// In vi, this message translates to:
  /// **'App chia video thành đoạn nói, timelapse và b-roll rồi đặt mức nhạc cho từng đoạn. Việc này chạy trên máy, trong lúc đó vẫn dựng được.'**
  String get avolIntroScenes;

  /// No description provided for @avolApply.
  ///
  /// In vi, this message translates to:
  /// **'Áp mức theo cảnh'**
  String get avolApply;

  /// No description provided for @avolReapply.
  ///
  /// In vi, this message translates to:
  /// **'Áp lại'**
  String get avolReapply;

  /// No description provided for @avolClear.
  ///
  /// In vi, this message translates to:
  /// **'Xoá toàn bộ điểm'**
  String get avolClear;

  /// No description provided for @avolStale.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh đã thay đổi'**
  String get avolStale;

  /// No description provided for @avolStepNote.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi lần áp = 1 bước hoàn tác'**
  String get avolStepNote;

  /// No description provided for @avolLevels.
  ///
  /// In vi, this message translates to:
  /// **'Bảng mức'**
  String get avolLevels;

  /// No description provided for @avolLevelsEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa ›'**
  String get avolLevelsEdit;

  /// No description provided for @avolLevelsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mức nhạc theo cảnh'**
  String get avolLevelsTitle;

  /// No description provided for @avolLevelsNote.
  ///
  /// In vi, this message translates to:
  /// **'Nhân với âm lượng clip hiện có.'**
  String get avolLevelsNote;

  /// No description provided for @avolLevelsScope.
  ///
  /// In vi, this message translates to:
  /// **'Dùng chung cho mọi dự án. Clip đã áp giữ mức cũ tới khi bấm Áp lại.'**
  String get avolLevelsScope;

  /// No description provided for @avolLevelsDefault.
  ///
  /// In vi, this message translates to:
  /// **'Về mặc định'**
  String get avolLevelsDefault;

  /// No description provided for @avolLevelsLow.
  ///
  /// In vi, this message translates to:
  /// **'Mức \"dưới lời nói\" {level} thấp hơn 0,1: nhạc gần như mất. Khi tự áp, app không đặt dưới 0,1.'**
  String avolLevelsLow(String level);

  /// No description provided for @avolRowSpeech.
  ///
  /// In vi, this message translates to:
  /// **'Dưới lời nói'**
  String get avolRowSpeech;

  /// No description provided for @avolRowBroll.
  ///
  /// In vi, this message translates to:
  /// **'B-roll không lời'**
  String get avolRowBroll;

  /// No description provided for @avolRowQuiet.
  ///
  /// In vi, this message translates to:
  /// **'Không có lời nói'**
  String get avolRowQuiet;

  /// No description provided for @avolRowFilm.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh \"phim\"'**
  String get avolRowFilm;

  /// No description provided for @avolKindSpeech.
  ///
  /// In vi, this message translates to:
  /// **'Nói'**
  String get avolKindSpeech;

  /// No description provided for @avolKindQuiet.
  ///
  /// In vi, this message translates to:
  /// **'Không nói'**
  String get avolKindQuiet;

  /// No description provided for @avolKindBroll.
  ///
  /// In vi, this message translates to:
  /// **'B-roll'**
  String get avolKindBroll;

  /// No description provided for @avolKindTimelapse.
  ///
  /// In vi, this message translates to:
  /// **'Timelapse'**
  String get avolKindTimelapse;

  /// No description provided for @avolKindTeaser.
  ///
  /// In vi, this message translates to:
  /// **'Teaser'**
  String get avolKindTeaser;

  /// No description provided for @avolKindMontage.
  ///
  /// In vi, this message translates to:
  /// **'Montage'**
  String get avolKindMontage;

  /// No description provided for @avolKindMagic.
  ///
  /// In vi, this message translates to:
  /// **'Magic'**
  String get avolKindMagic;

  /// No description provided for @avolKindFilm.
  ///
  /// In vi, this message translates to:
  /// **'Phim'**
  String get avolKindFilm;

  /// No description provided for @avolStrip.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh'**
  String get avolStrip;

  /// No description provided for @avolSceneHere.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh ở playhead'**
  String get avolSceneHere;

  /// No description provided for @avolSceneAuto.
  ///
  /// In vi, this message translates to:
  /// **'tự nhận'**
  String get avolSceneAuto;

  /// No description provided for @avolSceneManual.
  ///
  /// In vi, this message translates to:
  /// **'đặt tay'**
  String get avolSceneManual;

  /// No description provided for @avolSceneReset.
  ///
  /// In vi, this message translates to:
  /// **'Về tự nhận'**
  String get avolSceneReset;

  /// No description provided for @avolSceneNote.
  ///
  /// In vi, this message translates to:
  /// **'Đổi = đặt tay cho đoạn này (dấu ◤ trên dải Cảnh). Bấm Áp lại để nhạc đổi theo.'**
  String get avolSceneNote;

  /// No description provided for @avolSceneNone.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có cảnh ở playhead'**
  String get avolSceneNone;

  /// No description provided for @avolPoint.
  ///
  /// In vi, this message translates to:
  /// **'Điểm đang chọn'**
  String get avolPoint;

  /// No description provided for @avolPointNone.
  ///
  /// In vi, this message translates to:
  /// **'Bấm một điểm trên đường âm lượng để sửa. Alt+nhấp để thêm điểm.'**
  String get avolPointNone;

  /// No description provided for @avolPointNoneTouch.
  ///
  /// In vi, this message translates to:
  /// **'Chạm một điểm trên đường âm lượng để sửa. Nhấn giữ trên đường để thêm điểm.'**
  String get avolPointNoneTouch;

  /// No description provided for @avolPointTime.
  ///
  /// In vi, this message translates to:
  /// **'Thời điểm'**
  String get avolPointTime;

  /// No description provided for @avolPointLevel.
  ///
  /// In vi, this message translates to:
  /// **'Mức'**
  String get avolPointLevel;

  /// No description provided for @avolPointDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá điểm'**
  String get avolPointDelete;

  /// No description provided for @avolPointSet.
  ///
  /// In vi, this message translates to:
  /// **'Đặt mức…'**
  String get avolPointSet;

  /// No description provided for @avolPointScene.
  ///
  /// In vi, this message translates to:
  /// **'Về mức theo cảnh'**
  String get avolPointScene;

  /// No description provided for @avolPointPrev.
  ///
  /// In vi, this message translates to:
  /// **'Điểm trước'**
  String get avolPointPrev;

  /// No description provided for @avolPointNext.
  ///
  /// In vi, this message translates to:
  /// **'Điểm sau'**
  String get avolPointNext;

  /// No description provided for @avolPointAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm điểm ở playhead'**
  String get avolPointAdd;

  /// No description provided for @avolLess.
  ///
  /// In vi, this message translates to:
  /// **'Giảm 0,05'**
  String get avolLess;

  /// No description provided for @avolMore.
  ///
  /// In vi, this message translates to:
  /// **'Tăng 0,05'**
  String get avolMore;

  /// No description provided for @avolSilent.
  ///
  /// In vi, this message translates to:
  /// **'im lặng'**
  String get avolSilent;

  /// No description provided for @avolLevelAt.
  ///
  /// In vi, this message translates to:
  /// **'Mức nhạc tại playhead: {level}'**
  String avolLevelAt(String level);

  /// No description provided for @avolChipScenes.
  ///
  /// In vi, this message translates to:
  /// **'theo cảnh · {count} điểm'**
  String avolChipScenes(int count);

  /// No description provided for @avolChipVoice.
  ///
  /// In vi, this message translates to:
  /// **'khi có giọng · {count} điểm'**
  String avolChipVoice(int count);

  /// No description provided for @avolChipManual.
  ///
  /// In vi, this message translates to:
  /// **'{count} điểm'**
  String avolChipManual(int count);

  /// No description provided for @avolChipStale.
  ///
  /// In vi, this message translates to:
  /// **'cảnh đã đổi'**
  String get avolChipStale;

  /// No description provided for @avolDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt {count} điểm âm lượng'**
  String avolDone(int count);

  /// No description provided for @avolNoSpeech.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy đoạn nói nào'**
  String get avolNoSpeech;

  /// No description provided for @avolUnheard.
  ///
  /// In vi, this message translates to:
  /// **'Không nghe được {count} clip (mất tệp hoặc không đọc được), coi như im lặng: {names}'**
  String avolUnheard(int count, String names);

  /// No description provided for @avolSkipped.
  ///
  /// In vi, this message translates to:
  /// **'{count} clip nhạc thay thế của vùng được giữ nguyên'**
  String avolSkipped(int count);

  /// No description provided for @avolKept.
  ///
  /// In vi, this message translates to:
  /// **'giữ {count} điểm sửa tay'**
  String avolKept(int count);

  /// No description provided for @avolClamped.
  ///
  /// In vi, this message translates to:
  /// **'mức dưới lời nói được nâng lên 0,1'**
  String get avolClamped;

  /// No description provided for @avolCleared.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá các điểm âm lượng'**
  String get avolCleared;

  /// No description provided for @avolResetTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đưa âm lượng clip nhạc về 100%?'**
  String get avolResetTitle;

  /// No description provided for @avolResetBody.
  ///
  /// In vi, this message translates to:
  /// **'Clip nhạc đang ở {percent}%. Mức tự áp nhân với âm lượng này, nên nhạc sẽ nhỏ hơn bảng mức.'**
  String avolResetBody(String percent);

  /// No description provided for @avolResetYes.
  ///
  /// In vi, this message translates to:
  /// **'Đưa về 100%'**
  String get avolResetYes;

  /// No description provided for @avolResetNo.
  ///
  /// In vi, this message translates to:
  /// **'Giữ {percent}%'**
  String avolResetNo(String percent);

  /// No description provided for @avolKeepTitle.
  ///
  /// In vi, this message translates to:
  /// **'Áp lại theo cảnh hiện tại?'**
  String get avolKeepTitle;

  /// No description provided for @avolKeepBody.
  ///
  /// In vi, this message translates to:
  /// **'{count} điểm bạn đã sửa tay. Giữ các điểm đó hay dựng lại toàn bộ?'**
  String avolKeepBody(int count);

  /// No description provided for @avolOverwrite.
  ///
  /// In vi, this message translates to:
  /// **'Ghi đè tất cả'**
  String get avolOverwrite;

  /// No description provided for @avolKeep.
  ///
  /// In vi, this message translates to:
  /// **'Giữ điểm sửa tay'**
  String get avolKeep;

  /// No description provided for @avolEnabled.
  ///
  /// In vi, this message translates to:
  /// **'Dùng đường âm lượng'**
  String get avolEnabled;

  /// No description provided for @avolAll.
  ///
  /// In vi, this message translates to:
  /// **'Áp cho mọi clip nhạc'**
  String get avolAll;

  /// No description provided for @avolSceneItem.
  ///
  /// In vi, this message translates to:
  /// **'{kind} · mức {level}'**
  String avolSceneItem(String kind, String level);

  /// No description provided for @errAvolOutdated.
  ///
  /// In vi, this message translates to:
  /// **'Video vẫn đang thay đổi. Dừng sửa rồi bấm Áp lại.'**
  String get errAvolOutdated;

  /// No description provided for @errAvolRunning.
  ///
  /// In vi, this message translates to:
  /// **'Đang tìm đoạn nói cho lần áp trước'**
  String get errAvolRunning;

  /// No description provided for @errBadGain.
  ///
  /// In vi, this message translates to:
  /// **'Mức phải từ 0 đến 2'**
  String get errBadGain;

  /// No description provided for @errPointGone.
  ///
  /// In vi, this message translates to:
  /// **'Điểm âm lượng này không còn nữa'**
  String get errPointGone;

  /// No description provided for @errNoKeyframes.
  ///
  /// In vi, this message translates to:
  /// **'Clip chưa có điểm âm lượng'**
  String get errNoKeyframes;

  /// No description provided for @tsPhone.
  ///
  /// In vi, this message translates to:
  /// **'Tự dựng talkshow chỉ có trên máy tính (Windows, macOS)'**
  String get tsPhone;

  /// No description provided for @tsNeedUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Cần cập nhật app để tự dựng talkshow'**
  String get tsNeedUpdate;

  /// No description provided for @tsSessions.
  ///
  /// In vi, this message translates to:
  /// **'Buổi live'**
  String get tsSessions;

  /// No description provided for @tsNew.
  ///
  /// In vi, this message translates to:
  /// **'Buổi mới'**
  String get tsNew;

  /// No description provided for @tsPickFiles.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tệp trên máy…'**
  String get tsPickFiles;

  /// No description provided for @tsDrop.
  ///
  /// In vi, this message translates to:
  /// **'Thả tệp để tạo buổi live mới'**
  String get tsDrop;

  /// No description provided for @tsDropNote.
  ///
  /// In vi, this message translates to:
  /// **'Thả một hoặc nhiều tệp vào cửa sổ để tạo buổi mới. Mỗi tệp = một buổi.'**
  String get tsDropNote;

  /// No description provided for @tsEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có buổi live nào'**
  String get tsEmptyTitle;

  /// No description provided for @tsEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tệp ghi buổi live (tối đa 4 giờ). App tìm từng câu hỏi và câu trả lời, bạn duyệt rồi mới tạo dự án.'**
  String get tsEmptyBody;

  /// No description provided for @tsAdding.
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc tệp…'**
  String get tsAdding;

  /// No description provided for @tsAddFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không thêm được {name}: {reason}'**
  String tsAddFailed(String name, String reason);

  /// No description provided for @tsKnown.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn này đã có trong danh sách buổi live'**
  String get tsKnown;

  /// No description provided for @tsNoVideo.
  ///
  /// In vi, this message translates to:
  /// **'tệp không có hình'**
  String get tsNoVideo;

  /// No description provided for @tsNoAudio.
  ///
  /// In vi, this message translates to:
  /// **'tệp không có tiếng'**
  String get tsNoAudio;

  /// No description provided for @tsUnreadable.
  ///
  /// In vi, this message translates to:
  /// **'app không đọc được tệp này'**
  String get tsUnreadable;

  /// No description provided for @tsStWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Chờ bắt đầu'**
  String get tsStWaiting;

  /// No description provided for @tsStQueued.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ'**
  String get tsStQueued;

  /// No description provided for @tsStAnalyzing.
  ///
  /// In vi, this message translates to:
  /// **'Đang phân tích'**
  String get tsStAnalyzing;

  /// No description provided for @tsStInterrupted.
  ///
  /// In vi, this message translates to:
  /// **'Bị dừng giữa chừng'**
  String get tsStInterrupted;

  /// No description provided for @tsStReady.
  ///
  /// In vi, this message translates to:
  /// **'Sẵn sàng duyệt'**
  String get tsStReady;

  /// No description provided for @tsStCreated.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo dự án'**
  String get tsStCreated;

  /// No description provided for @tsStNoQuestions.
  ///
  /// In vi, this message translates to:
  /// **'Không có câu hỏi'**
  String get tsStNoQuestions;

  /// No description provided for @tsStNoSpeech.
  ///
  /// In vi, this message translates to:
  /// **'Không có lời nói'**
  String get tsStNoSpeech;

  /// No description provided for @tsStFailed.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi'**
  String get tsStFailed;

  /// No description provided for @tsStDamaged.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu buổi bị hỏng'**
  String get tsStDamaged;

  /// No description provided for @tsStTooLong.
  ///
  /// In vi, this message translates to:
  /// **'Dài quá 4 giờ'**
  String get tsStTooLong;

  /// No description provided for @tsQueuedNote.
  ///
  /// In vi, this message translates to:
  /// **'Chạy sau {count} buổi khác'**
  String tsQueuedNote(int count);

  /// No description provided for @tsReadyNote.
  ///
  /// In vi, this message translates to:
  /// **'{count} đề xuất · {flagged} cần xem'**
  String tsReadyNote(int count, int flagged);

  /// No description provided for @tsRunNext.
  ///
  /// In vi, this message translates to:
  /// **'Chạy buổi này kế tiếp'**
  String get tsRunNext;

  /// No description provided for @tsRelink.
  ///
  /// In vi, this message translates to:
  /// **'Liên kết lại nguồn…'**
  String get tsRelink;

  /// No description provided for @tsDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá buổi'**
  String get tsDelete;

  /// No description provided for @tsDeleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá buổi {name}?'**
  String tsDeleteTitle(String name);

  /// No description provided for @tsDeleteBody.
  ///
  /// In vi, this message translates to:
  /// **'Các đề xuất và chỉnh sửa của buổi này sẽ mất. Tệp nguồn và dự án đã tạo giữ nguyên.'**
  String get tsDeleteBody;

  /// No description provided for @tsDamagedBody.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được dữ liệu duyệt của buổi này. Các buổi khác không ảnh hưởng. Xoá buổi rồi thêm lại tệp nguồn để làm lại.'**
  String get tsDamagedBody;

  /// No description provided for @tsDamagedDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá dữ liệu hỏng'**
  String get tsDamagedDelete;

  /// No description provided for @tsSource.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn'**
  String get tsSource;

  /// No description provided for @tsLiveDate.
  ///
  /// In vi, this message translates to:
  /// **'Ngày live (giờ VN)'**
  String get tsLiveDate;

  /// No description provided for @tsDateFromName.
  ///
  /// In vi, this message translates to:
  /// **'Lấy từ tên tệp. Sửa được.'**
  String get tsDateFromName;

  /// No description provided for @tsDateFromFile.
  ///
  /// In vi, this message translates to:
  /// **'Lấy từ ngày của tệp — kiểm lại giúp. Sửa được.'**
  String get tsDateFromFile;

  /// No description provided for @tsDateTyped.
  ///
  /// In vi, this message translates to:
  /// **'Do bạn nhập'**
  String get tsDateTyped;

  /// No description provided for @tsDateBad.
  ///
  /// In vi, this message translates to:
  /// **'Nhập ngày dạng MM/DD/YYYY'**
  String get tsDateBad;

  /// No description provided for @tsNames.
  ///
  /// In vi, this message translates to:
  /// **'Tên sẽ dùng: {project} và {file}…'**
  String tsNames(String project, String file);

  /// No description provided for @tsFrame.
  ///
  /// In vi, this message translates to:
  /// **'Khung nguồn'**
  String get tsFrame;

  /// No description provided for @tsFrameWhole.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn {size} → dùng nguyên khung.'**
  String tsFrameWhole(String size);

  /// No description provided for @tsFrameCrop.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn {size} → giữ {left}–{right}% chiều ngang, không mã hoá lại.'**
  String tsFrameCrop(String size, String left, String right);

  /// No description provided for @tsRules.
  ///
  /// In vi, this message translates to:
  /// **'Quy tắc…'**
  String get tsRules;

  /// No description provided for @tsRulesChanged.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng quy tắc đã sửa'**
  String get tsRulesChanged;

  /// No description provided for @tsRulesDefault.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng quy tắc mặc định'**
  String get tsRulesDefault;

  /// No description provided for @tsPreflight.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra trước khi chạy'**
  String get tsPreflight;

  /// No description provided for @tsModelOk.
  ///
  /// In vi, this message translates to:
  /// **'Mô hình nhận dạng tiếng Việt đã có'**
  String get tsModelOk;

  /// No description provided for @tsModelMissing.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mô hình nhận dạng tiếng Việt'**
  String get tsModelMissing;

  /// No description provided for @tsDiskOk.
  ///
  /// In vi, this message translates to:
  /// **'Chỗ trống trên ổ: {free}'**
  String tsDiskOk(String free);

  /// No description provided for @tsDiskLow.
  ///
  /// In vi, this message translates to:
  /// **'Ổ chỉ còn {free} — cần ít nhất {need} để phân tích'**
  String tsDiskLow(String free, String need);

  /// No description provided for @tsTooLong.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn dài {length} — tự dựng hỗ trợ tối đa 4 giờ. Hãy cắt nguồn thành các phần ≤ 4 giờ rồi chạy từng phần.'**
  String tsTooLong(String length);

  /// No description provided for @tsLocalNote.
  ///
  /// In vi, this message translates to:
  /// **'Chạy nền, xử lý trên máy, không gửi media đi đâu. Bạn vẫn dựng dự án khác được.'**
  String get tsLocalNote;

  /// No description provided for @tsStart.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu phân tích'**
  String get tsStart;

  /// No description provided for @tsResume.
  ///
  /// In vi, this message translates to:
  /// **'Chạy tiếp'**
  String get tsResume;

  /// No description provided for @tsStartAll.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu tất cả ({count})'**
  String tsStartAll(int count);

  /// No description provided for @tsInterruptedNote.
  ///
  /// In vi, this message translates to:
  /// **'App bị tắt khi đang phân tích. Phần đã nhận dạng được giữ lại, chạy tiếp sẽ nhanh hơn.'**
  String get tsInterruptedNote;

  /// No description provided for @tsAnalyzingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đang phân tích buổi {name}'**
  String tsAnalyzingTitle(String name);

  /// No description provided for @tsQueuedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Buổi {name} đang chờ'**
  String tsQueuedTitle(String name);

  /// No description provided for @tsBusyNote.
  ///
  /// In vi, this message translates to:
  /// **'Đang đợi việc nhận dạng khác của app xong rồi mới chạy.'**
  String get tsBusyNote;

  /// No description provided for @tsEtaMin.
  ///
  /// In vi, this message translates to:
  /// **'Còn khoảng {count} phút'**
  String tsEtaMin(int count);

  /// No description provided for @tsEtaSoon.
  ///
  /// In vi, this message translates to:
  /// **'Còn chưa tới 1 phút'**
  String get tsEtaSoon;

  /// No description provided for @tsStepSpeech.
  ///
  /// In vi, this message translates to:
  /// **'Nhận dạng lời nói có mốc từng từ'**
  String get tsStepSpeech;

  /// No description provided for @tsStepMeasure.
  ///
  /// In vi, this message translates to:
  /// **'Đo độ to và độ sáng khung hình'**
  String get tsStepMeasure;

  /// No description provided for @tsStepSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu kết quả'**
  String get tsStepSave;

  /// No description provided for @tsStepFind.
  ///
  /// In vi, this message translates to:
  /// **'Tìm câu hỏi và áp bộ quy tắc'**
  String get tsStepFind;

  /// No description provided for @tsCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ phân tích'**
  String get tsCancel;

  /// No description provided for @tsCancelNote.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ không tạo gì; kết quả dở dang không được dùng.'**
  String get tsCancelNote;

  /// No description provided for @tsCancelling.
  ///
  /// In vi, this message translates to:
  /// **'Đang huỷ…'**
  String get tsCancelling;

  /// No description provided for @tsCancelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ phân tích buổi {name}?'**
  String tsCancelTitle(String name);

  /// No description provided for @tsCancelBody.
  ///
  /// In vi, this message translates to:
  /// **'Không có gì được tạo. Kết quả nhận dạng lời nói đã có vẫn giữ để lần sau chạy nhanh hơn.'**
  String get tsCancelBody;

  /// No description provided for @tsKeepGoing.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục phân tích'**
  String get tsKeepGoing;

  /// No description provided for @tsBackground.
  ///
  /// In vi, this message translates to:
  /// **'Chạy nền & về Dự án'**
  String get tsBackground;

  /// No description provided for @tsFailed.
  ///
  /// In vi, this message translates to:
  /// **'Dừng phân tích: {reason}. Kết quả dở dang không được dùng.'**
  String tsFailed(String reason);

  /// No description provided for @tsRetry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get tsRetry;

  /// No description provided for @tsErrMissing.
  ///
  /// In vi, this message translates to:
  /// **'không tìm thấy tệp nguồn'**
  String get tsErrMissing;

  /// No description provided for @tsErrDisk.
  ///
  /// In vi, this message translates to:
  /// **'ổ đĩa đầy'**
  String get tsErrDisk;

  /// No description provided for @tsErrModel.
  ///
  /// In vi, this message translates to:
  /// **'chưa có mô hình nhận dạng tiếng Việt'**
  String get tsErrModel;

  /// No description provided for @tsErrOther.
  ///
  /// In vi, this message translates to:
  /// **'không đọc được tệp nguồn ({code})'**
  String tsErrOther(String code);

  /// No description provided for @tsOtherSource.
  ///
  /// In vi, this message translates to:
  /// **'Tệp này có nội dung khác nguồn đã phân tích nên không liên kết được.'**
  String get tsOtherSource;

  /// No description provided for @tsNoSpeechTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không có lời nói trong buổi {name}'**
  String tsNoSpeechTitle(String name);

  /// No description provided for @tsNoSpeechBody.
  ///
  /// In vi, this message translates to:
  /// **'Không tạo clip. Có thể tạo một dự án 16:9 gồm toàn bộ nguồn để dựng tay.'**
  String get tsNoSpeechBody;

  /// No description provided for @tsNoQTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không có câu hỏi nghe được trong buổi {name}'**
  String tsNoQTitle(String name);

  /// No description provided for @tsNoQBody.
  ///
  /// In vi, this message translates to:
  /// **'Có lời nói nhưng không khớp dấu hiệu câu hỏi nào.'**
  String get tsNoQBody;

  /// No description provided for @tsWholeProject.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án toàn nguồn'**
  String get tsWholeProject;

  /// No description provided for @tsSeeDropped.
  ///
  /// In vi, this message translates to:
  /// **'Xem đã loại ({count})'**
  String tsSeeDropped(int count);

  /// No description provided for @tsManualClip.
  ///
  /// In vi, this message translates to:
  /// **'Clip thủ công'**
  String get tsManualClip;

  /// No description provided for @tsReadyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Buổi {name} sẵn sàng duyệt'**
  String tsReadyTitle(String name);

  /// No description provided for @tsReview.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt đề xuất'**
  String get tsReview;

  /// No description provided for @tsOpenHighlight.
  ///
  /// In vi, this message translates to:
  /// **'Mở dự án highlight'**
  String get tsOpenHighlight;

  /// No description provided for @tsOpenLong.
  ///
  /// In vi, this message translates to:
  /// **'Mở bản talkshow dài'**
  String get tsOpenLong;

  /// No description provided for @tsOpenLive.
  ///
  /// In vi, this message translates to:
  /// **'Mở lại buổi live nguồn'**
  String get tsOpenLive;

  /// No description provided for @tsFromMedia.
  ///
  /// In vi, this message translates to:
  /// **'Tự dựng talkshow từ file này'**
  String get tsFromMedia;

  /// No description provided for @tsSharedMutes.
  ///
  /// In vi, this message translates to:
  /// **'Dự án khác của buổi này đã che {count} chỗ mà ở đây còn nghe thấy.'**
  String tsSharedMutes(int count);

  /// No description provided for @tsSharedTake.
  ///
  /// In vi, this message translates to:
  /// **'Che giống vậy'**
  String get tsSharedTake;

  /// No description provided for @tsSharedLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get tsSharedLater;

  /// No description provided for @tsSharedMenu.
  ///
  /// In vi, this message translates to:
  /// **'Che giống dự án khác của buổi này ({count})'**
  String tsSharedMenu(int count);

  /// No description provided for @tsOpenSource.
  ///
  /// In vi, this message translates to:
  /// **'Mở dự án toàn nguồn'**
  String get tsOpenSource;

  /// No description provided for @tsMadeNames.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo: {names}'**
  String tsMadeNames(String names);

  /// No description provided for @tsProjectGone.
  ///
  /// In vi, this message translates to:
  /// **'Dự án này không còn trong danh sách'**
  String get tsProjectGone;

  /// No description provided for @tsBarRunning.
  ///
  /// In vi, this message translates to:
  /// **'Phân tích buổi {name}: {percent}%'**
  String tsBarRunning(String name, int percent);

  /// No description provided for @tsBarReady.
  ///
  /// In vi, this message translates to:
  /// **'Buổi {name} sẵn sàng duyệt · {count} đề xuất'**
  String tsBarReady(String name, int count);

  /// No description provided for @tsBarNone.
  ///
  /// In vi, this message translates to:
  /// **'Buổi {name}: không có câu hỏi nào'**
  String tsBarNone(String name);

  /// No description provided for @tsBarFailed.
  ///
  /// In vi, this message translates to:
  /// **'Phân tích buổi {name} bị lỗi'**
  String tsBarFailed(String name);

  /// No description provided for @tsOpen.
  ///
  /// In vi, this message translates to:
  /// **'Mở'**
  String get tsOpen;

  /// No description provided for @tsRulesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quy tắc tự dựng'**
  String get tsRulesTitle;

  /// No description provided for @tsRulesNote.
  ///
  /// In vi, this message translates to:
  /// **'Dùng chung cho mọi buổi trên máy này. Buổi đã duyệt chỉ đổi khi bấm “Chạy lại bộ quy tắc”.'**
  String get tsRulesNote;

  /// No description provided for @tsRBrightness.
  ///
  /// In vi, this message translates to:
  /// **'Phân loại khung hình theo độ sáng'**
  String get tsRBrightness;

  /// No description provided for @tsRDark.
  ///
  /// In vi, this message translates to:
  /// **'Là nói chuyện khi độ sáng dưới'**
  String get tsRDark;

  /// No description provided for @tsRMin.
  ///
  /// In vi, this message translates to:
  /// **'Ngắn nhất (giây)'**
  String get tsRMin;

  /// No description provided for @tsRShort.
  ///
  /// In vi, this message translates to:
  /// **'Vào mục “Ngắn” khi dưới (giây)'**
  String get tsRShort;

  /// No description provided for @tsRMax.
  ///
  /// In vi, this message translates to:
  /// **'Gắn cờ dài khi quá (giây)'**
  String get tsRMax;

  /// No description provided for @tsRHead.
  ///
  /// In vi, this message translates to:
  /// **'Đệm trước chữ đầu (giây)'**
  String get tsRHead;

  /// No description provided for @tsRTail.
  ///
  /// In vi, this message translates to:
  /// **'Đệm sau chữ cuối (giây)'**
  String get tsRTail;

  /// No description provided for @tsRLimit.
  ///
  /// In vi, this message translates to:
  /// **'Giới hạn số clip chọn sẵn'**
  String get tsRLimit;

  /// No description provided for @tsRLimitN.
  ///
  /// In vi, this message translates to:
  /// **'Nhiều nhất'**
  String get tsRLimitN;

  /// No description provided for @tsRCrop.
  ///
  /// In vi, this message translates to:
  /// **'Khung cắt cho nguồn ngang rộng hơn 16:9'**
  String get tsRCrop;

  /// No description provided for @tsRCropAuto.
  ///
  /// In vi, this message translates to:
  /// **'Tự lấy 16:9 ở giữa'**
  String get tsRCropAuto;

  /// No description provided for @tsRCropHand.
  ///
  /// In vi, this message translates to:
  /// **'Giữ từ … đến … % chiều ngang'**
  String get tsRCropHand;

  /// No description provided for @tsRWords.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách từ'**
  String get tsRWords;

  /// No description provided for @tsRWordsNote.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi dòng một mục. Dấu * thay cho 0–3 từ.'**
  String get tsRWordsNote;

  /// No description provided for @tsRNames.
  ///
  /// In vi, this message translates to:
  /// **'Từ điển tên riêng'**
  String get tsRNames;

  /// No description provided for @tsRNamesNote.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi dòng: nghe được = viết đúng. Ví dụ: Bi Bô, Bi Bo = BiBo'**
  String get tsRNamesNote;

  /// No description provided for @tsRNamesBad.
  ///
  /// In vi, this message translates to:
  /// **'Dòng {line} chưa đúng dạng “nghe được = viết đúng”'**
  String tsRNamesBad(int line);

  /// No description provided for @tsROrder.
  ///
  /// In vi, this message translates to:
  /// **'Cần: ngắn nhất ≤ mục “Ngắn” ≤ gắn cờ dài'**
  String get tsROrder;

  /// No description provided for @tsRReset.
  ///
  /// In vi, this message translates to:
  /// **'Về mặc định'**
  String get tsRReset;

  /// No description provided for @tsRSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get tsRSave;

  /// No description provided for @tsWStrong.
  ///
  /// In vi, this message translates to:
  /// **'Dấu hiệu câu hỏi mạnh'**
  String get tsWStrong;

  /// No description provided for @tsWWeak.
  ///
  /// In vi, this message translates to:
  /// **'Dấu hiệu câu hỏi yếu'**
  String get tsWWeak;

  /// No description provided for @tsWLead.
  ///
  /// In vi, this message translates to:
  /// **'Chữ đầu câu bỏ đi'**
  String get tsWLead;

  /// No description provided for @tsWTrail.
  ///
  /// In vi, this message translates to:
  /// **'Chữ cuối bỏ đi'**
  String get tsWTrail;

  /// No description provided for @tsWAnswerEnd.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển sang chuyện khác (kết thúc câu trả lời)'**
  String get tsWAnswerEnd;

  /// No description provided for @tsWSong.
  ///
  /// In vi, this message translates to:
  /// **'Trả lời bằng bài hát'**
  String get tsWSong;

  /// No description provided for @tsWDrop.
  ///
  /// In vi, this message translates to:
  /// **'Tự loại (các từ cùng có mặt, nối bằng dấu +)'**
  String get tsWDrop;

  /// No description provided for @tsWSuggest.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý loại'**
  String get tsWSuggest;

  /// No description provided for @tsWPhone.
  ///
  /// In vi, this message translates to:
  /// **'Gọi điện'**
  String get tsWPhone;

  /// No description provided for @tsWEnd.
  ///
  /// In vi, this message translates to:
  /// **'Hết phần nói chuyện'**
  String get tsWEnd;

  /// No description provided for @tsWLong.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ ở bản dài'**
  String get tsWLong;

  /// No description provided for @tsProposals.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất highlight'**
  String get tsProposals;

  /// No description provided for @tsTabMain.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất {count}'**
  String tsTabMain(int count);

  /// No description provided for @tsTabShort.
  ///
  /// In vi, this message translates to:
  /// **'Ngắn {count}'**
  String tsTabShort(int count);

  /// No description provided for @tsTabDropped.
  ///
  /// In vi, this message translates to:
  /// **'Đã loại {count}'**
  String tsTabDropped(int count);

  /// No description provided for @tsTabShortTip.
  ///
  /// In vi, this message translates to:
  /// **'Ngắn — cân nhắc'**
  String get tsTabShortTip;

  /// No description provided for @tsFAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get tsFAll;

  /// No description provided for @tsFFlagged.
  ///
  /// In vi, this message translates to:
  /// **'Có cờ {count}'**
  String tsFFlagged(int count);

  /// No description provided for @tsFUnseen.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xem {count}'**
  String tsFUnseen(int count);

  /// No description provided for @tsPicked.
  ///
  /// In vi, this message translates to:
  /// **'Đã chọn {count} · tổng {length}'**
  String tsPicked(int count, String length);

  /// No description provided for @tsPickAll.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hết'**
  String get tsPickAll;

  /// No description provided for @tsPickNone.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ chọn hết'**
  String get tsPickNone;

  /// No description provided for @tsNoneHere.
  ///
  /// In vi, this message translates to:
  /// **'Không có mục nào'**
  String get tsNoneHere;

  /// No description provided for @tsNoneFilter.
  ///
  /// In vi, this message translates to:
  /// **'Không có mục nào khớp bộ lọc'**
  String get tsNoneFilter;

  /// No description provided for @tsRestore.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục'**
  String get tsRestore;

  /// No description provided for @tsFlOver.
  ///
  /// In vi, this message translates to:
  /// **'Dài hơn {length}'**
  String tsFlOver(String length);

  /// No description provided for @tsFlNext.
  ///
  /// In vi, this message translates to:
  /// **'Mép cuối chạm câu kế'**
  String get tsFlNext;

  /// No description provided for @tsFlSong.
  ///
  /// In vi, this message translates to:
  /// **'Trả lời bằng bài hát'**
  String get tsFlSong;

  /// No description provided for @tsFlUnclear.
  ///
  /// In vi, this message translates to:
  /// **'Câu hỏi không rõ'**
  String get tsFlUnclear;

  /// No description provided for @tsFlAnti.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý loại: anti-fan'**
  String get tsFlAnti;

  /// No description provided for @tsFlOne.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý loại: trả lời 1 câu'**
  String get tsFlOne;

  /// No description provided for @tsFlPhone.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý loại: gọi điện'**
  String get tsFlPhone;

  /// No description provided for @tsFlEdge.
  ///
  /// In vi, this message translates to:
  /// **'Mép ước lượng — nghe lại'**
  String get tsFlEdge;

  /// No description provided for @tsFlTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chữ dài — nên rút gọn'**
  String get tsFlTitle;

  /// No description provided for @tsFlCuts.
  ///
  /// In vi, this message translates to:
  /// **'{count} đoạn bỏ'**
  String tsFlCuts(int count);

  /// No description provided for @tsFlEdited.
  ///
  /// In vi, this message translates to:
  /// **'Đã chỉnh tay'**
  String get tsFlEdited;

  /// No description provided for @tsFlManual.
  ///
  /// In vi, this message translates to:
  /// **'Thủ công'**
  String get tsFlManual;

  /// No description provided for @tsFlNoTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có chữ tiêu đề'**
  String get tsFlNoTitle;

  /// No description provided for @tsFlStale.
  ///
  /// In vi, this message translates to:
  /// **'Không còn trong kết quả mới'**
  String get tsFlStale;

  /// No description provided for @tsFlLimit.
  ///
  /// In vi, this message translates to:
  /// **'Vượt giới hạn {count} clip'**
  String tsFlLimit(int count);

  /// No description provided for @tsWhyGame.
  ///
  /// In vi, this message translates to:
  /// **'Trong phần không nói chuyện'**
  String get tsWhyGame;

  /// No description provided for @tsWhyBefore.
  ///
  /// In vi, this message translates to:
  /// **'Trước câu hỏi đầu tiên'**
  String get tsWhyBefore;

  /// No description provided for @tsWhyAfter.
  ///
  /// In vi, this message translates to:
  /// **'Sau khi hết phần nói chuyện'**
  String get tsWhyAfter;

  /// No description provided for @tsWhyShort.
  ///
  /// In vi, this message translates to:
  /// **'Chat quá ngắn'**
  String get tsWhyShort;

  /// No description provided for @tsWhyRecruit.
  ///
  /// In vi, this message translates to:
  /// **'Câu hỏi tuyển dụng'**
  String get tsWhyRecruit;

  /// No description provided for @tsWhySong.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc không phải trả lời'**
  String get tsWhySong;

  /// No description provided for @tsWhyNoQ.
  ///
  /// In vi, this message translates to:
  /// **'Không có câu hỏi'**
  String get tsWhyNoQ;

  /// No description provided for @tsWhyOther.
  ///
  /// In vi, this message translates to:
  /// **'Bị quy tắc loại'**
  String get tsWhyOther;

  /// No description provided for @tsModeHl.
  ///
  /// In vi, this message translates to:
  /// **'Highlight 9:16'**
  String get tsModeHl;

  /// No description provided for @tsModeSrc.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn 16:9'**
  String get tsModeSrc;

  /// No description provided for @tsPiece.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn {n}/{count} · tự nhảy qua {cuts} đoạn bỏ'**
  String tsPiece(int n, int count, int cuts);

  /// No description provided for @tsBuilding.
  ///
  /// In vi, this message translates to:
  /// **'Đang dựng hình xem trước…'**
  String get tsBuilding;

  /// No description provided for @tsPreviewFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không xem trước được: {reason}'**
  String tsPreviewFailed(String reason);

  /// No description provided for @tsNoPicture.
  ///
  /// In vi, this message translates to:
  /// **'Máy này chưa xem trước được hình'**
  String get tsNoPicture;

  /// No description provided for @tsPlay.
  ///
  /// In vi, this message translates to:
  /// **'Phát / dừng'**
  String get tsPlay;

  /// No description provided for @tsToStart.
  ///
  /// In vi, this message translates to:
  /// **'Về đầu clip'**
  String get tsToStart;

  /// No description provided for @tsToEnd.
  ///
  /// In vi, this message translates to:
  /// **'Tới cuối clip'**
  String get tsToEnd;

  /// No description provided for @tsFrameBack.
  ///
  /// In vi, this message translates to:
  /// **'Lùi 1 khung'**
  String get tsFrameBack;

  /// No description provided for @tsFrameNext.
  ///
  /// In vi, this message translates to:
  /// **'Tới 1 khung'**
  String get tsFrameNext;

  /// No description provided for @tsPos.
  ///
  /// In vi, this message translates to:
  /// **'nguồn {time}'**
  String tsPos(String time);

  /// No description provided for @tsDetail.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất {n} / {count}'**
  String tsDetail(int n, int count);

  /// No description provided for @tsDetailNone.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một đề xuất để xem, hoặc đặt I và O trên nguồn để tạo clip thủ công.'**
  String get tsDetailNone;

  /// No description provided for @tsPrev.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất trước'**
  String get tsPrev;

  /// No description provided for @tsNext.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất kế'**
  String get tsNext;

  /// No description provided for @tsTitleLabel.
  ///
  /// In vi, this message translates to:
  /// **'Chữ câu hỏi trên màn hình'**
  String get tsTitleLabel;

  /// No description provided for @tsTitleHint.
  ///
  /// In vi, this message translates to:
  /// **'Để trống nếu chưa có'**
  String get tsTitleHint;

  /// No description provided for @tsTitleReset.
  ///
  /// In vi, this message translates to:
  /// **'Về đề xuất'**
  String get tsTitleReset;

  /// No description provided for @tsTitleAuto.
  ///
  /// In vi, this message translates to:
  /// **'Lấy câu hỏi trong đoạn'**
  String get tsTitleAuto;

  /// No description provided for @tsTitleNone.
  ///
  /// In vi, this message translates to:
  /// **'Không nghe thấy câu hỏi nào trong đoạn này'**
  String get tsTitleNone;

  /// No description provided for @tsHeard.
  ///
  /// In vi, this message translates to:
  /// **'Nghe được: “{text}”'**
  String tsHeard(String text);

  /// No description provided for @tsEdgeStart.
  ///
  /// In vi, this message translates to:
  /// **'Mép đầu'**
  String get tsEdgeStart;

  /// No description provided for @tsEdgeEnd.
  ///
  /// In vi, this message translates to:
  /// **'Mép cuối'**
  String get tsEdgeEnd;

  /// No description provided for @tsEdgeBad.
  ///
  /// In vi, this message translates to:
  /// **'Nhập giờ dạng 0:44:05.240'**
  String get tsEdgeBad;

  /// No description provided for @tsMinus10.
  ///
  /// In vi, this message translates to:
  /// **'Lùi 10 ms'**
  String get tsMinus10;

  /// No description provided for @tsPlus10.
  ///
  /// In vi, this message translates to:
  /// **'Tiến 10 ms'**
  String get tsPlus10;

  /// No description provided for @tsHear.
  ///
  /// In vi, this message translates to:
  /// **'Nghe quanh mép'**
  String get tsHear;

  /// No description provided for @tsAtPlayhead.
  ///
  /// In vi, this message translates to:
  /// **'Đặt tại con chạy'**
  String get tsAtPlayhead;

  /// No description provided for @tsCuts.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn bỏ ({count})'**
  String tsCuts(int count);

  /// No description provided for @tsCutsHint.
  ///
  /// In vi, this message translates to:
  /// **'Kéo chọn trên sóng âm rồi bấm Del để bỏ một đoạn.'**
  String get tsCutsHint;

  /// No description provided for @tsCutDonate.
  ///
  /// In vi, this message translates to:
  /// **'đọc donate khác'**
  String get tsCutDonate;

  /// No description provided for @tsCutSide.
  ///
  /// In vi, this message translates to:
  /// **'câu hỏi phụ'**
  String get tsCutSide;

  /// No description provided for @tsCutReplay.
  ///
  /// In vi, this message translates to:
  /// **'đọc lại donate'**
  String get tsCutReplay;

  /// No description provided for @tsCutHand.
  ///
  /// In vi, this message translates to:
  /// **'bỏ tay'**
  String get tsCutHand;

  /// No description provided for @tsCutRemove.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ đoạn này khỏi danh sách'**
  String get tsCutRemove;

  /// No description provided for @tsCutDo.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ đoạn đang chọn'**
  String get tsCutDo;

  /// No description provided for @tsCutAdded.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm đoạn bỏ {seconds} s · clip còn {length}'**
  String tsCutAdded(String seconds, String length);

  /// No description provided for @tsLength.
  ///
  /// In vi, this message translates to:
  /// **'Thời lượng'**
  String get tsLength;

  /// No description provided for @tsLengthNote.
  ///
  /// In vi, this message translates to:
  /// **'{source} nguồn − {cut} s bỏ'**
  String tsLengthNote(String source, String cut);

  /// No description provided for @tsRemoveManual.
  ///
  /// In vi, this message translates to:
  /// **'Xoá clip thủ công'**
  String get tsRemoveManual;

  /// No description provided for @tsManualAdded.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm clip thủ công · {length}'**
  String tsManualAdded(String length);

  /// No description provided for @tsMarkIn.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt đầu clip tại {time}. Tới cuối đoạn rồi bấm O.'**
  String tsMarkIn(String time);

  /// No description provided for @tsMarkOut.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt cuối clip tại {time}. Tới đầu đoạn rồi bấm I.'**
  String tsMarkOut(String time);

  /// No description provided for @tsWholeLive.
  ///
  /// In vi, this message translates to:
  /// **'Cả buổi'**
  String get tsWholeLive;

  /// No description provided for @tsTierDetail.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết'**
  String get tsTierDetail;

  /// No description provided for @tsTalk.
  ///
  /// In vi, this message translates to:
  /// **'Nói chuyện'**
  String get tsTalk;

  /// No description provided for @tsGame.
  ///
  /// In vi, this message translates to:
  /// **'Không nói chuyện'**
  String get tsGame;

  /// No description provided for @tsTalkRange.
  ///
  /// In vi, this message translates to:
  /// **'Phần nói chuyện chính {start} → {end}'**
  String tsTalkRange(String start, String end);

  /// No description provided for @tsTalkRangeNote.
  ///
  /// In vi, this message translates to:
  /// **'Kéo ngoặc để sửa. Dùng cho bản talkshow dài.'**
  String get tsTalkRangeNote;

  /// No description provided for @tsNoTalk.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy đoạn khung hình tối nào nên cả buổi được coi là nói chuyện.'**
  String get tsNoTalk;

  /// No description provided for @tsSnap.
  ///
  /// In vi, this message translates to:
  /// **'Mép không cắt chữ'**
  String get tsSnap;

  /// No description provided for @tsZoomIn.
  ///
  /// In vi, this message translates to:
  /// **'Phóng to'**
  String get tsZoomIn;

  /// No description provided for @tsZoomOut.
  ///
  /// In vi, this message translates to:
  /// **'Thu nhỏ'**
  String get tsZoomOut;

  /// No description provided for @tsZoomClip.
  ///
  /// In vi, this message translates to:
  /// **'Vừa clip'**
  String get tsZoomClip;

  /// No description provided for @tsPadStart.
  ///
  /// In vi, this message translates to:
  /// **'trước chữ đầu “{word}” {seconds} s'**
  String tsPadStart(String word, String seconds);

  /// No description provided for @tsPadEnd.
  ///
  /// In vi, this message translates to:
  /// **'sau chữ cuối “{word}” {seconds} s'**
  String tsPadEnd(String word, String seconds);

  /// No description provided for @tsGapNext.
  ///
  /// In vi, this message translates to:
  /// **'cách chữ sau {seconds} s'**
  String tsGapNext(String seconds);

  /// No description provided for @tsCutsWord.
  ///
  /// In vi, this message translates to:
  /// **'Mép đang cắt vào chữ “{word}”'**
  String tsCutsWord(String word);

  /// No description provided for @tsTouches.
  ///
  /// In vi, this message translates to:
  /// **'Mép cuối rơi vào câu hỏi kế tiếp.'**
  String get tsTouches;

  /// No description provided for @tsMoveBefore.
  ///
  /// In vi, this message translates to:
  /// **'Dời về trước “{word}”'**
  String tsMoveBefore(String word);

  /// No description provided for @tsMoveAfter.
  ///
  /// In vi, this message translates to:
  /// **'Dời ra sau “{word}”'**
  String tsMoveAfter(String word);

  /// No description provided for @tsNoWords.
  ///
  /// In vi, this message translates to:
  /// **'Không có chữ nào quanh đây'**
  String get tsNoWords;

  /// No description provided for @tsGone.
  ///
  /// In vi, this message translates to:
  /// **'Kết quả phân tích của buổi này đã bị xoá khỏi kho. Phân tích lại để xem chữ và sóng âm; các chỉnh sửa của bạn được giữ.'**
  String get tsGone;

  /// No description provided for @tsAgain.
  ///
  /// In vi, this message translates to:
  /// **'Phân tích lại'**
  String get tsAgain;

  /// No description provided for @tsNarrow.
  ///
  /// In vi, this message translates to:
  /// **'Mở rộng cửa sổ để duyệt'**
  String get tsNarrow;

  /// No description provided for @tsPaneList.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách'**
  String get tsPaneList;

  /// No description provided for @tsPaneDetail.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết'**
  String get tsPaneDetail;

  /// No description provided for @tsRerun.
  ///
  /// In vi, this message translates to:
  /// **'Chạy lại bộ quy tắc…'**
  String get tsRerun;

  /// No description provided for @tsRerunTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chạy lại bộ quy tắc'**
  String get tsRerunTitle;

  /// No description provided for @tsRerunBody.
  ///
  /// In vi, this message translates to:
  /// **'Áp trên kết quả phân tích đã lưu, không phân tích lại nguồn. Là một bước hoàn tác.'**
  String get tsRerunBody;

  /// No description provided for @tsRerunEdited.
  ///
  /// In vi, this message translates to:
  /// **'{count} đề xuất bạn đã chỉnh tay'**
  String tsRerunEdited(int count);

  /// No description provided for @tsRerunKeep.
  ///
  /// In vi, this message translates to:
  /// **'Giữ bản đã chỉnh (khuyên dùng)'**
  String get tsRerunKeep;

  /// No description provided for @tsRerunReplace.
  ///
  /// In vi, this message translates to:
  /// **'Thay bằng kết quả mới'**
  String get tsRerunReplace;

  /// No description provided for @tsRerunManual.
  ///
  /// In vi, this message translates to:
  /// **'Clip thủ công luôn được giữ.'**
  String get tsRerunManual;

  /// No description provided for @tsRerunDo.
  ///
  /// In vi, this message translates to:
  /// **'Chạy lại'**
  String get tsRerunDo;

  /// No description provided for @tsRerunDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã chạy lại: {count} đề xuất'**
  String tsRerunDone(int count);

  /// No description provided for @tsCreate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án ({count})'**
  String tsCreate(int count);

  /// No description provided for @tsCreateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án từ buổi {name}'**
  String tsCreateTitle(String name);

  /// No description provided for @tsCreateHl.
  ///
  /// In vi, this message translates to:
  /// **'Highlight 9:16 · {name}'**
  String tsCreateHl(String name);

  /// No description provided for @tsCreateHlNote.
  ///
  /// In vi, this message translates to:
  /// **'{count} clip · tổng {length} · 1080×1920 30 fps · chữ tiêu đề và phụ đề theo mẫu highlight'**
  String tsCreateHlNote(int count, String length);

  /// No description provided for @tsCreateLong.
  ///
  /// In vi, this message translates to:
  /// **'Talkshow dài 16:9 · {name}'**
  String tsCreateLong(String name);

  /// No description provided for @tsCreateLongNote.
  ///
  /// In vi, this message translates to:
  /// **'{start} → {end} · còn {length} sau khi bỏ phần không nói chuyện, đoạn đọc mật khẩu, chờ và gọi điện · không có chữ'**
  String tsCreateLongNote(String start, String end, String length);

  /// No description provided for @tsCreateNoHl.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn đề xuất nào'**
  String get tsCreateNoHl;

  /// No description provided for @tsCreateNoLong.
  ///
  /// In vi, this message translates to:
  /// **'Không có phần nói chuyện để dựng bản dài'**
  String get tsCreateNoLong;

  /// No description provided for @tsCreateMany.
  ///
  /// In vi, this message translates to:
  /// **'Một dự án chứa tối đa {count} clip. Bỏ chọn bớt.'**
  String tsCreateMany(int count);

  /// No description provided for @tsCreateUnseen.
  ///
  /// In vi, this message translates to:
  /// **'{count} đề xuất có cờ chưa xem'**
  String tsCreateUnseen(int count);

  /// No description provided for @tsCreateSee.
  ///
  /// In vi, this message translates to:
  /// **'Xem các mục này'**
  String get tsCreateSee;

  /// No description provided for @tsCreateTaken.
  ///
  /// In vi, this message translates to:
  /// **'{wanted} đã có → sẽ dùng {name}'**
  String tsCreateTaken(String wanted, String name);

  /// No description provided for @tsCreateUntitled.
  ///
  /// In vi, this message translates to:
  /// **'{count} clip thủ công chưa có chữ → app tự tìm câu hỏi trong đoạn khi tạo (không chặn)'**
  String tsCreateUntitled(int count);

  /// No description provided for @tsCreateCopy.
  ///
  /// In vi, this message translates to:
  /// **'Không chép media, dùng nguồn gốc'**
  String get tsCreateCopy;

  /// No description provided for @tsCreateScan.
  ///
  /// In vi, this message translates to:
  /// **'Lần đầu mở dự án highlight, app tự quét từ tục rồi mở phần duyệt — không tự áp dụng.'**
  String get tsCreateScan;

  /// No description provided for @tsCreateDo.
  ///
  /// In vi, this message translates to:
  /// **'Tạo {count} dự án'**
  String tsCreateDo(int count);

  /// No description provided for @tsCreating.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo dự án…'**
  String get tsCreating;

  /// No description provided for @tsDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo {count} dự án'**
  String tsDone(int count);

  /// No description provided for @tsDoneHl.
  ///
  /// In vi, this message translates to:
  /// **'{name} · {count} clip highlight'**
  String tsDoneHl(String name, int count);

  /// No description provided for @tsDoneLong.
  ///
  /// In vi, this message translates to:
  /// **'{name} · {length} · 16:9'**
  String tsDoneLong(String name, String length);

  /// No description provided for @tsDoneRenamed.
  ///
  /// In vi, this message translates to:
  /// **'Tên đã đổi vì trùng: {wanted} → {name}'**
  String tsDoneRenamed(String wanted, String name);

  /// No description provided for @tsDoneUntitled.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có chữ tiêu đề: {codes}'**
  String tsDoneUntitled(String codes);

  /// No description provided for @tsDoneBack.
  ///
  /// In vi, this message translates to:
  /// **'Về danh sách buổi'**
  String get tsDoneBack;

  /// No description provided for @tsCreateError.
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được dự án: {reason}'**
  String tsCreateError(String reason);

  /// No description provided for @tsSaveError.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được thay đổi vào ổ đĩa. App sẽ thử lại ở lần sửa kế tiếp.'**
  String get tsSaveError;

  /// No description provided for @tsKeys.
  ///
  /// In vi, this message translates to:
  /// **'Phím tắt'**
  String get tsKeys;

  /// No description provided for @tsKeysBody.
  ///
  /// In vi, this message translates to:
  /// **'↑ ↓ đổi đề xuất · X chọn/bỏ · Space phát · ← → 1 khung (Shift 1 giây) · I O đặt mép · E đổi mép · Alt ← → 10 ms (Alt Shift 50 ms) · P nghe mép · Del đoạn bỏ · F2 sửa chữ · Mod Enter tạo dự án'**
  String get tsKeysBody;

  /// No description provided for @tsCutSong.
  ///
  /// In vi, this message translates to:
  /// **'nhạc'**
  String get tsCutSong;

  /// No description provided for @parts.
  ///
  /// In vi, this message translates to:
  /// **'Phần'**
  String get parts;

  /// No description provided for @partOne.
  ///
  /// In vi, this message translates to:
  /// **'Phần'**
  String get partOne;

  /// No description provided for @partN.
  ///
  /// In vi, this message translates to:
  /// **'Phần {n}'**
  String partN(String n);

  /// No description provided for @partSplit.
  ///
  /// In vi, this message translates to:
  /// **'Chia phần tại playhead'**
  String get partSplit;

  /// No description provided for @partSplitHint.
  ///
  /// In vi, this message translates to:
  /// **'Cắt bản dài thành hai phần, mỗi phần xuất một file. Timeline giữ nguyên.'**
  String get partSplitHint;

  /// No description provided for @partMerge.
  ///
  /// In vi, this message translates to:
  /// **'Gộp vào phần trước'**
  String get partMerge;

  /// No description provided for @partMergeNext.
  ///
  /// In vi, this message translates to:
  /// **'Gộp vào phần sau'**
  String get partMergeNext;

  /// No description provided for @partSource.
  ///
  /// In vi, this message translates to:
  /// **'nguồn {range}'**
  String partSource(String range);

  /// No description provided for @partSourceLabel.
  ///
  /// In vi, this message translates to:
  /// **'Trong nguồn'**
  String get partSourceLabel;

  /// No description provided for @partCodeHint.
  ///
  /// In vi, this message translates to:
  /// **'Số theo thứ tự các phần'**
  String get partCodeHint;

  /// No description provided for @partExportOne.
  ///
  /// In vi, this message translates to:
  /// **'Xuất phần này'**
  String get partExportOne;

  /// No description provided for @partTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi phần phải dài ít nhất 1 giây: dời playhead ra xa chỗ chia'**
  String get partTooShort;

  /// No description provided for @partHasSubclips.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang có clip con nên không chia phần được'**
  String get partHasSubclips;

  /// No description provided for @exportParts.
  ///
  /// In vi, this message translates to:
  /// **'Các phần ({count})'**
  String exportParts(String count);

  /// No description provided for @exportNParts.
  ///
  /// In vi, this message translates to:
  /// **'Xuất {count} phần'**
  String exportNParts(String count);

  /// No description provided for @thTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thumbnail'**
  String get thTitle;

  /// No description provided for @thOpenTip.
  ///
  /// In vi, this message translates to:
  /// **'Làm thumbnail cho dự án này'**
  String get thOpenTip;

  /// No description provided for @thFromMedia.
  ///
  /// In vi, this message translates to:
  /// **'Làm thumbnail'**
  String get thFromMedia;

  /// No description provided for @thFromMediaAsk.
  ///
  /// In vi, this message translates to:
  /// **'Video này đang nằm trong dự án đang mở. Làm thumbnail ở đâu?'**
  String get thFromMediaAsk;

  /// No description provided for @thHere.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đang mở'**
  String get thHere;

  /// No description provided for @thNewProject.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án mới'**
  String get thNewProject;

  /// No description provided for @thPart.
  ///
  /// In vi, this message translates to:
  /// **'Thumbnail của phần này'**
  String get thPart;

  /// No description provided for @thPartName.
  ///
  /// In vi, this message translates to:
  /// **'Phần {n}'**
  String thPartName(String n);

  /// No description provided for @thBack.
  ///
  /// In vi, this message translates to:
  /// **'Dự án'**
  String get thBack;

  /// No description provided for @thVariants.
  ///
  /// In vi, this message translates to:
  /// **'Phương án'**
  String get thVariants;

  /// No description provided for @thVariantName.
  ///
  /// In vi, this message translates to:
  /// **'Phương án {n}'**
  String thVariantName(String n);

  /// No description provided for @thCopyName.
  ///
  /// In vi, this message translates to:
  /// **'{n} (bản sao)'**
  String thCopyName(String n);

  /// No description provided for @thAddVariant.
  ///
  /// In vi, this message translates to:
  /// **'Thêm phương án trống'**
  String get thAddVariant;

  /// No description provided for @thVariantsFull.
  ///
  /// In vi, this message translates to:
  /// **'Đã đủ 12 phương án'**
  String get thVariantsFull;

  /// No description provided for @thLayersFull.
  ///
  /// In vi, this message translates to:
  /// **'Đã đủ 20 lớp trong phương án này'**
  String get thLayersFull;

  /// No description provided for @thChoose.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu đã chọn'**
  String get thChoose;

  /// No description provided for @thDuplicate.
  ///
  /// In vi, this message translates to:
  /// **'Nhân bản'**
  String get thDuplicate;

  /// No description provided for @thRename.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên'**
  String get thRename;

  /// No description provided for @thDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get thDelete;

  /// No description provided for @thTemplates.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu bố cục'**
  String get thTemplates;

  /// No description provided for @thTemplateApply.
  ///
  /// In vi, this message translates to:
  /// **'Áp cho phương án này'**
  String get thTemplateApply;

  /// No description provided for @thTemplateNew.
  ///
  /// In vi, this message translates to:
  /// **'Tạo phương án mới'**
  String get thTemplateNew;

  /// No description provided for @thTemplateSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu thành mẫu…'**
  String get thTemplateSave;

  /// No description provided for @thTemplateSaveTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lưu phương án thành mẫu'**
  String get thTemplateSaveTitle;

  /// No description provided for @thTemplateSaveHint.
  ///
  /// In vi, this message translates to:
  /// **'Khung hình và chữ thành chỗ trống để điền lại. Logo và hình khối được giữ.'**
  String get thTemplateSaveHint;

  /// No description provided for @thTemplateKeepText.
  ///
  /// In vi, this message translates to:
  /// **'Giữ nguyên chữ'**
  String get thTemplateKeepText;

  /// No description provided for @thTemplateName.
  ///
  /// In vi, this message translates to:
  /// **'Tên mẫu'**
  String get thTemplateName;

  /// No description provided for @thTemplateNameTaken.
  ///
  /// In vi, this message translates to:
  /// **'Tên này đã có'**
  String get thTemplateNameTaken;

  /// No description provided for @thTemplateDeleteAsk.
  ///
  /// In vi, this message translates to:
  /// **'Xoá mẫu “{n}”? Không khôi phục được. Các phương án đã làm từ mẫu vẫn còn.'**
  String thTemplateDeleteAsk(String n);

  /// No description provided for @thTemplateBlank.
  ///
  /// In vi, this message translates to:
  /// **'Khung trống {n}'**
  String thTemplateBlank(String n);

  /// No description provided for @thCreator.
  ///
  /// In vi, this message translates to:
  /// **'Creator'**
  String get thCreator;

  /// No description provided for @thAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get thAll;

  /// No description provided for @thNoTemplates.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mẫu cho {n}. Lưu phương án hiện tại thành mẫu.'**
  String thNoTemplates(String n);

  /// No description provided for @thAuto.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý tự động · Sắp có'**
  String get thAuto;

  /// No description provided for @thEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có phương án nào'**
  String get thEmptyTitle;

  /// No description provided for @thEmptyText.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một mẫu bên dưới hoặc bắt đầu với khung trống.'**
  String get thEmptyText;

  /// No description provided for @thStartBlank.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu trống'**
  String get thStartBlank;

  /// No description provided for @thTooNew.
  ///
  /// In vi, this message translates to:
  /// **'Bộ thumbnail này do bản app mới hơn tạo. Cập nhật app để mở.'**
  String get thTooNew;

  /// No description provided for @thAddText.
  ///
  /// In vi, this message translates to:
  /// **'Chữ'**
  String get thAddText;

  /// No description provided for @thAddImage.
  ///
  /// In vi, this message translates to:
  /// **'Logo / ảnh'**
  String get thAddImage;

  /// No description provided for @thAddShape.
  ///
  /// In vi, this message translates to:
  /// **'Hình khối'**
  String get thAddShape;

  /// No description provided for @thShapeRect.
  ///
  /// In vi, this message translates to:
  /// **'Hình chữ nhật'**
  String get thShapeRect;

  /// No description provided for @thShapeRound.
  ///
  /// In vi, this message translates to:
  /// **'Bo góc'**
  String get thShapeRound;

  /// No description provided for @thShapeEllipse.
  ///
  /// In vi, this message translates to:
  /// **'Hình tròn'**
  String get thShapeEllipse;

  /// No description provided for @thNewText.
  ///
  /// In vi, this message translates to:
  /// **'Nhập câu chữ'**
  String get thNewText;

  /// No description provided for @thSnap.
  ///
  /// In vi, this message translates to:
  /// **'Hút vào cạnh và tâm (giữ Alt để tạm tắt)'**
  String get thSnap;

  /// No description provided for @thGrid.
  ///
  /// In vi, this message translates to:
  /// **'Lưới căn'**
  String get thGrid;

  /// No description provided for @thCovered.
  ///
  /// In vi, this message translates to:
  /// **'Vùng hay bị che'**
  String get thCovered;

  /// No description provided for @thCoveredTime.
  ///
  /// In vi, this message translates to:
  /// **'Thời lượng video'**
  String get thCoveredTime;

  /// No description provided for @thEmptyPhoto.
  ///
  /// In vi, this message translates to:
  /// **'Chọn khung hình'**
  String get thEmptyPhoto;

  /// No description provided for @thEmptyWords.
  ///
  /// In vi, this message translates to:
  /// **'Nhập câu chữ'**
  String get thEmptyWords;

  /// No description provided for @thLayers.
  ///
  /// In vi, this message translates to:
  /// **'Lớp'**
  String get thLayers;

  /// No description provided for @thLayerPhoto.
  ///
  /// In vi, this message translates to:
  /// **'Khung hình'**
  String get thLayerPhoto;

  /// No description provided for @thLayerPerson.
  ///
  /// In vi, this message translates to:
  /// **'Người'**
  String get thLayerPerson;

  /// No description provided for @thLayerImage.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh'**
  String get thLayerImage;

  /// No description provided for @thLayerShape.
  ///
  /// In vi, this message translates to:
  /// **'Hình khối'**
  String get thLayerShape;

  /// No description provided for @thLayerFade.
  ///
  /// In vi, this message translates to:
  /// **'Dải tối'**
  String get thLayerFade;

  /// No description provided for @thLayerText.
  ///
  /// In vi, this message translates to:
  /// **'Chữ'**
  String get thLayerText;

  /// No description provided for @thHide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn / hiện'**
  String get thHide;

  /// No description provided for @thLock.
  ///
  /// In vi, this message translates to:
  /// **'Khoá'**
  String get thLock;

  /// No description provided for @thUnlock.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá'**
  String get thUnlock;

  /// No description provided for @thUp.
  ///
  /// In vi, this message translates to:
  /// **'Lên một lớp'**
  String get thUp;

  /// No description provided for @thDown.
  ///
  /// In vi, this message translates to:
  /// **'Xuống một lớp'**
  String get thDown;

  /// No description provided for @thTop.
  ///
  /// In vi, this message translates to:
  /// **'Lên trên cùng'**
  String get thTop;

  /// No description provided for @thBottom.
  ///
  /// In vi, this message translates to:
  /// **'Xuống dưới cùng'**
  String get thBottom;

  /// No description provided for @thNothing.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một lớp để sửa, hoặc chỉnh nền bên dưới.'**
  String get thNothing;

  /// No description provided for @thPlace.
  ///
  /// In vi, this message translates to:
  /// **'Vị trí và kích thước'**
  String get thPlace;

  /// No description provided for @thWidth.
  ///
  /// In vi, this message translates to:
  /// **'Rộng'**
  String get thWidth;

  /// No description provided for @thHeight.
  ///
  /// In vi, this message translates to:
  /// **'Cao'**
  String get thHeight;

  /// No description provided for @thRatio.
  ///
  /// In vi, this message translates to:
  /// **'Khoá tỉ lệ'**
  String get thRatio;

  /// No description provided for @thScale.
  ///
  /// In vi, this message translates to:
  /// **'Cỡ'**
  String get thScale;

  /// No description provided for @thRotate.
  ///
  /// In vi, this message translates to:
  /// **'Góc xoay'**
  String get thRotate;

  /// No description provided for @thOpacity.
  ///
  /// In vi, this message translates to:
  /// **'Độ đậm'**
  String get thOpacity;

  /// No description provided for @thFlipX.
  ///
  /// In vi, this message translates to:
  /// **'Lật ngang'**
  String get thFlipX;

  /// No description provided for @thFlipY.
  ///
  /// In vi, this message translates to:
  /// **'Lật dọc'**
  String get thFlipY;

  /// No description provided for @thCrop.
  ///
  /// In vi, this message translates to:
  /// **'Cắt xén'**
  String get thCrop;

  /// No description provided for @thLeft.
  ///
  /// In vi, this message translates to:
  /// **'Trái'**
  String get thLeft;

  /// No description provided for @thRight.
  ///
  /// In vi, this message translates to:
  /// **'Phải'**
  String get thRight;

  /// No description provided for @thTopSide.
  ///
  /// In vi, this message translates to:
  /// **'Trên'**
  String get thTopSide;

  /// No description provided for @thBottomSide.
  ///
  /// In vi, this message translates to:
  /// **'Dưới'**
  String get thBottomSide;

  /// No description provided for @thFadeEdges.
  ///
  /// In vi, this message translates to:
  /// **'Mờ dần mép'**
  String get thFadeEdges;

  /// No description provided for @thUpscaled.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh có thể bị vỡ: đang phóng quá 2 lần cỡ gốc'**
  String get thUpscaled;

  /// No description provided for @thFrameLost.
  ///
  /// In vi, this message translates to:
  /// **'Không đổi khung được: file nguồn không còn ở chỗ cũ'**
  String get thFrameLost;

  /// No description provided for @thContent.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung'**
  String get thContent;

  /// No description provided for @thWordColours.
  ///
  /// In vi, this message translates to:
  /// **'Màu từng từ'**
  String get thWordColours;

  /// No description provided for @thWordHint.
  ///
  /// In vi, this message translates to:
  /// **'Bấm vào từ để đổi màu riêng'**
  String get thWordHint;

  /// No description provided for @thWordReset.
  ///
  /// In vi, this message translates to:
  /// **'Về màu chung'**
  String get thWordReset;

  /// No description provided for @thFont.
  ///
  /// In vi, this message translates to:
  /// **'Font chữ'**
  String get thFont;

  /// No description provided for @thFontMissing.
  ///
  /// In vi, this message translates to:
  /// **'Máy này không có font này, đang dùng font của app'**
  String get thFontMissing;

  /// No description provided for @thFontSearch.
  ///
  /// In vi, this message translates to:
  /// **'Tìm font'**
  String get thFontSearch;

  /// No description provided for @thSize.
  ///
  /// In vi, this message translates to:
  /// **'Cỡ chữ'**
  String get thSize;

  /// No description provided for @thUpper.
  ///
  /// In vi, this message translates to:
  /// **'In hoa'**
  String get thUpper;

  /// No description provided for @thAlignLeft.
  ///
  /// In vi, this message translates to:
  /// **'Căn trái'**
  String get thAlignLeft;

  /// No description provided for @thAlignCenter.
  ///
  /// In vi, this message translates to:
  /// **'Căn giữa'**
  String get thAlignCenter;

  /// No description provided for @thAlignRight.
  ///
  /// In vi, this message translates to:
  /// **'Căn phải'**
  String get thAlignRight;

  /// No description provided for @thColour.
  ///
  /// In vi, this message translates to:
  /// **'Màu'**
  String get thColour;

  /// No description provided for @thGradient.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển màu'**
  String get thGradient;

  /// No description provided for @thAngle.
  ///
  /// In vi, this message translates to:
  /// **'Hướng'**
  String get thAngle;

  /// No description provided for @thOutline.
  ///
  /// In vi, this message translates to:
  /// **'Viền'**
  String get thOutline;

  /// No description provided for @thShadow.
  ///
  /// In vi, this message translates to:
  /// **'Bóng mềm'**
  String get thShadow;

  /// No description provided for @thBlock.
  ///
  /// In vi, this message translates to:
  /// **'Bóng khối'**
  String get thBlock;

  /// No description provided for @thPlate.
  ///
  /// In vi, this message translates to:
  /// **'Nền chữ'**
  String get thPlate;

  /// No description provided for @thBlur.
  ///
  /// In vi, this message translates to:
  /// **'Độ nhoè'**
  String get thBlur;

  /// No description provided for @thRadius.
  ///
  /// In vi, this message translates to:
  /// **'Bo góc'**
  String get thRadius;

  /// No description provided for @thPad.
  ///
  /// In vi, this message translates to:
  /// **'Lề'**
  String get thPad;

  /// No description provided for @thLineHeight.
  ///
  /// In vi, this message translates to:
  /// **'Dòng'**
  String get thLineHeight;

  /// No description provided for @thSpacing.
  ///
  /// In vi, this message translates to:
  /// **'Giãn chữ'**
  String get thSpacing;

  /// No description provided for @thCurve.
  ///
  /// In vi, this message translates to:
  /// **'Độ cong'**
  String get thCurve;

  /// No description provided for @thSameWidth.
  ///
  /// In vi, this message translates to:
  /// **'Các dòng cùng bề rộng'**
  String get thSameWidth;

  /// No description provided for @thBox.
  ///
  /// In vi, this message translates to:
  /// **'Hộp chữ'**
  String get thBox;

  /// No description provided for @thBoxFree.
  ///
  /// In vi, this message translates to:
  /// **'Tự do'**
  String get thBoxFree;

  /// No description provided for @thBoxWrap.
  ///
  /// In vi, this message translates to:
  /// **'Tự xuống dòng'**
  String get thBoxWrap;

  /// No description provided for @thBoxShrink.
  ///
  /// In vi, this message translates to:
  /// **'Thu vừa khung'**
  String get thBoxShrink;

  /// No description provided for @thBadWord.
  ///
  /// In vi, this message translates to:
  /// **'Có từ trong danh sách từ cấm'**
  String get thBadWord;

  /// No description provided for @thCover.
  ///
  /// In vi, this message translates to:
  /// **'Che thành “piu”'**
  String get thCover;

  /// No description provided for @thIgnore.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get thIgnore;

  /// No description provided for @thBackground.
  ///
  /// In vi, this message translates to:
  /// **'Nền'**
  String get thBackground;

  /// No description provided for @thBgColour.
  ///
  /// In vi, this message translates to:
  /// **'Màu'**
  String get thBgColour;

  /// No description provided for @thBgGradient.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển màu'**
  String get thBgGradient;

  /// No description provided for @thBgImage.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh'**
  String get thBgImage;

  /// No description provided for @thBgBlur.
  ///
  /// In vi, this message translates to:
  /// **'Mờ ảnh chính'**
  String get thBgBlur;

  /// No description provided for @thPickImage.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh…'**
  String get thPickImage;

  /// No description provided for @thFrames.
  ///
  /// In vi, this message translates to:
  /// **'Lấy khung hình'**
  String get thFrames;

  /// No description provided for @thRaw.
  ///
  /// In vi, this message translates to:
  /// **'Khung gốc'**
  String get thRaw;

  /// No description provided for @thRawTip.
  ///
  /// In vi, this message translates to:
  /// **'Hình của video gốc, đúng độ phân giải, không chữ và phụ đề'**
  String get thRawTip;

  /// No description provided for @thBuilt.
  ///
  /// In vi, this message translates to:
  /// **'Khung đã dựng'**
  String get thBuilt;

  /// No description provided for @thBuiltTip.
  ///
  /// In vi, this message translates to:
  /// **'Đúng như khung xem trước, có chữ, phụ đề và bố cục'**
  String get thBuiltTip;

  /// No description provided for @thVideo.
  ///
  /// In vi, this message translates to:
  /// **'Video'**
  String get thVideo;

  /// No description provided for @thNoVideo.
  ///
  /// In vi, this message translates to:
  /// **'Dự án chưa có video nào để lấy khung hình'**
  String get thNoVideo;

  /// No description provided for @thFrameBack.
  ///
  /// In vi, this message translates to:
  /// **'Lùi 1 khung'**
  String get thFrameBack;

  /// No description provided for @thFrameNext.
  ///
  /// In vi, this message translates to:
  /// **'Tới 1 khung'**
  String get thFrameNext;

  /// No description provided for @thSecondBack.
  ///
  /// In vi, this message translates to:
  /// **'Lùi 1 giây'**
  String get thSecondBack;

  /// No description provided for @thSecondNext.
  ///
  /// In vi, this message translates to:
  /// **'Tới 1 giây'**
  String get thSecondNext;

  /// No description provided for @thTake.
  ///
  /// In vi, this message translates to:
  /// **'Thêm làm lớp ảnh'**
  String get thTake;

  /// No description provided for @thSwap.
  ///
  /// In vi, this message translates to:
  /// **'Đổi khung cho lớp đang chọn'**
  String get thSwap;

  /// No description provided for @thPicture.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh từ máy…'**
  String get thPicture;

  /// No description provided for @thPictureSwap.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ảnh…'**
  String get thPictureSwap;

  /// No description provided for @thCutoutHint.
  ///
  /// In vi, this message translates to:
  /// **'Muốn chỉ hiện người: nhập ảnh PNG đã tách nền.'**
  String get thCutoutHint;

  /// No description provided for @thCompare.
  ///
  /// In vi, this message translates to:
  /// **'So sánh'**
  String get thCompare;

  /// No description provided for @thCompareHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn 2 đến 6 phương án'**
  String get thCompareHint;

  /// No description provided for @thFullSize.
  ///
  /// In vi, this message translates to:
  /// **'Cỡ thật'**
  String get thFullSize;

  /// No description provided for @thExport.
  ///
  /// In vi, this message translates to:
  /// **'Xuất ảnh…'**
  String get thExport;

  /// No description provided for @thExportTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xuất ảnh thumbnail'**
  String get thExportTitle;

  /// No description provided for @thExportDo.
  ///
  /// In vi, this message translates to:
  /// **'{n, plural, other{Xuất {n} ảnh}}'**
  String thExportDo(int n);

  /// No description provided for @thFormat.
  ///
  /// In vi, this message translates to:
  /// **'Định dạng'**
  String get thFormat;

  /// No description provided for @thQuality.
  ///
  /// In vi, this message translates to:
  /// **'Chất lượng'**
  String get thQuality;

  /// No description provided for @thLimit.
  ///
  /// In vi, this message translates to:
  /// **'Giới hạn'**
  String get thLimit;

  /// No description provided for @thFolder.
  ///
  /// In vi, this message translates to:
  /// **'Thư mục'**
  String get thFolder;

  /// No description provided for @thFolderPick.
  ///
  /// In vi, this message translates to:
  /// **'Đổi…'**
  String get thFolderPick;

  /// No description provided for @thEmptyWarn.
  ///
  /// In vi, this message translates to:
  /// **'Còn {n} ô chưa điền'**
  String thEmptyWarn(int n);

  /// No description provided for @thEmptyVariant.
  ///
  /// In vi, this message translates to:
  /// **'Phương án này chưa có gì'**
  String get thEmptyVariant;

  /// No description provided for @thOverPng.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh PNG {a} MB vượt giới hạn {b} MB'**
  String thOverPng(String a, String b);

  /// No description provided for @thOverJpg.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh JPG vẫn {a} MB ở chất lượng thấp nhất, vượt giới hạn {b} MB. Nên bớt chi tiết hoặc chọn kích thước nhỏ hơn.'**
  String thOverJpg(String a, String b);

  /// No description provided for @thSavePng.
  ///
  /// In vi, this message translates to:
  /// **'Lưu PNG'**
  String get thSavePng;

  /// No description provided for @thToJpg.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển sang JPG'**
  String get thToJpg;

  /// No description provided for @thSaveAnyway.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn lưu'**
  String get thSaveAnyway;

  /// No description provided for @thSkip.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get thSkip;

  /// No description provided for @thDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {a} · {b}'**
  String thDone(String a, String b);

  /// No description provided for @thLowered.
  ///
  /// In vi, this message translates to:
  /// **'đã giảm chất lượng còn {n}'**
  String thLowered(int n);

  /// No description provided for @thExportFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được “{n}”. Kiểm tra thư mục và chỗ trống trên ổ đĩa.'**
  String thExportFailed(String n);

  /// No description provided for @thReveal.
  ///
  /// In vi, this message translates to:
  /// **'Mở thư mục'**
  String get thReveal;

  /// No description provided for @thClose.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get thClose;

  /// No description provided for @thFailFrame.
  ///
  /// In vi, this message translates to:
  /// **'Không lấy được khung hình này'**
  String get thFailFrame;

  /// No description provided for @thFailPicture.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được ảnh này'**
  String get thFailPicture;

  /// No description provided for @thFailSave.
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được bộ thumbnail. App sẽ thử lại ở thay đổi tiếp theo.'**
  String get thFailSave;

  /// No description provided for @dlDialogTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tải video từ link'**
  String get dlDialogTitle;

  /// No description provided for @dlPhone.
  ///
  /// In vi, this message translates to:
  /// **'Tải từ link hiện chỉ có trên máy tính. Hãy tải trên máy tính rồi chuyển gói dự án sang điện thoại.'**
  String get dlPhone;

  /// No description provided for @dlNeedUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Bản app này chưa kèm trình tải video.'**
  String get dlNeedUpdate;

  /// No description provided for @dlFromLink.
  ///
  /// In vi, this message translates to:
  /// **'Từ link'**
  String get dlFromLink;

  /// No description provided for @dlReading.
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc thông tin video…'**
  String get dlReading;

  /// No description provided for @dlSkipped.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi lần tối đa 20 link — đã bỏ qua {n} link.'**
  String dlSkipped(int n);

  /// No description provided for @dlNoLinks.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có link nào. Mỗi dòng một link video YouTube.'**
  String get dlNoLinks;

  /// No description provided for @dlLive.
  ///
  /// In vi, this message translates to:
  /// **'Bản ghi livestream'**
  String get dlLive;

  /// No description provided for @dlQuality.
  ///
  /// In vi, this message translates to:
  /// **'Chất lượng'**
  String get dlQuality;

  /// No description provided for @dlAbout.
  ///
  /// In vi, this message translates to:
  /// **'khoảng {size}'**
  String dlAbout(String size);

  /// No description provided for @dlHigher.
  ///
  /// In vi, this message translates to:
  /// **'Bản {h}p của video này app chưa mở được nên không có trong danh sách.'**
  String dlHigher(int h);

  /// No description provided for @dlSoundOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ tải âm thanh'**
  String get dlSoundOnly;

  /// No description provided for @dlSubtitles.
  ///
  /// In vi, this message translates to:
  /// **'Tải kèm phụ đề tiếng Việt có sẵn'**
  String get dlSubtitles;

  /// No description provided for @dlAfter.
  ///
  /// In vi, this message translates to:
  /// **'Sau khi tải xong'**
  String get dlAfter;

  /// No description provided for @dlAfterNew.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án mới (9:16)'**
  String get dlAfterNew;

  /// No description provided for @dlAfterThis.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào dự án đang mở'**
  String get dlAfterThis;

  /// No description provided for @dlAfterTalkshow.
  ///
  /// In vi, this message translates to:
  /// **'Tự dựng talkshow'**
  String get dlAfterTalkshow;

  /// No description provided for @dlAfterThumbnail.
  ///
  /// In vi, this message translates to:
  /// **'Làm thumbnail'**
  String get dlAfterThumbnail;

  /// No description provided for @dlAfterSave.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ lưu'**
  String get dlAfterSave;

  /// No description provided for @dlRights.
  ///
  /// In vi, this message translates to:
  /// **'Tôi xác nhận video này thuộc kênh của creator mà team đang edit hoặc team có quyền sử dụng. Autocut là công cụ nội bộ, không dùng để tải video của người khác.'**
  String get dlRights;

  /// No description provided for @dlMarkTeam.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu {name} là kênh của team (lần sau không hỏi lại)'**
  String dlMarkTeam(String name);

  /// No description provided for @dlTeamChannel.
  ///
  /// In vi, this message translates to:
  /// **'Kênh của team'**
  String get dlTeamChannel;

  /// No description provided for @dlFolderFree.
  ///
  /// In vi, this message translates to:
  /// **'{folder} · còn trống {size}'**
  String dlFolderFree(String folder, String size);

  /// No description provided for @dlLowSpace.
  ///
  /// In vi, this message translates to:
  /// **'Ổ đĩa có thể không đủ chỗ: cần khoảng {need}, còn {free}.'**
  String dlLowSpace(String need, String free);

  /// No description provided for @dlStart.
  ///
  /// In vi, this message translates to:
  /// **'Tải {n} video'**
  String dlStart(int n);

  /// No description provided for @dlUse.
  ///
  /// In vi, this message translates to:
  /// **'Dùng tệp đã có'**
  String get dlUse;

  /// No description provided for @dlAgain.
  ///
  /// In vi, this message translates to:
  /// **'Tải lại'**
  String get dlAgain;

  /// No description provided for @dlExists.
  ///
  /// In vi, this message translates to:
  /// **'Đã tải ở {q} ngày {date}, tệp vẫn còn.'**
  String dlExists(String q, String date);

  /// No description provided for @dlPending.
  ///
  /// In vi, this message translates to:
  /// **'Video này đang nằm trong danh sách tải.'**
  String get dlPending;

  /// No description provided for @dlQueued.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ'**
  String get dlQueued;

  /// No description provided for @dlPaused.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get dlPaused;

  /// No description provided for @dlMerging.
  ///
  /// In vi, this message translates to:
  /// **'Đang ghép hình và tiếng… {n}%'**
  String dlMerging(int n);

  /// No description provided for @dlStarting.
  ///
  /// In vi, this message translates to:
  /// **'Đang bắt đầu…'**
  String get dlStarting;

  /// No description provided for @dlOf.
  ///
  /// In vi, this message translates to:
  /// **'{a}/{b}'**
  String dlOf(String a, String b);

  /// No description provided for @dlSpeed.
  ///
  /// In vi, this message translates to:
  /// **'{size}/s'**
  String dlSpeed(String size);

  /// No description provided for @dlLeft.
  ///
  /// In vi, this message translates to:
  /// **'còn {time}'**
  String dlLeft(String time);

  /// No description provided for @dlLeftSeconds.
  ///
  /// In vi, this message translates to:
  /// **'{n} giây'**
  String dlLeftSeconds(int n);

  /// No description provided for @dlLeftMinutes.
  ///
  /// In vi, this message translates to:
  /// **'{n} phút'**
  String dlLeftMinutes(int n);

  /// No description provided for @dlLeftHours.
  ///
  /// In vi, this message translates to:
  /// **'{h} giờ {m} phút'**
  String dlLeftHours(int h, int m);

  /// No description provided for @dlWaitNetwork.
  ///
  /// In vi, this message translates to:
  /// **'Chờ mạng. Có mạng lại app tự tải tiếp.'**
  String get dlWaitNetwork;

  /// No description provided for @dlRetrySoon.
  ///
  /// In vi, this message translates to:
  /// **'Mất kết nối, đang thử lại (lần {n}/{all})…'**
  String dlRetrySoon(int n, int all);

  /// No description provided for @dlWaitUpdate.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng — chờ cập nhật app'**
  String get dlWaitUpdate;

  /// No description provided for @dlPause.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get dlPause;

  /// No description provided for @dlResume.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get dlResume;

  /// No description provided for @dlFirst.
  ///
  /// In vi, this message translates to:
  /// **'Tải trước'**
  String get dlFirst;

  /// No description provided for @dlCancelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ tải “{name}”?'**
  String dlCancelTitle(String name);

  /// No description provided for @dlCancelBody.
  ///
  /// In vi, this message translates to:
  /// **'Phần đã tải sẽ bị xoá.'**
  String get dlCancelBody;

  /// No description provided for @dlCancelYes.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ tải'**
  String get dlCancelYes;

  /// No description provided for @dlHide.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ khỏi danh sách'**
  String get dlHide;

  /// No description provided for @dlOpenFolder.
  ///
  /// In vi, this message translates to:
  /// **'Mở thư mục'**
  String get dlOpenFolder;

  /// No description provided for @dlMore.
  ///
  /// In vi, this message translates to:
  /// **'Thao tác khác'**
  String get dlMore;

  /// No description provided for @dlDone.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get dlDone;

  /// No description provided for @dlDoneAdded.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm vào dự án'**
  String get dlDoneAdded;

  /// No description provided for @dlDoneTalkshow.
  ///
  /// In vi, this message translates to:
  /// **'Đã có trong Tự dựng talkshow'**
  String get dlDoneTalkshow;

  /// No description provided for @dlNoSubtitles.
  ///
  /// In vi, this message translates to:
  /// **'Không lấy được phụ đề'**
  String get dlNoSubtitles;

  /// No description provided for @dlActNew.
  ///
  /// In vi, this message translates to:
  /// **'Tạo dự án'**
  String get dlActNew;

  /// No description provided for @dlActThis.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào dự án'**
  String get dlActThis;

  /// No description provided for @dlNotOpen.
  ///
  /// In vi, this message translates to:
  /// **'Dự án đó chưa mở. Mở dự án rồi bấm lại, hoặc tạo dự án mới.'**
  String get dlNotOpen;

  /// No description provided for @dlGone.
  ///
  /// In vi, this message translates to:
  /// **'Tệp không còn ở chỗ cũ.'**
  String get dlGone;

  /// No description provided for @dlHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử tải'**
  String get dlHistory;

  /// No description provided for @dlHistoryEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải video nào.'**
  String get dlHistoryEmpty;

  /// No description provided for @dlHistoryAt.
  ///
  /// In vi, this message translates to:
  /// **'Tải lúc {at}'**
  String dlHistoryAt(String at);

  /// No description provided for @dlTraceTeam.
  ///
  /// In vi, this message translates to:
  /// **'kênh của team'**
  String get dlTraceTeam;

  /// No description provided for @dlTraceUser.
  ///
  /// In vi, this message translates to:
  /// **'đã xác nhận quyền lúc {at}'**
  String dlTraceUser(String at);

  /// No description provided for @dlTraceLive.
  ///
  /// In vi, this message translates to:
  /// **'live ngày {date}'**
  String dlTraceLive(String date);

  /// No description provided for @dlTracePublished.
  ///
  /// In vi, this message translates to:
  /// **'ngày đăng {date}'**
  String dlTracePublished(String date);

  /// No description provided for @dlDeleteFile.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tệp…'**
  String get dlDeleteFile;

  /// No description provided for @dlDeleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tệp “{name}”?'**
  String dlDeleteTitle(String name);

  /// No description provided for @dlDeleteBody.
  ///
  /// In vi, this message translates to:
  /// **'Tệp bị xoá hẳn khỏi máy. Dự án đang dùng tệp này sẽ báo thiếu media.'**
  String get dlDeleteBody;

  /// No description provided for @dlDeleteYes.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tệp'**
  String get dlDeleteYes;

  /// No description provided for @dlDeleteFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không xoá được tệp. Có thể tệp đang được dùng.'**
  String get dlDeleteFailed;

  /// No description provided for @dlCopyLink.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép link'**
  String get dlCopyLink;

  /// No description provided for @dlSettings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt tải'**
  String get dlSettings;

  /// No description provided for @dlSetQuality.
  ///
  /// In vi, this message translates to:
  /// **'Chất lượng mặc định'**
  String get dlSetQuality;

  /// No description provided for @dlSetUpTo.
  ///
  /// In vi, this message translates to:
  /// **'Cao nhất ≤ {h}p'**
  String dlSetUpTo(int h);

  /// No description provided for @dlSetAtOnce.
  ///
  /// In vi, this message translates to:
  /// **'Số video tải cùng lúc'**
  String get dlSetAtOnce;

  /// No description provided for @dlSetFolder.
  ///
  /// In vi, this message translates to:
  /// **'Thư mục tải'**
  String get dlSetFolder;

  /// No description provided for @dlSetChange.
  ///
  /// In vi, this message translates to:
  /// **'Đổi…'**
  String get dlSetChange;

  /// No description provided for @dlSetNames.
  ///
  /// In vi, this message translates to:
  /// **'Đặt tên tệp'**
  String get dlSetNames;

  /// No description provided for @dlSetByDate.
  ///
  /// In vi, this message translates to:
  /// **'Theo ngày live'**
  String get dlSetByDate;

  /// No description provided for @dlSetByTitle.
  ///
  /// In vi, this message translates to:
  /// **'Theo tiêu đề'**
  String get dlSetByTitle;

  /// No description provided for @dlSetTeam.
  ///
  /// In vi, this message translates to:
  /// **'Kênh của team'**
  String get dlSetTeam;

  /// No description provided for @dlSetTeamEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đánh dấu kênh nào.'**
  String get dlSetTeamEmpty;

  /// No description provided for @dlSetTool.
  ///
  /// In vi, this message translates to:
  /// **'Trình tải: yt-dlp {v}'**
  String dlSetTool(String v);

  /// No description provided for @dlErrNetwork.
  ///
  /// In vi, this message translates to:
  /// **'Không có mạng.'**
  String get dlErrNetwork;

  /// No description provided for @dlErrPrivate.
  ///
  /// In vi, this message translates to:
  /// **'Video này ở chế độ riêng tư. Autocut chỉ tải được video công khai.'**
  String get dlErrPrivate;

  /// No description provided for @dlErrMembers.
  ///
  /// In vi, this message translates to:
  /// **'Video này chỉ dành cho hội viên của kênh. Autocut chỉ tải được video công khai.'**
  String get dlErrMembers;

  /// No description provided for @dlErrAge.
  ///
  /// In vi, this message translates to:
  /// **'Video này giới hạn độ tuổi, cần đăng nhập mới xem được. Autocut chỉ tải được video công khai.'**
  String get dlErrAge;

  /// No description provided for @dlErrLogin.
  ///
  /// In vi, this message translates to:
  /// **'Video không công khai hoặc cần đăng nhập. Autocut chỉ tải được video công khai.'**
  String get dlErrLogin;

  /// No description provided for @dlErrUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Video không tồn tại hoặc đã bị xoá.'**
  String get dlErrUnavailable;

  /// No description provided for @dlErrRegion.
  ///
  /// In vi, this message translates to:
  /// **'Video bị giới hạn khu vực.'**
  String get dlErrRegion;

  /// No description provided for @dlErrLive.
  ///
  /// In vi, this message translates to:
  /// **'Livestream đang phát hoặc YouTube chưa xử lý xong bản ghi — chưa hỗ trợ, hãy đợi khi kết thúc.'**
  String get dlErrLive;

  /// No description provided for @dlErrUpcoming.
  ///
  /// In vi, this message translates to:
  /// **'Video chưa phát. Hãy thử lại sau khi phát xong.'**
  String get dlErrUpcoming;

  /// No description provided for @dlErrBlocked.
  ///
  /// In vi, this message translates to:
  /// **'YouTube đang tạm chặn máy này vì có quá nhiều yêu cầu. Hãy thử lại sau ít phút.'**
  String get dlErrBlocked;

  /// No description provided for @dlErrFormat.
  ///
  /// In vi, this message translates to:
  /// **'Video này không có bản hình H.264 mà app mở được.'**
  String get dlErrFormat;

  /// No description provided for @dlErrAudio.
  ///
  /// In vi, this message translates to:
  /// **'Tệp tải về không có âm thanh hoặc thiếu âm thanh.'**
  String get dlErrAudio;

  /// No description provided for @dlErrShort.
  ///
  /// In vi, this message translates to:
  /// **'Tệp tải về ngắn hơn video gốc.'**
  String get dlErrShort;

  /// No description provided for @dlErrDisk.
  ///
  /// In vi, this message translates to:
  /// **'Hết chỗ trống trên ổ đĩa. Dọn bớt rồi bấm Tiếp tục.'**
  String get dlErrDisk;

  /// No description provided for @dlErrFolder.
  ///
  /// In vi, this message translates to:
  /// **'Không ghi được vào thư mục tải.'**
  String get dlErrFolder;

  /// No description provided for @dlErrOutdated.
  ///
  /// In vi, this message translates to:
  /// **'Trình tải video cần được cập nhật — vui lòng cập nhật app / liên hệ người phụ trách'**
  String get dlErrOutdated;

  /// No description provided for @dlErrSource.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được video này, dù các video khác vẫn tải được. Thử lại sau, hoặc tải bằng cách khác rồi nhập tệp vào app.'**
  String get dlErrSource;

  /// No description provided for @dlErrMerge.
  ///
  /// In vi, this message translates to:
  /// **'Không ghép được hình và tiếng.'**
  String get dlErrMerge;

  /// No description provided for @dlErrInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Link không hợp lệ hoặc không phải video YouTube.'**
  String get dlErrInvalid;

  /// No description provided for @dlErrPlaylist.
  ///
  /// In vi, this message translates to:
  /// **'Chưa hỗ trợ danh sách phát hoặc cả kênh. Hãy dán link từng video.'**
  String get dlErrPlaylist;

  /// No description provided for @dlOutdatedHint.
  ///
  /// In vi, this message translates to:
  /// **'Trong lúc chờ, tải video bằng cách khác rồi nhập tệp vào app.'**
  String get dlOutdatedHint;

  /// No description provided for @dlCopyReport.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép thông tin lỗi'**
  String get dlCopyReport;

  /// No description provided for @dlCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép'**
  String get dlCopied;

  /// No description provided for @dlBarActive.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải {n} video'**
  String dlBarActive(int n);

  /// No description provided for @dlBarActivePct.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải {n} video · {pct}%'**
  String dlBarActivePct(int n, int pct);

  /// No description provided for @dlBarShow.
  ///
  /// In vi, this message translates to:
  /// **'Xem'**
  String get dlBarShow;

  /// No description provided for @mgenOpen.
  ///
  /// In vi, this message translates to:
  /// **'Tạo nhạc từ mô tả'**
  String get mgenOpen;

  /// No description provided for @mgenFilter.
  ///
  /// In vi, this message translates to:
  /// **'Tự tạo'**
  String get mgenFilter;

  /// No description provided for @mgenTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo nhạc nền'**
  String get mgenTitle;

  /// No description provided for @mgenDescribe.
  ///
  /// In vi, this message translates to:
  /// **'Mô tả nhạc bạn muốn'**
  String get mgenDescribe;

  /// No description provided for @mgenHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: vui tươi, có guitar, đi biển mùa hè'**
  String get mgenHint;

  /// No description provided for @mgenMood.
  ///
  /// In vi, this message translates to:
  /// **'Kiểu nhạc vlog'**
  String get mgenMood;

  /// No description provided for @mgenTravel.
  ///
  /// In vi, this message translates to:
  /// **'Du lịch, vui tươi'**
  String get mgenTravel;

  /// No description provided for @mgenChill.
  ///
  /// In vi, this message translates to:
  /// **'Lo-fi thư giãn'**
  String get mgenChill;

  /// No description provided for @mgenFood.
  ///
  /// In vi, this message translates to:
  /// **'Ăn uống, dí dỏm'**
  String get mgenFood;

  /// No description provided for @mgenCinematic.
  ///
  /// In vi, this message translates to:
  /// **'Điện ảnh, cảm xúc'**
  String get mgenCinematic;

  /// No description provided for @mgenReview.
  ///
  /// In vi, this message translates to:
  /// **'Review, funky'**
  String get mgenReview;

  /// No description provided for @mgenCalm.
  ///
  /// In vi, this message translates to:
  /// **'Nhẹ nhàng, gia đình'**
  String get mgenCalm;

  /// No description provided for @mgenLength.
  ///
  /// In vi, this message translates to:
  /// **'Độ dài'**
  String get mgenLength;

  /// No description provided for @mgenLocal.
  ///
  /// In vi, this message translates to:
  /// **'Nhạc không lời, tạo ngay trên máy này, mô tả không gửi đi đâu. Máy sẽ chạy nặng trong lúc tạo.'**
  String get mgenLocal;

  /// No description provided for @mgenMake.
  ///
  /// In vi, this message translates to:
  /// **'Tạo nhạc'**
  String get mgenMake;

  /// No description provided for @mgenMakeAnother.
  ///
  /// In vi, this message translates to:
  /// **'Tạo bài khác'**
  String get mgenMakeAnother;

  /// No description provided for @mgenStop.
  ///
  /// In vi, this message translates to:
  /// **'Dừng'**
  String get mgenStop;

  /// No description provided for @mgenBackground.
  ///
  /// In vi, this message translates to:
  /// **'Chạy nền'**
  String get mgenBackground;

  /// No description provided for @mgenMade.
  ///
  /// In vi, this message translates to:
  /// **'Vừa tạo (đã lưu trong Nhạc của tôi)'**
  String get mgenMade;

  /// No description provided for @mgenCompose.
  ///
  /// In vi, this message translates to:
  /// **'Đang soạn nhạc'**
  String get mgenCompose;

  /// No description provided for @mgenSound.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạo âm thanh'**
  String get mgenSound;

  /// No description provided for @mgenFinish.
  ///
  /// In vi, this message translates to:
  /// **'Đang hoàn thiện'**
  String get mgenFinish;

  /// No description provided for @mgenLeftSeconds.
  ///
  /// In vi, this message translates to:
  /// **'còn dưới 1 phút'**
  String get mgenLeftSeconds;

  /// No description provided for @mgenBlockMissing.
  ///
  /// In vi, this message translates to:
  /// **'Máy này chưa có bộ tạo nhạc nên chưa dùng được.'**
  String get mgenBlockMissing;

  /// No description provided for @mgenBlockMemory.
  ///
  /// In vi, this message translates to:
  /// **'Máy này không đủ bộ nhớ để tạo nhạc (cần RAM từ 8 GB).'**
  String get mgenBlockMemory;

  /// No description provided for @mgenErrorMemory.
  ///
  /// In vi, this message translates to:
  /// **'Không đủ bộ nhớ trống. Đóng bớt ứng dụng khác rồi thử lại.'**
  String get mgenErrorMemory;

  /// No description provided for @mgenErrorDisk.
  ///
  /// In vi, this message translates to:
  /// **'Không ghi được file, có thể ổ đĩa đã đầy.'**
  String get mgenErrorDisk;

  /// No description provided for @mgenErrorFailed.
  ///
  /// In vi, this message translates to:
  /// **'Tạo nhạc không thành công. Thử lại, hoặc chọn độ dài ngắn hơn.'**
  String get mgenErrorFailed;

  /// No description provided for @mgenSeconds.
  ///
  /// In vi, this message translates to:
  /// **'{n} giây'**
  String mgenSeconds(int n);

  /// No description provided for @mgenMinutes.
  ///
  /// In vi, this message translates to:
  /// **'{n} phút'**
  String mgenMinutes(int n);

  /// No description provided for @mgenLeftMinutes.
  ///
  /// In vi, this message translates to:
  /// **'còn khoảng {n} phút'**
  String mgenLeftMinutes(int n);

  /// No description provided for @mgenEstimate.
  ///
  /// In vi, this message translates to:
  /// **'Máy này cần khoảng {n} phút cho độ dài đã chọn.'**
  String mgenEstimate(int n);

  /// No description provided for @mgenAbout.
  ///
  /// In vi, this message translates to:
  /// **'Độ dài chỉ gần đúng: bộ tạo nhạc trên máy này tự quyết bài dài bao nhiêu.'**
  String get mgenAbout;

  /// No description provided for @mgenSlow.
  ///
  /// In vi, this message translates to:
  /// **'Lần đầu chưa ước tính được. Mỗi phút nhạc cần khoảng 3 phút nếu dùng được card đồ hoạ, 10 phút nếu không; cứ để chạy nền và làm việc khác.'**
  String get mgenSlow;

  /// No description provided for @musicImportShort.
  ///
  /// In vi, this message translates to:
  /// **'Nhập'**
  String get musicImportShort;

  /// No description provided for @musicExtractShort.
  ///
  /// In vi, this message translates to:
  /// **'Trích'**
  String get musicExtractShort;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
