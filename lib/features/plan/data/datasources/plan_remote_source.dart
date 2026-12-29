import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// The plan as it was last published on GitHub.
class PlanRemoteSource {
  const new(
    this._createDio, {
    this.address = _published,
    this.limit = const Duration(seconds: 10),
    this.mustBeSecure = true,
  });

  static const String _published =
      'https://raw.githubusercontent.com/Sherlocked14/diya/main/assets/plan/plan.json';

  static const int _maxBytes = 1024 * 1024;

  final Dio Function() _createDio;
  final String address;

  /// How long the whole download may take.
  final Duration limit;

  /// Whether [address] has to be https. Only a test may say no.
  final bool mustBeSecure;

  /// Throws if the text does not arrive whole and in time.
  Future<String> fetch() async {
    final uri = Uri.parse(address);
    if (mustBeSecure && !uri.isScheme('https')) {
      throw ArgumentError.value(address, 'address', 'is not secure');
    }
    // One for each download, because closing it is the only way to stop a
    // download that is still connecting.
    final dio = _createDio();
    try {
      return await _download(dio, uri).timeout(limit);
    } finally {
      dio.close(force: true);
    }
  }

  static Future<String> _download(Dio dio, Uri uri) async {
    final response = await dio.getUri<ResponseBody>(
      uri,
      options: Options(
        responseType: ResponseType.stream,
        followRedirects: false,
        validateStatus: (status) => status == 200,
      ),
    );
    final bytes = BytesBuilder(copy: false);
    await for (final part in response.data!.stream) {
      bytes.add(part);
      if (bytes.length > _maxBytes) {
        throw const FormatException('The plan is too large.');
      }
    }
    return utf8.decode(bytes.takeBytes());
  }
}
