import 'dart:convert';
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

class InternetArchiveProvider implements MediaSourceProvider {
  InternetArchiveProvider({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static final RegExp _allowedLicense = RegExp(
    r'creativecommons\.org/(licenses/by(-sa)?/|publicdomain/(zero|mark)/)',
    caseSensitive: false,
  );

  @override
  String get id => 'internet_archive';

  bool _hasExplicitOpenLicense(String? license) =>
      license != null && _allowedLicense.hasMatch(license);

  @override
  Future<List<MediaSourceCandidate>> search(String title) async {
    final query = 'mediatype:movies AND title:("${title.replaceAll('"', '')}")';
    final searchUri = Uri.parse('https://archive.org/advancedsearch.php').replace(
      query: 'q=${Uri.encodeQueryComponent(query)}'
          '&fl%5B%5D=identifier&fl%5B%5D=title&fl%5B%5D=licenseurl'
          '&rows=12&page=1&output=json',
    );
    final response = await _client.get(searchUri).timeout(const Duration(seconds: 18));
    if (response.statusCode != 200) {
      throw Exception('Internet Archive 搜索失败（HTTP ${response.statusCode}）');
    }
    final root = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final responseBody = root['response'] as Map<String, dynamic>? ?? {};
    final docs = responseBody['docs'] as List<dynamic>? ?? const [];
    final candidates = <MediaSourceCandidate>[];

    for (final value in docs) {
      if (value is! Map<String, dynamic>) continue;
      final identifier = value['identifier']?.toString() ?? '';
      final itemTitle = value['title']?.toString() ?? title;
      final license = value['licenseurl']?.toString();
      if (identifier.isEmpty || !_hasExplicitOpenLicense(license)) continue;

      try {
        final metadataUri = Uri.https('archive.org', '/metadata/$identifier');
        final metadataResponse = await _client.get(metadataUri)
            .timeout(const Duration(seconds: 12));
        if (metadataResponse.statusCode != 200) continue;
        final metadata = jsonDecode(utf8.decode(metadataResponse.bodyBytes))
            as Map<String, dynamic>;
        final files = metadata['files'] as List<dynamic>? ?? const [];
        final playable = files.whereType<Map<String, dynamic>>().where((file) {
          final name = (file['name'] ?? '').toString().toLowerCase();
          final isPublic = file['private'] != 'true' && file['private'] != true;
          return isPublic &&
              (name.endsWith('.mp4') || name.endsWith('.webm') || name.endsWith('.ogv'));
        }).toList()
          ..sort((a, b) {
            int rank(Map<String, dynamic> file) {
              final name = (file['name'] ?? '').toString().toLowerCase();
              if (name.endsWith('.mp4')) return 0;
              if (name.endsWith('.webm')) return 1;
              return 2;
            }
            return rank(a).compareTo(rank(b));
          });
        if (playable.isEmpty) continue;

        final fileName = playable.first['name'].toString();
        final mediaUri = Uri.parse(
          'https://archive.org/download/$identifier/${Uri.encodeComponent(fileName)}',
        );
        final extension = fileName.split('.').last.toLowerCase();
        candidates.add(MediaSourceCandidate(
          id: '$identifier/$fileName',
          title: itemTitle,
          provider: 'Internet Archive',
          uri: mediaUri,
          format: extension.toUpperCase(),
          licenseUrl: license!,
        ));
      } catch (_) {
        // A single malformed or unavailable item must not abort other results.
      }
    }
    return candidates;
  }

  void close() => _client.close();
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
