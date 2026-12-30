// What the user pastes (F-062 1): one YouTube video per line. Pure code.

enum LinkProblem {
  /// Not a link, or not one of a YouTube video.
  invalid,

  /// Only a playlist or a channel.
  playlist,
}

class PastedLink {
  const PastedLink(this.text, {this.videoId, this.problem});

  /// As it was pasted.
  final String text;
  final String? videoId;
  final LinkProblem? problem;
}

/// Most links taken at once.
const maxLinks = 20;

String watchUrl(String videoId) => 'https://www.youtube.com/watch?v=$videoId';

/// The links of [text] in order, each video once, and how many valid ones
/// there were beyond [maxLinks]. Lines that are no link stay, with a reason.
(List<PastedLink>, int) parseLinks(String text) {
  final out = <PastedLink>[];
  final seen = <String>{};
  var valid = 0, skipped = 0;
  for (final part in text.split(RegExp(r'\s+'))) {
    if (part.isEmpty) continue;
    final link = parseLink(part);
    if (link.videoId case final id?) {
      if (!seen.add(id)) continue;
      if (valid == maxLinks) {
        skipped++;
        continue;
      }
      valid++;
    } else if (!seen.add(part) || out.length - valid >= maxLinks) {
      continue;
    }
    out.add(link);
  }
  return (out, skipped);
}

final _id = RegExp(r'^[A-Za-z0-9_-]{11}$');

PastedLink parseLink(String text) {
  PastedLink bad(LinkProblem p) => PastedLink(text, problem: p);
  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return bad(LinkProblem.invalid);
  }
  final host = uri.host.toLowerCase().replaceFirst(
    RegExp(r'^(www|m|music)\.'),
    '',
  );
  final path = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  String? id;
  if (host == 'youtu.be') {
    id = path.firstOrNull;
  } else if (host == 'youtube.com' || host == 'youtube-nocookie.com') {
    final Map<String, String> query;
    try {
      query = uri.queryParameters;
    } on FormatException {
      return bad(LinkProblem.invalid);
    }
    if (path.firstOrNull == 'watch' && query['v'] != null) {
      id = query['v'];
    } else if (path.length > 1 &&
        const {'shorts', 'live', 'embed', 'v'}.contains(path.first)) {
      id = path[1];
    } else if (path.firstOrNull == 'playlist' ||
        query['list'] != null ||
        (path.firstOrNull?.startsWith('@') ?? false) ||
        const {'channel', 'c', 'user'}.contains(path.firstOrNull)) {
      return bad(LinkProblem.playlist);
    }
  }
  return id != null && _id.hasMatch(id)
      ? PastedLink(text, videoId: id)
      : bad(LinkProblem.invalid);
}
