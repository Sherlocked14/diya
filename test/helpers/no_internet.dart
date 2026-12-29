import 'dart:io';

final List<Uri> _tries = [];

/// Every address asked for since the last call, apart from this computer.
List<Uri> takeInternetTries() {
  final tries = [..._tries];
  _tries.clear();
  return tries;
}

/// Lets a test reach servers on this computer, and nothing else.
class NoInternet extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..findProxy = ((_) => 'DIRECT')
        ..connectionFactory = _connect;

  static Future<ConnectionTask<Socket>> _connect(
    Uri address,
    String? proxyHost,
    int? proxyPort,
  ) async {
    if (address.host == InternetAddress.loopbackIPv4.address) {
      return await Socket.startConnect(address.host, address.port);
    }
    _tries.add(address);
    throw SocketException('Tests may not reach $address');
  }
}
