import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:global_cinema_hd/src/media_source.dart';

void main() {
  group('MediaSourceAggregator', () {
    test('deduplicates identical playback URLs across providers', () async {
      final uri = Uri.parse('https://example.org/movie.mp4');
      final source = MediaSourceCandidate(
        id: 'one',
        title: '测试影片',
        provider: '测试来源',
        uri: uri,
        format: 'MP4',
        licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
      );
      final aggregator = MediaSourceAggregator([
        _FakeProvider('a', [source]),
        _FakeProvider('b', [source]),
      ]);

      final results = await aggregator.search('测试影片');
      expect(results, hasLength(1));
      expect(results.single.uri, uri);
    });

    test('continues when one provider fails', () async {
      final source = MediaSourceCandidate(
        id: 'two',
        title: '测试影片',
        provider: '正常来源',
        uri: Uri.parse('https://example.org/movie.m3u8'),
        format: 'M3U8',
        licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
      );
      final aggregator = MediaSourceAggregator([
        _FailingProvider(),
        _FakeProvider('working', [source]),
      ]);

      final results = await aggregator.search('测试影片');
      expect(results, hasLength(1));
      expect(results.single.provider, '正常来源');
    });
  });

  group('MediaSourceHealthChecker', () {
    test('accepts a successful HEAD response', () async {
      final client = MockClient((request) async {
        expect(request.method, 'HEAD');
        return http.Response('', 200);
      });
      final checker = MediaSourceHealthChecker(client: client);

      final result = await checker.check(Uri.parse('https://example.org/movie.mp4'));
      expect(result.available, isTrue);
      expect(result.statusCode, 200);
      checker.close();
    });

    test('falls back to a one-byte range request when HEAD is unsupported', () async {
      final client = MockClient((request) async {
        if (request.method == 'HEAD') return http.Response('', 405);
        expect(request.headers['Range'], 'bytes=0-0');
        return http.Response('', 206);
      });
      final checker = MediaSourceHealthChecker(client: client);

      final result = await checker.check(Uri.parse('https://example.org/movie.mp4'));
      expect(result.available, isTrue);
      expect(result.statusCode, 206);
      checker.close();
    });
  });
}

class _FakeProvider implements MediaSourceProvider {
  _FakeProvider(this.id, this.results);
  @override
  final String id;
  final List<MediaSourceCandidate> results;

  @override
  Future<List<MediaSourceCandidate>> search(String title) async => results;
}

class _FailingProvider implements MediaSourceProvider {
  @override
  String get id => 'failure';
  @override
  Future<List<MediaSourceCandidate>> search(String title) async {
    throw Exception('offline');
  }
}
