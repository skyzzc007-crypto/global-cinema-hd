/// Conservative inspection of an HLS playlist. This never decrypts media or
/// retrieves DRM keys; it only classifies manifest metadata.
enum HlsProtection { clear, aes128, sampleAes, drm, unknownEncrypted }

class HlsVariant {
  const HlsVariant({
    required this.uri,
    this.bandwidth,
    this.width,
    this.height,
    this.codecs,
  });

  final Uri uri;
  final int? bandwidth;
  final int? width;
  final int? height;
  final String? codecs;

  String get resolution => width != null && height != null
      ? '${width}x${height}'
      : '分辨率未知';
}

class HlsInspection {
  const HlsInspection({
    required this.isMasterPlaylist,
    required this.protection,
    required this.variants,
    required this.segmentCount,
    required this.hasLivePlaylist,
    required this.keyMethods,
    required this.keyFormats,
  });

  final bool isMasterPlaylist;
  final HlsProtection protection;
  final List<HlsVariant> variants;
  final int segmentCount;
  final bool hasLivePlaylist;
  final List<String> keyMethods;
  final List<String> keyFormats;

  bool get requiresDrmLicense => protection == HlsProtection.drm;
}

class HlsPlaylistInspector {
  const HlsPlaylistInspector();

  HlsInspection inspect(String text, {required Uri baseUri}) {
    final lines = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty || lines.first != '#EXTM3U') {
      throw const FormatException('不是有效的 HLS M3U8 清单（缺少 #EXTM3U）');
    }

    final variants = <HlsVariant>[];
    final methods = <String>{};
    final formats = <String>{};
    var segmentCount = 0;
    var master = false;
    var pendingVariantAttributes = <String, String>?null;
    var hasEndList = false;

    for (final line in lines) {
      if (line.startsWith('#EXT-X-STREAM-INF:')) {
        master = true;
        pendingVariantAttributes = _attributes(
          line.substring('#EXT-X-STREAM-INF:'.length),
        );
      } else if (line.startsWith('#EXT-X-KEY:') ||
          line.startsWith('#EXT-X-SESSION-KEY:')) {
        final value = line.substring(line.indexOf(':') + 1);
        final attrs = _attributes(value);
        final method = (attrs['METHOD'] ?? 'UNKNOWN').toUpperCase();
        methods.add(method);
        final keyFormat = attrs['KEYFORMAT'];
        if (keyFormat != null) formats.add(keyFormat.replaceAll('"', ''));
      } else if (line == '#EXT-X-ENDLIST') {
        hasEndList = true;
      } else if (!line.startsWith('#')) {
        if (pendingVariantAttributes != null) {
          final attrs = pendingVariantAttributes;
          final resolution = attrs['RESOLUTION']?.split('x');
          variants.add(HlsVariant(
            uri: baseUri.resolve(line),
            bandwidth: int.tryParse(attrs['AVERAGE-BANDWIDTH'] ?? '') ??
                int.tryParse(attrs['BANDWIDTH'] ?? ''),
            width: resolution != null && resolution.length == 2
                ? int.tryParse(resolution[0])
                : null,
            height: resolution != null && resolution.length == 2
                ? int.tryParse(resolution[1])
                : null,
            codecs: attrs['CODECS']?.replaceAll('"', ''),
          ));
          pendingVariantAttributes = null;
        } else {
          segmentCount++;
        }
      }
    }

    final protection = _protection(methods, formats);
    return HlsInspection(
      isMasterPlaylist: master,
      protection: protection,
      variants: List.unmodifiable(variants),
      segmentCount: segmentCount,
      hasLivePlaylist: !hasEndList,
      keyMethods: methods.toList()..sort(),
      keyFormats: formats.toList()..sort(),
    );
  }

  HlsProtection _protection(Set<String> methods, Set<String> formats) {
    if (methods.isEmpty || methods.every((method) => method == 'NONE')) {
      return HlsProtection.clear;
    }
    if (methods.contains('SAMPLE-AES-CTR') ||
        (methods.contains('SAMPLE-AES') &&
            formats.any((format) => format != 'identity'))) {
      return HlsProtection.drm;
    }
    if (methods.contains('AES-128')) return HlsProtection.aes128;
    if (methods.contains('SAMPLE-AES')) return HlsProtection.sampleAes;
    return HlsProtection.unknownEncrypted;
  }

  Map<String, String> _attributes(String value) {
    final result = <String, String>{};
    final pattern = RegExp(r'([A-Z0-9-]+)=("([^"]*)"|([^,]*))');
    for (final match in pattern.allMatches(value)) {
      result[match.group(1)!] = match.group(3) ?? match.group(4) ?? '';
    }
    return result;
  }
}
