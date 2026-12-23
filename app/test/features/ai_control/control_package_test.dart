// autocut_control without the app: transport, framing, units, schema, CLI
// arguments and the MCP bridge (F-075).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:autocut_control/autocut_control.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

final _r = Random.secure();
String _endpoint() => Platform.isWindows
    ? '\\\\.\\pipe\\autocut-test-$pid-${_r.nextInt(1 << 32)}'
    : '${makeTempRoot().path}/t.sock';

Matcher _fails(String code) =>
    throwsA(isA<ControlException>().having((e) => e.code, 'code', code));

void main() {
  group('transport', () {
    test('large messages in both directions, several clients', () async {
      final l = await bindControl(_endpoint());
      l.connections.listen((c) async {
        await for (final line in splitLines(c.input)) {
          await c.write(encodeLine(jsonDecode(line)));
        }
        await c.close();
      });
      final big = {'t': 'Tiếng Việt ắ 🎬 ' * 20000};
      await Future.wait([
        for (var n = 0; n < 3; n++)
          () async {
            final c = await connectControl(l.endpoint);
            final lines = StreamIterator(splitLines(c.input));
            for (var i = 0; i < 5; i++) {
              await c.write(encodeLine({...big, 'i': i, 'n': n}));
              expect(await lines.moveNext(), isTrue);
              expect(jsonDecode(lines.current), {...big, 'i': i, 'n': n});
            }
            await c.close();
          }(),
      ]);
      await l.close();
    });

    test('the peer notices a close; nobody listening is an error', () async {
      final endpoint = _endpoint();
      final l = await bindControl(endpoint);
      final server = l.connections.first;
      final c = await connectControl(endpoint);
      final s = await server;
      final ended = s.input.drain<void>();
      await c.close();
      await ended.timeout(const Duration(seconds: 2));
      await s.close();
      await l.close();
      await expectLater(connectControl(endpoint), throwsA(isA<IOException>()));
    });
  });

  test('splitLines: cut characters, blank lines, limit', () async {
    final bytes = utf8.encode('{"a":"ắ"}\n\n{"b":1}\n');
    final one = Stream.fromIterable([
      for (final b in bytes) Uint8List.fromList([b]),
    ]);
    expect(await splitLines(one).toList(), ['{"a":"ắ"}', '{"b":1}']);
    expect(
      splitLines(Stream.value(Uint8List(20)), maxBytes: 10).toList(),
      throwsA(isA<MessageTooLongException>()),
    );
  });

  test('seconds <-> flicks', () {
    expect(jsonToEngine({'atSec': 1.5, 'x': 2}), {'atFl': 1058400000, 'x': 2});
    expect(jsonFromEngine({'startFl': 352800000}), {'startSec': 0.5});
  });

  group('catalogue', () {
    test('every example matches its own schema', () {
      for (final c in controlCommands) {
        checkCommand({'cmd': c.name, ...c.example});
      }
    });

    test('typos and bad parameters', () {
      expect(
        () => checkCommand({'cmd': 'clip.spilt', 'atSec': 1}),
        throwsA(
          isA<ControlException>()
              .having((e) => e.code, 'code', 'unknown_command')
              .having(
                (e) => e.details!['suggestions'],
                'suggestions',
                contains('clip.split'),
              ),
        ),
      );
      expect(
        () => checkCommand({'cmd': 'clip.split', 'atSec': 'x'}),
        _fails('bad_params'),
      );
      expect(
        () => checkCommand({'cmd': 'clip.split', 'atSec': 1, 'foo': 1}),
        _fails('bad_params'),
      );
      expect(() => checkCommand({'cmd': 'clip.split'}), _fails('bad_params'));
    });
  });

  group('CLI', () {
    Future<(int, String)> cli(List<String> args) async {
      final out = <String>[];
      final code = await runCli(
        args,
        dirs: ControlDirs(makeTempRoot().path),
        print: out.add,
      );
      return (code, out.join('\n'));
    }

    test('arguments become tool calls', () {
      CliArgs a(List<String> l) => CliArgs(l, flags: {'full'});
      expect(
        toolFor(a(['exec', '{"cmd":"x"}', '--label', 'L'])),
        (
          'command_execute',
          {
            'command': {'cmd': 'x'},
            'label': 'L',
          },
        ).matches,
      );
      expect(toolFor(a(['snapshot', '--at', '1,2.5']))!.$2, {
        'atSec': [1, 2.5],
      });
      expect(toolFor(a(['query', '--from=3', '--id', 'c_1']))!.$2, {
        'fromSec': 3,
        'ids': ['c_1'],
      });
      expect(toolFor(a(['nope'])), isNull);
    });

    test('exit codes without the app', () async {
      expect((await cli(['status'])).$1, 3);
      expect((await cli(['commands', 'clip.split'])).$1, 0);
      expect((await cli(['status', '--typo', '1'])).$1, 2);
      expect((await cli(['nope'])).$1, 2);
      expect((await cli(['exec', '{bad'])).$1, 2);
    });
  });

  group('MCP', () {
    late List<Json> sent;
    late McpServer s;
    setUp(() {
      sent = [];
      s = McpServer(dirs: ControlDirs(makeTempRoot().path), send: sent.add);
    });
    Future<Json> ask(String method, [Json params = const {}]) async {
      await s.handleLine(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': 1,
          'method': method,
          'params': params,
        }),
      );
      return sent.removeLast();
    }

    const meta = {
      'io.modelcontextprotocol/protocolVersion': mcpModernVersion,
      'io.modelcontextprotocol/clientCapabilities': <String, Object?>{},
    };

    test('initialize era', () async {
      final r = await ask('initialize', {
        'protocolVersion': '2025-06-18',
        'capabilities': <String, Object?>{},
        'clientInfo': {'name': 'claude-code', 'version': '1'},
      });
      expect((r['result']! as Map)['protocolVersion'], '2025-06-18');
      await s.handleLine(
        '{"jsonrpc":"2.0","method":"notifications/initialized"}',
      );
      expect(sent, isEmpty);
      final tools = (await ask('tools/list'))['result']! as Map;
      expect((tools['tools'] as List).length, controlTools.length);
      expect(tools.containsKey('resultType'), isFalse);
    });

    test('stateless era', () async {
      final d = (await ask('server/discover', {'_meta': meta}))['result']!;
      expect((d as Map)['resultType'], 'complete');
      expect(d['supportedVersions'], contains(mcpModernVersion));
      Object? code(Json r) => (r['error']! as Map)['code'];
      expect(code(await ask('server/discover')), -32602);
      expect(
        code(
          await ask('tools/list', {
            '_meta': {
              ...meta,
              'io.modelcontextprotocol/protocolVersion': '2030-01-01',
            },
          }),
        ),
        -32022,
      );
      expect(code(await ask('nope')), -32601);
    });

    test('tool errors are results, not protocol errors', () async {
      Future<Map<Object?, Object?>> call(String name, Json args) async =>
          (await ask('tools/call', {
                'name': name,
                'arguments': args,
              }))['result']!
              as Map;
      expect((await call('commands_list', {}))['isError'], isFalse);
      final off = await call('app_status', {});
      expect(off['isError'], isTrue);
      expect(
        ((off['content'] as List).first as Map)['text'],
        contains('app_not_running'),
      );
    });
  });
}

extension on (String, Json) {
  Matcher get matches => predicate<(String, Json)?>(
    (v) => v != null && v.$1 == $1 && equals($2).matches(v.$2, {}),
    '$this',
  );
}
