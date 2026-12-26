// One live on its way from a file to projects (F-063): what is kept in
// `session.json`.

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import 'live_date.dart';
import 'review.dart';

enum SessionStatus {
  /// Not started.
  waiting,

  /// Runs after the ones before it.
  queued,
  analyzing,

  /// The app was closed meanwhile.
  interrupted,
  ready,
  created,
  noQuestions,
  noSpeech,
  failed;

  bool get running => this == queued || this == analyzing;

  /// There is something to review.
  bool get reviewable =>
      this == ready || this == created || this == noQuestions;

  bool get startable =>
      this == waiting || this == interrupted || this == failed;
}

/// A project made from the live.
class MadeProject {
  const MadeProject(this.folder, this.name);

  final String folder;
  final String name;

  JsonMap toJson() => {'folder': folder, 'name': name};

  static MadeProject? fromJson(Object? v) =>
      v is Map ? MadeProject('${v['folder']}', '${v['name']}') : null;
}

@immutable
class TalkshowSession {
  const TalkshowSession({
    required this.id,
    required this.createdAt,
    required this.locator,
    required this.probe,
    required this.date,
    this.creatorId,
    this.status = SessionStatus.waiting,
    this.error,
    this.review,
    this.rules,
    this.highlight,
    this.long,
    this.source,
    this.projects = const [],
  });

  static const version = 1;

  /// Folder name under `talkshow/`.
  final String id;
  final DateTime createdAt;
  final String locator;

  /// Probe of the source as it was added.
  final JsonMap probe;
  final LiveDate date;
  final String? creatorId;
  final SessionStatus status;

  /// Reason of [SessionStatus.failed].
  final String? error;
  final Review? review;

  /// The rules [review] was made with; only what is not the default.
  final JsonMap? rules;

  final MadeProject? highlight;
  final MadeProject? long;

  /// The whole source, for a live without questions.
  final MadeProject? source;

  /// Folders of every project ever made from the live, oldest first; the
  /// fields above only know the last of their kind.
  final List<String> projects;

  ProbeResult get media => ProbeResult(probe);
  String get fingerprint => '${probe['fingerprint'] ?? ''}';
  int get durationFl => (probe['durationFl'] as num?)?.round() ?? 0;
  String get fileName => p.basename(locator);
  bool get tooLong => durationFl > talkshowMaxFl;
  bool get made => highlight != null || long != null || source != null;

  TalkshowSession copyWith({
    String? locator,
    JsonMap? probe,
    LiveDate? date,
    String? Function()? creatorId,
    SessionStatus? status,
    String? Function()? error,
    Review? Function()? review,
    JsonMap? rules,
    MadeProject? highlight,
    MadeProject? long,
    MadeProject? source,
  }) => TalkshowSession(
    id: id,
    createdAt: createdAt,
    locator: locator ?? this.locator,
    probe: probe ?? this.probe,
    date: date ?? this.date,
    creatorId: creatorId == null ? this.creatorId : creatorId(),
    status: status ?? this.status,
    error: error == null ? this.error : error(),
    review: review == null ? this.review : review(),
    rules: rules ?? this.rules,
    highlight: highlight ?? this.highlight,
    long: long ?? this.long,
    source: source ?? this.source,
    projects: _with(projects, [highlight, long, source]),
  );

  static List<String> _with(Iterable<String> known, List<MadeProject?> made) =>
      {...known, for (final m in made) ?m?.folder}.toList();

  JsonMap toJson() => {
    'version': version,
    'id': id,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'locator': locator,
    'probe': probe,
    'liveDate': date.toJson(),
    'creatorId': ?creatorId,
    'status': status.name,
    'error': ?error,
    'review': ?review?.toJson(),
    'rules': ?rules,
    'highlight': ?highlight?.toJson(),
    'long': ?long?.toJson(),
    'source': ?source?.toJson(),
    if (projects.isNotEmpty) 'projects': projects,
  };

  /// Throws on anything that is not a session of this version.
  static TalkshowSession fromJson(JsonMap m) {
    if (m['version'] != version) throw const FormatException('version');
    final date = LiveDate.fromJson(m['liveDate']);
    if (date == null) throw const FormatException('liveDate');
    final review = Review.fromJson(m['review']);
    var status = SessionStatus.values.byName(m['status']! as String);
    // Nothing runs right after the app starts.
    if (status.running) status = SessionStatus.interrupted;
    if (review == null && status.reviewable) status = SessionStatus.waiting;
    final highlight = MadeProject.fromJson(m['highlight']);
    final long = MadeProject.fromJson(m['long']);
    final source = MadeProject.fromJson(m['source']);
    return TalkshowSession(
      id: m['id']! as String,
      createdAt: DateTime.parse(m['createdAt']! as String),
      locator: m['locator']! as String,
      probe: (m['probe']! as Map).cast(),
      date: date,
      creatorId: m['creatorId'] as String?,
      status: status,
      error: m['error'] as String?,
      review: review,
      rules: (m['rules'] as Map?)?.cast(),
      highlight: highlight,
      long: long,
      source: source,
      projects: _with(
        [for (final f in (m['projects'] as List?) ?? const []) '$f'],
        [highlight, long, source],
      ),
    );
  }
}

/// Part of the frame that is used (F-063 6): a landscape recording that is
/// wider than 16:9 (a phone screen) loses its sides, everything else is whole.
class FrameCrop {
  const FrameCrop({this.left, this.right});

  /// Fractions of the width set by hand; null = 16:9 in the middle.
  final double? left;
  final double? right;

  bool get automatic => left == null || right == null;

  /// 2796×1290 of the phones used today, as an example of [rectFor].
  static const exampleSize = (2796, 1290);

  /// `{x,y,w,h}` in fractions, null = the whole frame.
  JsonMap? rectFor(int width, int height) {
    if (height <= 0 || width <= height) return null;
    final ratio = width / height;
    if ((ratio - 16 / 9).abs() < 0.01) return null;
    double x, w;
    if (automatic) {
      if (ratio < 16 / 9) return null;
      w = 16 / 9 / ratio;
      x = (1 - w) / 2;
    } else {
      x = left!;
      w = right! - left!;
    }
    double r(double v) => (v * 10000).round() / 10000;
    return {'x': r(x), 'y': 0, 'w': r(w), 'h': 1};
  }

  static JsonMap? ofProbe(ProbeResult p, FrameCrop crop) {
    final v = p.video;
    if (v == null) return null;
    var (w, h) = (
      (v['width'] as num?)?.round() ?? 0,
      (v['height'] as num?)?.round() ?? 0,
    );
    if (((v['rotation'] as num?)?.round() ?? 0) % 180 != 0) (w, h) = (h, w);
    return crop.rectFor(w, h);
  }

  JsonMap toJson() => {'left': left, 'right': right};

  static FrameCrop fromJson(Object? v) {
    if (v is! Map) return const FrameCrop();
    final (l, r) = (
      (v['left'] as num?)?.toDouble(),
      (v['right'] as num?)?.toDouble(),
    );
    return l == null || r == null || l < 0 || r > 1 || r - l < 0.05
        ? const FrameCrop()
        : FrameCrop(left: l, right: r);
  }

  @override
  bool operator ==(Object other) =>
      other is FrameCrop && other.left == left && other.right == right;

  @override
  int get hashCode => Object.hash(left, right);
}
