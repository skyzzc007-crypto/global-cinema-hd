import 'package:flutter_test/flutter_test.dart';
import 'package:global_cinema_hd/src/hls_playlist_inspector.dart';

void main() {
  const inspector = HlsPlaylistInspector();
  final base = Uri.parse('https://media.example.test/path/master.m3u8');

  test('reads master playlist variants and resolves relative URLs', () {
    final result = inspector.inspect('''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=4500000,RESOLUTION=1920x1080,CODECS="avc1.640028"
1080/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=1200000,RESOLUTION=1280x720
720/index.m3u8
''', baseUri: base);
    expect(result.isMasterPlaylist, isTrue);
    expect(result.variants, hasLength(2));
    expect(result.variants.first.uri.toString(),
        'https://media.example.test/path/1080/index.m3u8');
    expect(result.variants.first.height, 1080);
    expect(result.protection, HlsProtection.clear);
  });

  test('identifies AES-128 without mislabelling it as DRM', () {
    final result = inspector.inspect('''
#EXTM3U
#EXT-X-TARGETDURATION:6
#EXT-X-KEY:METHOD=AES-128,URI="key.bin"
#EXTINF:6,
segment-1.ts
#EXT-X-ENDLIST
''', baseUri: base);
    expect(result.protection, HlsProtection.aes128);
    expect(result.segmentCount, 1);
    expect(result.hasLivePlaylist, isFalse);
    expect(result.requiresDrmLicense, isFalse);
  });

  test('identifies common SAMPLE-AES DRM key formats', () {
    final result = inspector.inspect('''
#EXTM3U
#EXT-X-SESSION-KEY:METHOD=SAMPLE-AES,URI="skd://asset",KEYFORMAT="com.apple.streamingkeydelivery"
#EXTINF:4,
segment.m4s
''', baseUri: base);
    expect(result.protection, HlsProtection.drm);
    expect(result.requiresDrmLicense, isTrue);
    expect(result.hasLivePlaylist, isTrue);
  });

  test('rejects non-HLS text', () {
    expect(
      () => inspector.inspect('not a playlist', baseUri: base),
      throwsFormatException,
    );
  });
}
