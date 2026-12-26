// Projects that came with a "used parts only" package (F-073 7b).

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_packages.dart';

import 'package_harness.dart';

int fl(num seconds) => Flicks.fromSeconds(seconds);

JsonMap probeOf(String locator, num seconds, {bool audio = false}) => {
  'locator': locator,
  'fingerprint': 'fp:$locator',
  'container': 'mov,mp4',
  'durationFl': fl(seconds),
  'video': audio
      ? null
      : {
          'codec': 'h264',
          'width': 1920,
          'height': 1080,
          'rotation': 0,
          'fps': {'num': 30, 'den': 1},
          'vfr': false,
        },
  'audio': {'codec': 'aac', 'channels': 2, 'sampleRate': 48000},
  'image': null,
  'warnings': <String>[],
};

extension PartialRig on PackageRig {
  /// A closed project: `live.mp4` (60 s) with clips of 20-25 s and 40-45 s on
  /// the main track, the same file 30-32 s on a layer at 3 s, and `nhac.mp3`
  /// (60 s) 10-14 s on a sound track at 2 s.
  Future<String> liveProject([String name = 'Live']) async {
    final folder = 'p_live_${name.hashCode}';
    final h = await engine.createProject(paths.projectDir(folder), name: name);
    Future<String> media(String file, {bool audio = false}) async {
      final locator = 'D:/Videos/$file';
      final r = await engine.execute(h, {
        'cmd': 'media.add',
        'locator': locator,
        'probe': probeOf(locator, 60, audio: audio),
      });
      return r['mediaId']! as String;
    }

    final live = await media('live.mp4');
    final song = await media('nhac.mp3', audio: true);
    await media('thua.mp4');
    for (final (a, b) in [(20, 25), (40, 45)]) {
      await engine.execute(h, {
        'cmd': 'clip.insert',
        'mediaId': live,
        'srcInFl': fl(a),
        'srcOutFl': fl(b),
      });
    }
    await engine.execute(h, {
      'cmd': 'clip.insert',
      'mediaId': live,
      'trackType': 'overlay',
      'atFl': fl(3),
      'srcInFl': fl(30),
      'srcOutFl': fl(32),
    });
    await engine.execute(h, {
      'cmd': 'clip.insert',
      'mediaId': song,
      'atFl': fl(2),
      'srcInFl': fl(10),
      'srcOutFl': fl(14),
    });
    await engine.saveProjectNow(h);
    await engine.closeProject(h);
    return folder;
  }

  /// The project above packed with only its used parts.
  Future<String> usedPackage([String name = 'Live']) async {
    final folder = await liveProject(name);
    final (doc, _) = packages.usedOf(engine.savedDoc(paths.projectDir(folder)));
    await deleteProject(paths.projectDir(folder));
    final path = '$out/$name.acpkg';
    File(path).writeAsStringSync(
      FakePackages.pack(
        doc,
        packages.sizeOf(doc),
        kind: PackageKind.usedRanges,
      ),
    );
    return path;
  }
}
