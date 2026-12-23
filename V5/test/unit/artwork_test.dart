import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:finora/core/widgets/artwork.dart';

class _Client implements HttpClient {
  final _Response response;
  Uri? requested;
  bool closed = false;
  _Client(this.response);
  @override
  Duration? connectionTimeout;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requested = url;
    return _Request(response);
  }

  @override
  void close({bool force = false}) => closed = true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request implements HttpClientRequest {
  final _Response response;
  _Request(this.response);
  @override
  Future<HttpClientResponse> close() async => response;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Response extends StreamView<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  @override
  final int contentLength;
  _Response(List<int> bytes, {this.statusCode = 200, int? length})
    : contentLength = length ?? bytes.length,
      super(Stream.value(bytes));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'links diretos são validados e imagens indisponíveis são rejeitadas',
    () async {
      final client = _Client(_Response([1, 2, 3]));
      await HttpOverrides.runZoned(() async {
        expect(await ArtworkService.fromUrl('https://example.test/icon.png'), [
          1,
          2,
          3,
        ]);
        expect(client.requested.toString(), 'https://example.test/icon.png');
        expect(client.closed, true);
        await expectLater(
          ArtworkService.fromUrl('not a link'),
          throwsFormatException,
        );
        await expectLater(
          ArtworkService.fromUrl('http://example.test/icon.png'),
          throwsFormatException,
        );
      }, createHttpClient: (_) => client);
      final unavailable = _Client(_Response([], statusCode: 404));
      await HttpOverrides.runZoned(() async {
        await expectLater(
          ArtworkService.fromUrl('https://example.test/missing.png'),
          throwsFormatException,
        );
        expect(unavailable.closed, true);
      }, createHttpClient: (_) => unavailable);
    },
  );
  testWidgets('imagem local é decodificada e armazenada em PNG', (
    tester,
  ) async {
    final result = await tester.runAsync(() async {
      final bytes = await File(
        'android/app/src/main/res/mipmap-mdpi/ic_launcher.png',
      ).readAsBytes();
      return ArtworkService.prepare(Uint8List.fromList(bytes));
    });
    expect(result, isNotNull);
    expect(base64Decode(result!).take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    await expectLater(
      ArtworkService.prepare(Uint8List(0)),
      throwsFormatException,
    );
  });
}
