// Edits from AI clients, one at a time, never in the middle of an edit of
// the user (F-075 AC 31-33).

import 'dart:async';
import 'dart:collection';

import 'package:autocut_control/autocut_control.dart';

class AiEditQueue {
  AiEditQueue({required this.userBusy, this.busyTimeout = _busyTimeout});

  static const _busyTimeout = Duration(seconds: 5);
  static const maxPerClient = 20;
  static const commandsPerSecond = 50;

  final bool Function() userBusy;
  final Duration busyTimeout;

  final Queue<_Job> _jobs = Queue();
  final Map<Object, int> _waiting = {};
  final Map<Object, _Bucket> _buckets = {};
  bool _running = false;

  /// Queues [body] for [client]; [cost] = number of commands. [body] must
  /// only call the engine's synchronous functions, so that nothing of the
  /// user can land between its steps.
  Future<T> run<T>(Object client, int cost, Future<T> Function() body) {
    final wait = (_buckets[client] ??= _Bucket()).take(cost);
    if (wait > 0) {
      throw ControlException(
        ControlError.rateLimited,
        'more than $commandsPerSecond commands per second',
        retryAfterMs: wait,
      );
    }
    if ((_waiting[client] ?? 0) >= maxPerClient) {
      throw const ControlException(
        ControlError.queueFull,
        '$maxPerClient commands are already waiting',
        retryAfterMs: 500,
      );
    }
    _waiting[client] = (_waiting[client] ?? 0) + 1;
    final done = Completer<T>();
    _jobs.add(
      _Job(client, () async {
        try {
          done.complete(await body());
        } on Object catch (e, s) {
          done.completeError(e, s);
        }
      }, done.completeError),
    );
    if (!_running) unawaited(_drain());
    return done.future;
  }

  Future<void> _drain() async {
    _running = true;
    while (_jobs.isNotEmpty) {
      final job = _jobs.first;
      final waited = Stopwatch()..start();
      // A new event-loop turn: no unfinished step of a user edit is pending.
      do {
        await Future<void>.delayed(
          waited.elapsedMilliseconds == 0
              ? Duration.zero
              : const Duration(milliseconds: 15),
        );
      } while (_jobs.contains(job) &&
          userBusy() &&
          waited.elapsed < busyTimeout);
      if (!_jobs.remove(job)) continue; // cancelled while waiting
      _waiting[job.client] = _waiting[job.client]! - 1;
      if (userBusy()) {
        job.fail(
          const ControlException(
            ControlError.userBusy,
            'the user is in the middle of an edit',
            retryAfterMs: 1000,
          ),
        );
      } else {
        await job.run();
      }
    }
    _running = false;
  }

  /// Fails what waits, for one client or for all.
  void cancel(ControlException error, {Object? client}) {
    for (final j in _jobs.toList()) {
      if (client != null && j.client != client) continue;
      _jobs.remove(j);
      _waiting[j.client] = _waiting[j.client]! - 1;
      j.fail(error);
    }
  }

  void forget(Object client) {
    _waiting.remove(client);
    _buckets.remove(client);
  }
}

class _Job {
  _Job(this.client, this.run, this._fail);

  final Object client;
  final Future<void> Function() run;
  final void Function(Object error) _fail;

  void fail(ControlException e) => _fail(e);
}

/// [AiEditQueue.commandsPerSecond] on average. A batch may overdraw once by
/// up to one second, so it never has to be cut.
class _Bucket {
  double _tokens = AiEditQueue.commandsPerSecond.toDouble();
  final Stopwatch _clock = Stopwatch()..start();

  /// 0 when allowed, else the milliseconds to wait.
  int take(int cost) {
    const max = AiEditQueue.commandsPerSecond;
    _tokens += _clock.elapsedMicroseconds * max / 1e6;
    if (_tokens > max) _tokens = max.toDouble();
    _clock.reset();
    if (_tokens < 1) return ((1 - _tokens) * 1000 / max).ceil();
    _tokens -= cost > max ? max : cost;
    return 0;
  }
}
