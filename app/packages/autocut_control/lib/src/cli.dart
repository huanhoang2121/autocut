// The `autocut` command line tool: every tool of the channel for scripts.
// Prints one JSON result on stdout.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'client.dart';
import 'discovery.dart';
import 'mcp.dart';
import 'protocol.dart';
import 'tools.dart';

const _usage = '''
Autocut từ dòng lệnh. App phải đang mở và đã bật Cài đặt → Kênh điều khiển cho AI.
Kết quả là JSON trên stdout. Thời gian tính bằng giây.

  autocut status                         trạng thái app và dự án đang mở
  autocut instances                      các cửa sổ Autocut đang bật kênh
  autocut get [--full]                   toàn bộ dự án
  autocut query [--from 10] [--to 30] [--id c_1] [--track t_main] [--type text]
  autocut commands [<tên lệnh>]          danh mục lệnh sửa, hoặc mô tả một lệnh
  autocut exec '<lệnh JSON>' [--label ..] [--expect-revision N]
  autocut batch <file.json | ->          mảng lệnh, 1 bước hoàn tác, hỏng một là bỏ hết
  autocut undo | redo                    chỉ bước do chính công cụ này tạo
  autocut seek <giây> | play | pause
  autocut snapshot [--at 12.5,20] [--size 960] [-o <thư mục>]
  autocut import <file..> [--to-timeline]
  autocut projects | create <tên> [--aspect 9:16] | open <id> | close
  autocut captions [--start 10] [--end 40] [--clip c_1] [--words 3] [--wait]
                                         nhận dạng tiếng Việt và tạo phụ đề
  autocut captions-status [--srt] | captions-cancel
  autocut profanity [--start 10] [--end 40] [--clip c_1] [--apply] [--mode mute] [--wait]
                                         quét từ tục; --apply che luôn các từ chắc chắn
  autocut profanity-status | profanity-cancel
  autocut export <file.mp4> [--short-side 1080] [--fps 30] [--quality high]
                 [--encoder quality] [--subclip s_1] [--wait]
  autocut export-status [<id>] | export-cancel <id>
  autocut watch                          in mỗi thay đổi một dòng JSON
  autocut call <tool> ['<tham số JSON>'] gọi thẳng một tool
  autocut mcp                            máy chủ MCP qua stdio cho trợ lý AI

Tuỳ chọn chung: --project <id|tên>, --pid <n>, --client <tên hiện trong app>
Mã thoát: 0 xong · 1 lệnh lỗi · 2 sai tham số · 3 app chưa chạy hoặc kênh tắt
          4 không được vào · 5 bị từ chối · 6 đang bận, thử lại · 7 dự án đã đổi
''';

int exitCodeFor(Json result) {
  if (result['ok'] == true) return 0;
  return switch (result['code']) {
    ControlError.badParams ||
    ControlError.unknownCommand ||
    ControlError.unknownTool => 2,
    ControlError.appNotRunning ||
    ControlError.channelDisabled ||
    ControlError.appExiting => 3,
    ControlError.unauthorized ||
    ControlError.tooManyClients ||
    ControlError.protocolVersion => 4,
    ControlError.denied || ControlError.notAllowed => 5,
    ControlError.userBusy ||
    ControlError.queueFull ||
    ControlError.rateLimited => 6,
    ControlError.revisionConflict => 7,
    _ => 1,
  };
}

/// Options (`--name value`, repeatable) and the remaining words.
class CliArgs {
  CliArgs(List<String> args, {this.flags = const {}}) {
    for (var i = 0; i < args.length; i++) {
      final a = args[i];
      if (a == '-o') {
        _add('out', _value(args, ++i, a));
      } else if (a.startsWith('--') && a.length > 2) {
        final eq = a.indexOf('=');
        final name = a.substring(2, eq < 0 ? null : eq);
        if (flags.contains(name)) {
          _add(name, 'true');
        } else {
          _add(name, eq < 0 ? _value(args, ++i, a) : a.substring(eq + 1));
        }
      } else {
        rest.add(a);
      }
    }
  }

  final Set<String> flags;
  final Map<String, List<String>> _options = {};
  final List<String> rest = [];
  final Set<String> _used = {};

  void _add(String k, String v) => (_options[k] ??= []).add(v);

  static String _value(List<String> args, int i, String name) =>
      i < args.length ? args[i] : throw usageError('$name cần một giá trị');

  List<String> all(String name) {
    _used.add(name);
    return _options[name] ?? const [];
  }

  String? one(String name) => all(name).lastOrNull;
  bool flag(String name) => one(name) != null;

  num? number(String name) {
    final v = one(name);
    return v == null
        ? null
        : num.tryParse(v) ?? (throw usageError('--$name phải là số'));
  }

  int? integer(String name) {
    final v = one(name);
    return v == null
        ? null
        : int.tryParse(v) ?? (throw usageError('--$name phải là số nguyên'));
  }

