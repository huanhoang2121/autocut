// Why a video cannot be downloaded (F-062 1, 7), read from what the
// downloader says. Pure code.

enum DownloadError {
  network,
  private,
  membersOnly,
  ageRestricted,
  loginRequired,
  unavailable,
  region,
  live,
  upcoming,

  /// The platform asks for proof that no robot is asking.
  blocked,

  /// No H.264 picture (or AAC sound) that the app can open.
  noFormat,

  /// The result has no sound, or not all of it.
  noAudio,

  /// The result is shorter than the video.
  incomplete,
  diskFull,

  /// The folder cannot be written to.
  folder,

  /// This build has no downloader, or it does not start.
  toolMissing,

  /// The downloader no longer understands the platform.
  outdated,

  /// It fails for this video only.
  source,
  merge;

  /// Trying again by itself can help.
  bool get passing => this == network;
}

/// Where it went wrong, for the log.
enum DownloadStep { analyze, download, merge }

class DownloadFailure implements Exception {
  const DownloadFailure(
    this.error, {
    this.detail = '',
    this.step = DownloadStep.analyze,
    this.extractor = false,
  });

  final DownloadError error;

  /// Technical, without addresses of streams ([withoutAddresses]).
  final String detail;
  final DownloadStep step;

  /// It may be the downloader that is out of date: to be checked with
  /// another video before anything is said.
  final bool extractor;

  @override
  String toString() => 'DownloadFailure(${error.name}, $detail)';
}

/// Addresses of streams carry the address of this computer and a key.
String withoutAddresses(String s) => s.replaceAllMapped(
  RegExp(r'''(https?://[^\s?'"]+)\?[^\s'"]*'''),
  (m) => '${m[1]}?…',
);

/// [stderr] is everything the downloader wrote besides its result.
DownloadFailure classifyFailure(String stderr, DownloadStep step) {
  final errors = [
    for (final l in stderr.split('\n'))
      if (l.trimLeft().startsWith('ERROR:')) l.trim(),
  ];
  final text = errors.isEmpty ? stderr.trim() : errors.join('\n');
  final low = text.toLowerCase();
  bool has(List<String> any) => any.any(low.contains);
  var detail = withoutAddresses(text);
  if (detail.length > 1500) detail = '${detail.substring(0, 1500)}…';
  DownloadFailure of(DownloadError e, {bool extractor = false}) =>
      DownloadFailure(e, detail: detail, step: step, extractor: extractor);

  if (has(['no space left', 'errno 28', 'not enough space'])) {
    return of(DownloadError.diskFull);
  }
  if (has([
    'not a bot',
    'http error 429',
    'too many requests',
    'rate-limited',
    'rate limited',
  ])) {
    return of(DownloadError.blocked);
  }
  if (has([
    'confirm your age',
    'age-restricted',
    'age restricted',
    'inappropriate for some users',
  ])) {
    return of(DownloadError.ageRestricted);
  }
  if (has([
    'members-only',
    'members only',
    "channel's members",
    'join this channel',
    'available to this channel',
  ])) {
    return of(DownloadError.membersOnly);
  }
  if (has(['private video', 'video is private'])) {
    return of(DownloadError.private);
  }
  if (has([
    'live event will begin',
    'premieres in',
    'premiere will begin',
    'offline.',
  ])) {
    return of(DownloadError.upcoming);
  }
  if (has([
    'in your country',
    'from your location',
    'geo restrict',
    'geo-restrict',
    'blocked it on copyright grounds in',
  ])) {
    return of(DownloadError.region);
  }
  if (has([
    'sign in',
    'login required',
    'log in',
    'only available for registered',
    'requires payment',
    'music premium',
  ])) {
    return of(DownloadError.loginRequired);
  }
  // Before the words about the video: they may stand in the same line.
  if (has([
    'getaddrinfo',
    'failed to resolve',
    'name resolution',
    'timed out',
    'connection',
    'network is unreachable',
    'winerror 100',
    'unreachable host',
    'proxyerror',
    'incompleteread',
    'remote end closed',
    'read error',
    'temporary failure',
    'http error 5',
    'sslerror',
    'ssl:',
  ])) {
    return of(DownloadError.network);
  }
  if (has([
    'video unavailable',
    'video is unavailable',
    'video is not available',
    'removed by',
    'has been removed',
    'account associated',
    'has been terminated',
    'does not exist',
    'no longer available',
    'content isn\'t available',
  ])) {
    return of(DownloadError.unavailable);
  }
  if (has([
    'permission denied',
    'errno 13',
    'unable to create directory',
    'unable to open for writing',
    'read-only file system',
  ])) {
    return of(DownloadError.folder);
  }
  // What is left is about reading the platform: the page changed, streams
  // are refused, formats are gone.
  return of(DownloadError.source, extractor: true);
}
