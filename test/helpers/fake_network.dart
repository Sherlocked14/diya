import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Stands in for the network. It is offline until told to [serve].
class FakeNetwork implements HttpClientAdapter {
  /// What the next request gets, or null while offline.
  Future<ResponseBody> Function()? answer;

  final List<RequestOptions> requests = [];

  /// How many times the app asked for something to download with.
  int made = 0;

  int closes = 0;

  /// Runs when the app asks for that.
  void Function() onCreate = () {};

  Dio createDio() {
    made++;
    onCreate();
    return Dio()..httpClientAdapter = this;
  }

  void serve(String text, {int status = 200}) =>
      answer = () async => ResponseBody.fromString(text, status);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final answer = this.answer;
    if (answer == null) throw const SocketException('offline');
    return await answer();
  }

  @override
  void close({bool force = false}) => closes++;
}
