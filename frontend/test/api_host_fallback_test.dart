/// The app must stay online even when one loopback spelling is refused.
///
/// On Windows/Chrome, `localhost`, `127.0.0.1` and `[::1]` can each behave
/// differently (IPv4 vs IPv6 listeners, proxy bypass rules). A refused
/// connection on the first host must silently fall back to the next instead
/// of showing "Can't reach the CabaGo server".
library;

import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "package:cabago_app/core/network/api_client.dart";
import "package:cabago_app/core/network/api_endpoints.dart";

class _DeadHostAdapter implements HttpClientAdapter {
  _DeadHostAdapter(this.deadHosts);

  final Set<String> deadHosts;
  final List<Uri> attempted = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    attempted.add(options.uri);
    if (deadHosts.contains(options.uri.host)) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: "Connection refused",
      );
    }
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode({"status": "ok"})),
      200,
      headers: {
        "content-type": ["application/json"],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // AuthStorage reads the token through a platform channel; without a
    // handler the plugin throws and every request dies in onRequest before
    // ever reaching the adapter.
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel("plugins.it_nomads.com/flutter_secure_storage"),
      (MethodCall call) async => null,
    );
  });

  test("a refused host falls back to the next loopback spelling", () async {
    final original = ApiConfig.activeBaseUrl;
    ApiConfig.activeBaseUrl = "http://localhost:8000/api/v1";

    final adapter = _DeadHostAdapter({"localhost"});
    ApiClient.instance.dio.httpClientAdapter = adapter;
    ApiClient.instance.dio.transformer = SyncTransformer();

    final body = await ApiClient.instance.get("/health");

    expect((body as Map)["status"], "ok");
    expect(adapter.attempted.first.host, "localhost");
    expect(adapter.attempted.last.host, "127.0.0.1");
    // The working host is remembered so later requests go straight there.
    expect(ApiConfig.activeBaseUrl, "http://127.0.0.1:8000/api/v1");

    ApiConfig.activeBaseUrl = original;
  });

  test("server origin for uploads follows the active host", () {
    final original = ApiConfig.activeBaseUrl;
    ApiConfig.activeBaseUrl = "http://127.0.0.1:8000/api/v1";
    expect(ApiConfig.serverUrl, "http://127.0.0.1:8000");

    ApiConfig.activeBaseUrl = "http://[::1]:8000/api/v1";
    expect(ApiConfig.serverUrl, "http://[::1]:8000");

    ApiConfig.activeBaseUrl = original;
  });
}
