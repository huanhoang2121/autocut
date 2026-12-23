// File names of child clips (F-074 7, 13; A13).

import 'package:autocut/features/editor/domain/subclip_names.dart';
import 'package:flutter_test/flutter_test.dart';

String name(
  String title, {
  String? template,
  String code = 'HL03',
  int max = 80,
}) => subclipFileName(
  template: template,
  liveDate: '12042026',
  code: code,
  title: title,
  projectName: 'Phỏng vấn 04/12',
  maxTitle: max,
);

void main() {
  test('default template; invalid characters', () {
    expect(
      name('Có nên nghỉ việc không ạ?'),
      '12042026_HL03_Có nên nghỉ việc không ạ',
    );
    expect(name('Anh A/B: 50% <ok>'), '12042026_HL03_Anh A_B_ 50% _ok');
    expect(name('?? Hỏi\nđáp ...'), '12042026_HL03_Hỏi đáp');
  });

  test('an empty title takes its separator with it', () {
    for (final t in ['', '  ', '???', '...']) {
      expect(name(t), '12042026_HL03');
    }
    expect(name('', template: '{title}_{HL}'), 'HL03');
    expect(name('', template: '{title} - x {HL}'), '- x HL03');
    expect(name('', template: '{title}'), 'HL03');
    expect(name('', template: '{HL}_{title}_{ngày live}'), 'HL03_12042026');
    // Typed by the user: a real title.
    expect(name('HL06'), '12042026_HL03_HL06');
  });

  test('long titles stop at a word, whole Vietnamese letters', () {
    final long = List.filled(30, 'nghiêng').join(' ');
    final cut = cleanTitleForName(long);
    expect(cut.length, lessThanOrEqualTo(80));
    expect(cut, endsWith('nghiêng'));
    expect(cleanTitleForName('ế' * 100).length, 80);
    expect(cleanTitleForName('một hai ba', max: 7), 'một hai');
    expect(cleanTitleForName('một hai ba', max: 8), 'một hai');
  });

  test('other variables, reserved names', () {
    expect(name('x', template: '{tên dự án} {HL}'), 'Phỏng vấn 04_12 HL03');
    expect(name('con', template: '{title}'), 'con_');
    expect(name('x', template: '   '), '12042026_HL03_x');
    expect(name('x', template: 'a/b {title}.'), 'a_b x');
  });

  test('template check', () {
    expect(checkNameTemplate(defaultNameTemplate), isNull);
    expect(checkNameTemplate(' '), isNull);
    expect(checkNameTemplate('{HL}_{abc}'), (
      NameTemplateError.unknownVariable,
      '{abc}',
    ));
    expect(checkNameTemplate('{HL'), (NameTemplateError.unclosed, '{'));
    expect(checkNameTemplate('HL}'), (NameTemplateError.unclosed, '}'));
    expect(checkNameTemplate('{HL {title}'), (NameTemplateError.unclosed, '{'));
    expect(checkNameTemplate('{ngày live}'), (
      NameTemplateError.noClipName,
      '',
    ));
  });

  test('live date is the day in Vietnam', () {
    expect(liveDateOf(DateTime.utc(2026, 12, 4, 16, 59)), '12042026');
    expect(liveDateOf(DateTime.utc(2026, 12, 4, 17)), '12052026');
  });
}
