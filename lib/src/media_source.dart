import 'package:http/http.dart' as http;

/// A normalized, directly playable media source discovered from a provider.
class MediaSourceCandidate {
  const MediaSourceCandidate({
    required this.id,
    required this.title,
    required this.provider,
    required this.uri,
    required this.format,
    required this.licenseUrl,
    this.quality = '未知',
    this.language = '未知',
  });

  final String id;
  final String title;
  final String provider;
  final Uri uri;
  final String format;
  final String licenseUrl;
  final String quality;
  final String language;
}

/// Each provider must return only sources it is allowed to expose.
abstract interface class MediaSourceProvider {
  String get id;
  Future<List<MediaSourceCandidate>> search(String title);
}

class MediaSourceAggregator {
  const MediaSourceAggregator(this.providers);
  final List<MediaSourceProvider> providers;

  Future<List<MediaSourceCandidate>> search(String title) async {
    final results = await Future.wait(
      providers.map((provider) async {
        try {
          return await provider.search(title);
        } catch (_) {
          return <MediaSourceCandidate>[];
        }
      }),
    );
    final unique = <String, MediaSourceCandidate>{};
    for (final candidate in results.expand((items) => items)) {
      unique.putIfAbsent(candidate.uri.toString(), () => candidate);
    }
    return unique.values.toList();
  }
}

class SourceHealth {
  const SourceHealth({
    required this.available,
    required this.latency,
    this.statusCode,
  });

  final bool available;
  final Duration latency;
  final int? statusCode;
}

/// Performs a lightweight HEAD check, then a one-byte Range request when HEAD
/// is unsupported or rejected by the host.
class MediaSourceHealthChecker {
  MediaSourceHealthChecker({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<SourceHealth> check(Uri uri) async {
    final stopwatch = Stopwatch()..start();
    int? statusCode;
    try {
      final head = await _client.head(uri).timeout(const Duration(seconds: 8));
      statusCode = head.statusCode;
      if (statusCode >= 200 && statusCode < 400) {
        stopwatch.stop();
        return SourceHealth(
          available: true,
          latency: stopwatch.elapsed,
          statusCode: statusCode,
        );
      }
    } catch (_) {
      // Some hosts reject HEAD; try a tiny ranged GET instead.
    }

    try {
      final request = http.Request('GET', uri)
        ..headers['Range'] = 'bytes=0-0';
      final response = await _client.send(request)
          .timeout(const Duration(seconds: 8));
      statusCode = response.statusCode;
      await response.stream.listen((_) {}).cancel();
      stopwatch.stop();
      return SourceHealth(
        available: statusCode >= 200 && statusCode < 400,
        latency: stopwatch.elapsed,
        statusCode: statusCode,
      );
    } catch (_) {
      stopwatch.stop();
      return SourceHealth(
        available: false,
        latency: stopwatch.elapsed,
        statusCode: statusCode,
      );
    }
  }

  void close() => _client.close();
}