  /// Call after reading every option: a mistyped one is an error.
  void done() {
    final unknown = _options.keys.where((k) => !_used.contains(k));
    if (unknown.isNotEmpty) {
      throw usageError('không có tuỳ chọn --${unknown.first}');
    }
  }

  String arg(int i, String what) =>
      i < rest.length ? rest[i] : throw usageError('thiếu $what');
}

ControlException usageError(String message) =>
    ControlException(ControlError.badParams, message);

Object? _parseJson(String text, String what) {
  try {
    return jsonDecode(text.startsWith('\uFEFF') ? text.substring(1) : text);
  } on FormatException catch (e) {
    throw usageError('$what không phải JSON hợp lệ: ${e.message}');
  }
}

/// Tool and arguments for a command line, or null when it is not a tool
/// call.
(String, Json)? toolFor(CliArgs a) {
  final x = a.rest;
  if (x.isEmpty) return null;
  Json edit(Json args) => {
    ...args,
    'label': ?a.one('label'),
    'expectRevision': ?a.integer('expect-revision'),
  };
  num seconds(String s) =>
      num.tryParse(s) ?? (throw usageError('"$s" không phải số giây'));
  switch (x.first) {
    case 'status':
      return ('app_status', {});
    case 'get':
      return ('project_get_state', {if (a.flag('full')) 'detail': 'full'});
    case 'query':
      return (
        'timeline_query',
        {
          'fromSec': ?a.number('from'),
          'toSec': ?a.number('to'),
          'trackId': ?a.one('track'),
          if (a.all('id') case final ids when ids.isNotEmpty) 'ids': ids,
          if (a.all('type') case final t when t.isNotEmpty) 'types': t,
          if (a.flag('full')) 'detail': 'full',
          'limit': ?a.integer('limit'),
          'cursor': ?a.integer('cursor'),
        },
      );
    case 'commands':
      return x.length > 1
          ? ('commands_describe', {'names': x.sublist(1)})
          : ('commands_list', {});
    case 'exec':
      return (
        'command_execute',
        edit({'command': _parseJson(a.arg(1, 'lệnh JSON'), 'lệnh')}),
      );
    case 'undo':
      return ('history_undo', {});
    case 'redo':
      return ('history_redo', {});
    case 'seek':
      return ('playhead_seek', {'atSec': seconds(a.arg(1, 'số giây'))});
    case 'play':
      return ('playback_play', {});
    case 'pause':
      return ('playback_pause', {});
    case 'snapshot':
      return (
        'preview_snapshot',
        {
          if (a.one('at') case final at?)
            'atSec': [for (final s in at.split(',')) seconds(s.trim())],
          'maxSide': ?a.integer('size'),
        },
      );
    case 'import':
      a.arg(1, 'đường dẫn file');
      return (
        'media_import',
        {
          'paths': [for (final f in x.sublist(1)) p.absolute(f)],
          if (a.flag('to-timeline')) 'toTimeline': true,
        },
      );
    case 'projects':
      return ('project_list', {});
    case 'create':
      return (
        'project_create',
        {
          'name': a.arg(1, 'tên dự án'),
          'aspect': ?a.one('aspect'),
          'creatorId': ?a.one('creator'),
        },
      );
    case 'open':
      return ('project_open', {'projectId': a.arg(1, 'mã dự án')});
    case 'close':
      return ('project_close', {});
    case 'captions':
      return (
        'captions_generate',
        {
          if (a.all('clip') case final ids when ids.isNotEmpty) 'clipIds': ids,
          'startSec': ?a.number('start'),
          'endSec': ?a.number('end'),
          'maxWords': ?a.integer('words'),
        },
      );
    case 'captions-status':
      return ('captions_status', {if (a.flag('srt')) 'srt': true});
    case 'captions-cancel':
      return ('captions_cancel', {});
    case 'profanity':
      return (
        'profanity_scan',
        {
          if (a.all('clip') case final ids when ids.isNotEmpty) 'clipIds': ids,
          'startSec': ?a.number('start'),
          'endSec': ?a.number('end'),
          if (a.flag('apply')) 'apply': true,
          'mode': ?a.one('mode'),
          'sound': ?a.one('sound'),
        },
      );
    case 'profanity-status':
      return ('profanity_status', {});
    case 'profanity-cancel':
      return ('profanity_cancel', {});
    case 'export':
      return (
        'export_start',
        {
          'path': p.absolute(a.arg(1, 'file đích')),
          'shortSide': ?a.integer('short-side'),
          'fps': ?a.integer('fps'),
          'quality': ?a.one('quality'),
          'encoder': ?a.one('encoder'),
          'subclipId': ?a.one('subclip'),
        },
      );
    case 'export-status':
      return (
        'export_status',
        {if (x.length > 1) 'exportId': int.tryParse(x[1]) ?? -1},
      );
    case 'export-cancel':
      return (
        'export_cancel',
        {'exportId': int.tryParse(a.arg(1, 'mã tác vụ xuất')) ?? -1},
      );
    case 'call':
      return (
        a.arg(1, 'tên tool'),
        x.length > 2
            ? (_parseJson(x[2], 'tham số') as Map).cast<String, Object?>()
            : {},
      );
  }
  return null;
}

