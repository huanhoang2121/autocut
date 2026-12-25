import 'dart:convert';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/project_package/domain/package_check.dart';
import 'package:autocut/features/project_package/domain/package_names.dart';
import 'package:autocut/features/projects/domain/project_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('names', () {
    test('default name: project and time', () {
      expect(
        defaultPackageStem('Cáo Đỏ', DateTime(2026, 12, 5, 9, 7)),
        'Cáo Đỏ_20261205-0907',
      );
      expect(
        defaultPackageStem('Live 5/12: "hỏi?"', DateTime(2026, 12, 5, 9, 7)),
        'Live 5_12_ _hỏi___20261205-0907',
      );
    });

    test('typed names are made safe on every system', () {
      expect(cleanPackageStem('  a/b\\c:d  '), 'a_b_c_d');
      expect(cleanPackageStem('gói.ACPKG'), 'gói');
      expect(cleanPackageStem('gói. . '), 'gói');
      expect(cleanPackageStem('CON'), '_CON');
      expect(cleanPackageStem('com1.x'), '_com1.x');
      expect(cleanPackageStem(' ... '), '');
    });

    test('long names keep whole characters and fit the file system', () {
      final s = defaultPackageStem('ệ🎬' * 100, DateTime(2026));
      expect(utf8.encode(s).length, lessThanOrEqualTo(225));
      expect(s, endsWith('_20260101-0000'));
      expect(s, isNot(contains('\uFFFD')));
    });

    test('name of a project that is here already', () {
      const suffix = 'nhập 05-12-2026 09:07';
      expect(importedName('Cáo', suffix), 'Cáo ($suffix)');
      final long = importedName('x' * 100, suffix);
      expect(long.length, 100);
      expect(long, endsWith('x ($suffix)'));
    });
  });

  group('checks before the export', () {
    PackageEstimate estimate({
      bool fits = true,
      bool tooLarge = false,
      List<PackageMedia> missing = const [],
      List<String> fonts = const [],
      bool full = true,
    }) => PackageEstimate.fromJson({
      'project': {
        'mediaCount': 2,
        'clipCount': 3,
        'missingMedia': [
          for (final m in missing)
            {'mediaId': m.mediaId, 'name': m.name, 'clipCount': m.clipCount},
        ],
        'systemFonts': fonts,
      },
      'kinds': {
        if (full) 'full': {'bytes': 100},
      },
      'destination': {
        'freeBytes': 10,
        'maxFileBytes': 50,
        'fits': {'full': fits},
        'fileTooLarge': {'full': tooLarge},
      },
    });

    List<PackageCheckKind> check(PackageEstimate e, {bool open = false}) =>
        checkPackageExport(e, PackageKind.full, projectOpen: open);

    test('all well', () {
      expect(check(estimate()), [PackageCheckKind.diskOk]);
      expect(check(estimate(), open: true), [
        PackageCheckKind.diskOk,
        PackageCheckKind.projectOpen,
      ]);
    });

    test('no room and too large for the drive block', () {
      expect(check(estimate(fits: false)), [PackageCheckKind.diskLow]);
      expect(check(estimate(tooLarge: true)), [PackageCheckKind.fileTooLarge]);
      expect(
        check(estimate(full: false)),
        contains(PackageCheckKind.partialMedia),
      );
      expect(PackageCheckKind.diskLow.blocks, isTrue);
      expect(PackageCheckKind.fileTooLarge.blocks, isTrue);
      expect(PackageCheckKind.partialMedia.blocks, isTrue);
    });

    test('missing files and fonts only warn', () {
      final r = check(
        estimate(
          missing: const [
            PackageMedia(mediaId: 'm', name: 'a.mp4', clipCount: 1),
          ],
          fonts: ['Arial'],
        ),
      );
      expect(r, contains(PackageCheckKind.missingMedia));
      expect(r, contains(PackageCheckKind.systemFonts));
      expect(r.any((k) => k.blocks), isFalse);
    });

    test('5% to spare', () => expect(bytesWithReserve(1000), 1050));
  });

  test('project list entry of an imported project', () {
    ImportedFrom? from(Object? j) => ProjectSummary.fromJson('p', '/p', {
      'name': 'x',
      'importedFrom': ?j,
    }).importedFrom;
    expect(from(null), isNull);
    final full = from({'kind': 'full', 'importedAt': '2026-12-05T09:07:00Z'})!;
    expect(full.partial, isFalse);
    expect(full.at, DateTime.utc(2026, 12, 5, 9, 7).toLocal());
    expect(from({'kind': 'used_ranges'})!.partial, isTrue);
  });
}
