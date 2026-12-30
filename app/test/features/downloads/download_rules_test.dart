// F-062: links, what the platform answers, failures and names.
import 'package:autocut/features/downloads/data/downloader.dart';
import 'package:autocut/features/downloads/domain/download_item.dart';
import 'package:autocut/features/downloads/domain/failure.dart';
import 'package:autocut/features/downloads/domain/file_names.dart';
import 'package:autocut/features/downloads/domain/links.dart';
import 'package:autocut/features/downloads/domain/video_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'download_fakes.dart';

void main() {
  group('links', () {
    test('every way to write a video', () {
      for (final t in [
        'https://www.youtube.com/watch?v=abcdefghij1',
        'youtube.com/watch?v=abcdefghij1&t=12s',
        'https://m.youtube.com/watch?list=PLx&v=abcdefghij1&index=3',
        'https://youtu.be/abcdefghij1?si=xyz',
        'https://www.youtube.com/shorts/abcdefghij1',
        'https://youtube.com/live/abcdefghij1?feature=share',
        'https://music.youtube.com/watch?v=abcdefghij1',
      ]) {
        expect(parseLink(t).videoId, 'abcdefghij1', reason: t);
      }
    });

    test('what is no video says why', () {
      for (final (t, why) in [
        ('https://www.youtube.com/playlist?list=PL123', LinkProblem.playlist),
        ('https://www.youtube.com/@kenh/videos', LinkProblem.playlist),
        ('https://www.youtube.com/watch?v=short', LinkProblem.invalid),
        ('https://example.com/watch?v=abcdefghij1', LinkProblem.invalid),
        (
          'https://youtube.com.example.com/watch?v=abcdefghij1',
          LinkProblem.invalid,
        ),
        ('file:///c:/a.mp4', LinkProblem.invalid),
        ('--exec=calc', LinkProblem.invalid),
        ('chào', LinkProblem.invalid),
      ]) {
        expect(parseLink(t).problem, why, reason: t);
        expect(parseLink(t).videoId, isNull);
      }
    });

    test('20 at once, each once, the rest is counted', () {
      String id(int n) => 'video${'$n'.padLeft(6, '0')}';
      final (links, skipped) = parseLinks(
        [
          for (var i = 0; i < 23; i++) 'https://youtu.be/${id(i)}',
          'https://www.youtube.com/watch?v=${id(3)}',
          'sai',
        ].join('\n'),
      );
      expect(links.where((l) => l.videoId != null), hasLength(20));
      expect(links.last.problem, LinkProblem.invalid);
      expect(skipped, 3);
      expect(parseLinks('  \n ').$1, isEmpty);
    });
  });

  group('what the platform answers', () {
    test('H.264 with AAC, best first; what cannot be opened is told', () {
      final v = VideoInfo.parse(rawVideo());
      expect(v.qualities.map((q) => q.label), [
        '1080p60',
        '720p60',
        '720p',
        '360p',
      ]);
      final best = v.pick(1080)!;
      expect(best.video!.formatId, '299');
      expect(best.audio!.formatId, '140');
      expect(best.bytes, 3000 + 150);
      expect(v.pick(480)!.label, '360p');
      expect(v.pick(100)!.label, '360p');
      expect(v.higher, 1440);
      expect(v.sound!.soundOnly, isTrue);
      expect(v.sound!.bytes, 150);
      expect(v.wasLive, isTrue);
      expect(v.duration, const Duration(seconds: 100));
      expect(v.subtitles, isNull);
    });

    test('only a joined stream has the sound', () {
      final j = rawVideo();
      j['formats'] = [
        for (final f in j['formats']! as List)
          if ((f as Map)['acodec'] == 'none' || f['format_id'] == '18') f,
      ];
      final v = VideoInfo.parse(j);
      expect(v.qualities.single.label, '360p');
      expect(v.qualities.single.audio, isNull);
      expect(v.sound, isNull);
    });

    test('a portrait video counts its shorter side', () {
      final j = rawVideo();
      j['formats'] = [
        {...fmt('137', h: 1920, v: 'avc1.64', size: 9), 'width': 1080},
        fmt('140', a: 'mp4a.40.2', size: 1),
      ];
      expect(VideoInfo.parse(j).qualities.single.label, '1080p');
    });

    test('the track of the original language comes first', () {
      final j = rawVideo();
      j['formats'] = [
        fmt('134', h: 360, v: 'avc1', size: 5),
        {
          ...fmt('140-0', a: 'mp4a.40.2', size: 7),
          'language_preference': -1,
          'abr': 200,
        },
        {
          ...fmt('140-1', a: 'mp4a.40.2', size: 6),
          'language_preference': 10,
          'abr': 128,
        },
      ];
      expect(VideoInfo.parse(j).sound!.audio!.formatId, '140-1');
    });

    test('Vietnamese subtitles somebody wrote', () {
      final j = rawVideo();
      j['subtitles'] = {
        'en': [
          {'ext': 'srt'},
        ],
        'vi': [
          {'ext': 'vtt'},
          {'ext': 'srt'},
        ],
      };
      expect(VideoInfo.parse(j).subtitles, 'srt');
      j['subtitles'] = {
        'live_chat': [
          {'ext': 'json'},
        ],
      };
      expect(VideoInfo.parse(j).subtitles, isNull);
    });

    test('videos that are not to be downloaded', () {
      DownloadError errorOf(Map<String, Object?> change) {
        try {
          VideoInfo.parse({...rawVideo(), ...change});
        } on DownloadFailure catch (e) {
          return e.error;
        }
        fail('no failure for $change');
      }

      expect(errorOf({'live_status': 'is_live'}), DownloadError.live);
      expect(errorOf({'live_status': 'is_upcoming'}), DownloadError.upcoming);
      expect(
        errorOf({'availability': 'subscriber_only'}),
        DownloadError.membersOnly,
      );
      expect(
        errorOf({'availability': 'needs_auth'}),
        DownloadError.loginRequired,
      );
      expect(errorOf({'formats': <Object?>[]}), DownloadError.noFormat);
      expect(
        errorOf({
          'formats': [fmt('137', h: 1080, v: 'avc1')],
        }),
        DownloadError.noAudio,
      );
      expect(
        errorOf({
          'formats': [fmt('303', h: 1080, v: 'vp9'), fmt('251', a: 'opus')],
        }),
        DownloadError.noFormat,
      );
      expect(errorOf({'id': null}), DownloadError.source);
    });
  });

  group('failures', () {
    DownloadFailure of(String s) => classifyFailure(s, DownloadStep.analyze);
    test('each is told apart', () {
      for (final (text, want) in [
        (
          'ERROR: [youtube] aaaaaaaaaaa: This video is unavailable',
          DownloadError.unavailable,
        ),
        (
          'ERROR: [youtube] x: Video unavailable. This video has been removed by the uploader',
          DownloadError.unavailable,
        ),
        (
          "ERROR: [youtube] x: Private video. Sign in if you've been granted access to this video",
          DownloadError.private,
        ),
        (
          "ERROR: [youtube] x: Join this channel to get access to members-only content like this video",
          DownloadError.membersOnly,
        ),
        (
          'ERROR: [youtube] x: Sign in to confirm your age. This video may be inappropriate for some users.',
          DownloadError.ageRestricted,
        ),
        (
          "ERROR: [youtube] x: Sign in to confirm you’re not a bot.",
          DownloadError.blocked,
        ),
        (
          'ERROR: unable to download video data: HTTP Error 429: Too Many Requests',
          DownloadError.blocked,
        ),
        (
          'ERROR: [youtube] x: The uploader has not made this video available in your country',
          DownloadError.region,
        ),
        (
          'ERROR: [youtube] x: This live event will begin in 3 hours.',
          DownloadError.upcoming,
        ),
        (
          "ERROR: [youtube] x: Unable to download API page: [Errno 11001] getaddrinfo failed (caused by TransportError)",
          DownloadError.network,
        ),
        (
          'ERROR: [download] Got error: The read operation timed out',
          DownloadError.network,
        ),
        (
          'ERROR: unable to write data: [Errno 28] No space left on device',
          DownloadError.diskFull,
        ),
        (
          "ERROR: unable to open for writing: [Errno 13] Permission denied: 'x'",
          DownloadError.folder,
        ),
      ]) {
        final f = of(text);
        expect(f.error, want, reason: text);
        expect(f.extractor, isFalse, reason: text);
      }
    });

    test('what may be the downloader itself is marked for a check', () {
      for (final text in [
        'ERROR: [youtube] x: Failed to extract any player response',
        'ERROR: unable to download video data: HTTP Error 403: Forbidden',
        'ERROR: [youtube] x: Requested format is not available',
        'Traceback (most recent call last): KeyError',
      ]) {
        expect(of(text).extractor, isTrue, reason: text);
      }
    });

    test('addresses of streams do not get into the log', () {
      final f = of(
        'ERROR: Unable to download https://r1.googlevideo.com/videoplayback?ip=1.2.3.4&sig=SECRET: HTTP Error 403',
      );
      expect(f.detail, isNot(contains('1.2.3.4')));
      expect(f.detail, isNot(contains('SECRET')));
      expect(f.detail, contains('403'));
    });
  });

  group('names', () {
    VideoInfo video({DateTime? start, DateTime? out, String title = 'Tên'}) =>
        VideoInfo(
          id: 'abcdefghij1',
          title: title,
          channel: 'Kênh',
          channelId: 'UC1',
          duration: const Duration(minutes: 1),
          start: start,
          published: out,
          wasLive: start != null,
        );

    test('by the day the live began in Vietnam', () {
      final v = video(
        start: DateTime.utc(2026, 11, 28, 20, 30),
        out: DateTime.utc(2026, 11, 30),
      );
      final (folder, names) = namesFor(v, NameStyle.date);
      expect(folder, '11292026');
      expect(names, ['11292026', '11292026_033000']);
      expect(
        namesFor(video(out: DateTime.utc(2026, 1, 2, 18)), NameStyle.date).$1,
        '01032026',
      );
      expect(namesFor(video(), NameStyle.date).$2, ['Tên [abcdefghij1]']);
    });

    test('by title, without what a file name cannot have', () {
      final (folder, names) = namesFor(
        video(title: 'Hỏi: "đáp" / phần 1? 🎮 |'),
        NameStyle.title,
      );
      expect(folder, '');
      expect(names, ['Hỏi đáp phần 1 🎮 [abcdefghij1]']);
      expect(safeName('CON'), '_CON');
      expect(safeName('..\\..\\x'), 'x');
      expect(safeName('a' * 300).length, 100);
    });

    test('a name that is taken is never used', () {
      final taken = {'d/a.mp4', 'd/b.mp4', 'd/b (2).mp4'};
      String free(List<String> n) =>
          freePath('d', n, '.mp4', taken.contains, p.posix.join);
      expect(free(['c']), 'd/c.mp4');
      expect(free(['a', 'c']), 'd/c.mp4');
      expect(free(['a', 'b']), 'd/b (3).mp4');
    });
  });

  test('progress as the downloader prints it', () {
    final n = YtDlp.parseProgress('AC|1048576|3893668769|337814.007')!;
    expect(n.received, 1048576);
    expect(n.total, 3893668769);
    expect(n.speed, closeTo(337814, 1));
    expect(YtDlp.parseProgress('AC|5|NA|NA')!.speed, isNull);
    expect(YtDlp.parseProgress('[download] Destination: v.mp4'), isNull);
  });

  test('an entry comes back from disk; what was going on is paused', () {
    final v = VideoInfo.parse(rawVideo());
    final i = DownloadItem(
      id: 'd1',
      video: v,
      quality: v.pick(1080)!,
      folder: r'D:\Tải',
      createdAt: DateTime(2026, 12, 30),
      rights: 'team',
      after: AfterDownload.talkshow,
      status: DownloadStatus.downloading,
      received: 77,
    );
    final back = DownloadItem.fromJson(i.toJson())!;
    expect(back.status, DownloadStatus.paused);
    expect(back.received, 77);
    expect(back.quality.bytes, i.quality.bytes);
    expect(back.video.start, v.start);
    expect(back.after, AfterDownload.talkshow);
    expect(
      DownloadItem.fromJson(i.copyWith(status: DownloadStatus.done).toJson())!
          .status,
      DownloadStatus.done,
    );
    expect(DownloadItem.fromJson({'id': 'x'}), isNull);
  });
}
