import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:diya/features/plan/data/datasources/plan_remote_source.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_network.dart';

const int _oneMegabyte = 1024 * 1024;

void main() {
  test('it asks GitHub for the published plan', () async {
    final network = FakeNetwork()..serve('the plan');
    expect(await PlanRemoteSource(network.createDio).fetch(), 'the plan');
    expect(
      network.requests.single.uri.toString(),
      'https://raw.githubusercontent.com/Sherlocked14/diya/main/assets/plan/plan.json',
    );
    expect(network.closes, 1);
  });

  test('ten seconds is the limit', () {
    fakeAsync((async) {
      final network = FakeNetwork()
        ..answer = () => Completer<ResponseBody>().future;
      Object? error;
      unawaited(
        PlanRemoteSource(network.createDio)
            .fetch()
            .then<void>((_) {}, onError: (Object e) => error = e),
      );
      async.elapse(const Duration(milliseconds: 9999));
      expect(error, isNull);
      expect(network.closes, 0);
      async.elapse(const Duration(milliseconds: 1));
      expect(error, isA<TimeoutException>());
      expect(network.closes, 1);
    });
  });

  test('only a secure address is asked', () async {
    final network = FakeNetwork()..serve('the plan');
    final source = PlanRemoteSource(
      network.createDio,
      address: 'http://raw.githubusercontent.com/plan.json',
    );
    await expectLater(source.fetch(), throwsArgumentError);
    expect(network.made, 0);
  });

  group('over a real connection', () {
    late HttpServer server;
    late List<HttpRequest> requests;

    PlanRemoteSource source({Duration limit = const Duration(seconds: 10)}) =>
        PlanRemoteSource(
          Dio.new,
          address: 'http://${server.address.address}:${server.port}/plan.json',
          limit: limit,
          mustBeSecure: false,
        );

    Future<void> serve(FutureOr<void> Function(HttpRequest) handle) async {
      requests = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
        ..listen((request) async {
          requests.add(request);
          await handle(request);
        });
      addTearDown(() => server.close(force: true));
    }

    Future<void> serveBytes(List<int> bytes, {int status = 200}) =>
        serve((request) {
          request.response
            ..statusCode = status
            ..add(bytes);
          return request.response.close();
        });

    /// Serves [start] and then hands over the bare connection.
    Future<Socket> serveStart(String start) async {
      final connection = Completer<Socket>();
      await serve((request) async {
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.write(start);
        connection.complete(socket);
      });
      return await connection.future;
    }

    test('the text arrives whole, and nothing personal is sent', () async {
      // Long enough to come in several parts, which cut letters in two.
      final text = 'दीया چراغ ' * 20000;
      await serve((request) {
        request.response.add(utf8.encode(text));
        return request.response.close();
      });
      server.autoCompress = true;
      expect(await source().fetch(), text);

      final [request] = requests;
      expect(request.method, 'GET');
      expect(request.uri.toString(), '/plan.json');
      final headers = <String, String>{};
      request.headers.forEach((name, values) => headers[name] = '$values');
      expect(
        headers.keys,
        unorderedEquals(['host', 'user-agent', 'accept-encoding']),
      );
      expect(headers['user-agent'], matches(r'^\[Dart/[\d.]+ \(dart:io\)\]$'));
    });

    for (final status in [201, 204, 206, 304, 403, 404, 429, 500]) {
      test('status $status is refused', () async {
        await serveBytes(
          status == 204 || status == 304 ? [] : [65],
          status: status,
        );
        await expectLater(source().fetch(), throwsA(isA<DioException>()));
      });
    }

    test('a redirect is refused, not followed', () async {
      await serve((request) {
        if (request.uri.path == '/other') {
          request.response.write('from elsewhere');
          return request.response.close();
        }
        return request.response.redirect(Uri(path: '/other'));
      });
      await expectLater(source().fetch(), throwsA(isA<DioException>()));
      expect(requests, hasLength(1));
    });

    test('a computer that does not answer is refused', () async {
      await serve((_) {});
      final unreachable = source();
      await server.close(force: true);
      await expectLater(unreachable.fetch(), throwsA(isA<DioException>()));
    });

    test('a body that stops half way is refused', () async {
      final connection = serveStart(
        'HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\n{"formatVersion": 1',
      );
      await pumpEventQueue();
      final download = source().fetch();
      final refused = expectLater(download, throwsA(anything));
      final socket = await connection;
      await socket.flush();
      await socket.close();
      await refused;
    });

    test('malformed UTF-8 is refused', () async {
      await serveBytes([...utf8.encode('{"title": "'), 0xC3, 0x28, 0x22, 0x7D]);
      await expectLater(source().fetch(), throwsFormatException);
    });

    test('a byte order mark is not part of the text', () async {
      await serveBytes([0xEF, 0xBB, 0xBF, ...utf8.encode('{}')]);
      expect(await source().fetch(), '{}');
    });

    test('an empty body is an empty text', () async {
      await serveBytes([]);
      expect(await source().fetch(), isEmpty);
    });

    test('one megabyte is allowed', () async {
      await serveBytes(List.filled(_oneMegabyte, 65));
      expect(await source().fetch(), hasLength(_oneMegabyte));
    });

    test('one byte more is refused', () async {
      await serveBytes(List.filled(_oneMegabyte + 1, 65));
      await expectLater(source().fetch(), throwsFormatException);
    });

    test('a body without an end is left, and the connection closed', () async {
      final connection = serveStart('HTTP/1.1 200 OK\r\n\r\n');
      await pumpEventQueue();
      final refused = expectLater(source().fetch(), throwsFormatException);
      final socket = await connection;
      final part = List.filled(_oneMegabyte ~/ 8, 65);
      final sending = Timer.periodic(
        const Duration(milliseconds: 1),
        (_) => socket.add(part),
      );
      addTearDown(sending.cancel);
      final gone = _whenGone(socket);
      await refused;
      await gone;
    });

    test('a silent server is left at the limit, and the connection '
        'closed', () async {
      final connection = serveStart('');
      await pumpEventQueue();
      final refused = expectLater(
        source(limit: const Duration(milliseconds: 200)).fetch(),
        throwsA(isA<TimeoutException>()),
      );
      final gone = _whenGone(await connection);
      await refused;
      await gone;
    });

    test('the limit is for the whole download, however steadily it '
        'comes', () async {
      final connection = serveStart('HTTP/1.1 200 OK\r\n\r\n');
      await pumpEventQueue();
      final refused = expectLater(
        source(limit: const Duration(milliseconds: 300)).fetch(),
        throwsA(isA<TimeoutException>()),
      );
      final socket = await connection;
      final sending = Timer.periodic(
        const Duration(milliseconds: 20),
        (_) => socket.write(' '),
      );
      addTearDown(sending.cancel);
      final gone = _whenGone(socket);
      await refused;
      await gone;
    });
  });
}

/// Completes once the other end has closed the connection.
Future<void> _whenGone(Socket socket) {
  final gone = Completer<void>();
  void end([Object? _]) {
    if (!gone.isCompleted) gone.complete();
  }

  unawaited(socket.done.then(end, onError: end));
  socket.listen((_) {}, onDone: end, onError: end);
  return gone.future.timeout(const Duration(seconds: 3));
}