/// Runs the command line; returns the exit code.
Future<int> runCli(
  List<String> args, {
  ControlDirs? dirs,
  void Function(String line)? print,
  Future<String> Function()? readStdin,
}) async {
  final out = print ?? (String s) => stdout.add(utf8.encode('$s\n'));
  int finish(Json r) {
    out(const JsonEncoder.withIndent('  ').convert(r));
    return exitCodeFor(r);
  }

  ControlClient? client;
  try {
    final a = CliArgs(
      args,
      flags: {'full', 'to-timeline', 'wait', 'srt', 'apply', 'help'},
    );
    if (a.flag('help') || a.rest.isEmpty || a.rest.first == 'help') {
      out(_usage);
      return a.rest.isEmpty && !a.flag('help') ? 2 : 0;
    }
    final where = dirs ?? ControlDirs.forCurrentUser();
    final project = a.one('project');
    final pid = a.integer('pid');
    final name = a.one('client') ?? 'autocut CLI';
    Future<ControlClient> connect() async =>
        client ??= await ControlClient.connect(
          where,
          clientName: name,
          project: project,
          pid: pid,
        );

    switch (a.rest.first) {
      case 'mcp':
        a.done();
        await runMcp(where, project: project, pid: pid);
        return 0;
      case 'instances':
        a.done();
        return finish({
          'ok': true,
          'instances': [
            for (final i in where.readInstances())
              {...i.toJson()}
                ..remove('token')
                ..remove('endpoint'),
          ],
        });
      case 'watch':
        a.done();
        final c = await connect();
        final sub = c.events.listen((e) => out(jsonEncode(e)));
        await c.closed;
        await sub.cancel();
        return 0;
    }

    (String, Json)? call;
    if (a.rest.first == 'batch') {
      final src = a.arg(1, 'file lệnh (hoặc -)');
      final String text;
      if (src == '-') {
        text = await (readStdin ?? _stdinText)();
      } else {
        try {
          text = await File(src).readAsString();
        } on FileSystemException catch (e) {
          throw usageError('không đọc được $src: ${e.message}');
        }
      }
      final v = _parseJson(text, src);
      call = (
        'command_batch',
        {
          if (v is Map) ...v.cast<String, Object?>() else 'commands': v,
          'label': ?a.one('label'),
          'expectRevision': ?a.integer('expect-revision'),
        },
      );
    } else {
      call = toolFor(a);
    }
    final wait = a.flag('wait');
    final outDir = a.one('out');
    a.done();
    if (call == null) {
      throw ControlException(
        ControlError.badParams,
        'không có lệnh "${a.rest.first}" — xem "autocut help"',
        details: {'tools': controlToolsByName.keys.toList()},
      );
    }
    var r = await callTool(call.$1, call.$2, connect);
    if (wait && call.$1 == 'export_start' && r['ok'] == true) {
      final id = r['exportId'];
      do {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final s = await client!.call('export_status', {'exportId': id});
        if (s['ok'] != true) return finish(s);
        r = {
          'ok': true,
          ...((s['exports']! as List).single as Map).cast<String, Object?>(),
        };
      } while (r['state'] == 'running');
      if (r['state'] != 'done') r = {...r, 'ok': false};
    }
    final status = switch (call.$1) {
      'captions_generate' => 'captions_status',
      'profanity_scan' => 'profanity_status',
      _ => null,
    };
    if (wait && status != null && r['ok'] == true) {
      do {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        r = await client!.call(status, {});
        if (r['ok'] != true) return finish(r);
      } while (r['state'] == 'running');
      if (r['state'] != 'done') r = {...r, 'ok': false};
    }
    if (outDir != null && r['images'] is List) {
      r = _copyImages(r, outDir);
    }
    return finish(r);
  } on ControlException catch (e) {
    return finish(e.toResult());
  } finally {
    await client?.close();
  }
}

Future<String> _stdinText() => utf8.decoder.bind(stdin).join();

/// Copies snapshots to [dir] under names that are not taken.
Json _copyImages(Json r, String dir) {
  Directory(dir).createSync(recursive: true);
  return {
    ...r,
    'images': [
      for (final i in (r['images']! as List).cast<Map<Object?, Object?>>())
        () {
          final stem = 'snapshot_${(i['atSec']! as num).toStringAsFixed(3)}';
          var to = p.join(dir, '$stem.png');
          for (var n = 2; File(to).existsSync(); n++) {
            to = p.join(dir, '${stem}_$n.png');
          }
          File(i['path']! as String).copySync(to);
          return {...i.cast<String, Object?>(), 'path': p.absolute(to)};
        }(),
    ],
  };
}
