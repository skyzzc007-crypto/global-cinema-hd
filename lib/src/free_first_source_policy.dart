import 'media_source.dart';

/// Access and quality facts reported by a provider for a candidate source.
/// Unknown access is deliberately not treated as free.
class SourceAccessInfo {
  const SourceAccessInfo({
    required this.source,
    required this.isPlayable,
    this.isFree = false,
    this.membershipRequired = false,
    this.resolutionHeight,
    this.latency,
  });

  final MediaSourceCandidate source;
  final bool isPlayable;
  final bool isFree;
  final bool membershipRequired;
  final int? resolutionHeight;
  final Duration? latency;
}

/// Orders sources for the app's free-first playback policy.
///
/// Rules:
/// 1. Only playable sources are eligible for automatic selection.
/// 2. Confirmed free sources rank ahead of paid, membership-gated, and
///    unknown-access sources.
/// 3. Within the free tier, higher resolution ranks first (4K/2K/1080p).
/// 4. If resolution is equal or unknown, lower measured latency ranks first.
/// 5. Paid sources remain visible only as explicitly labelled alternatives;
///    they are never silently selected over a free source.
class FreeFirstSourcePolicy {
  const FreeFirstSourcePolicy();

  List<SourceAccessInfo> rank(Iterable<SourceAccessInfo> candidates) {
    final result = candidates.where((item) => item.isPlayable).toList();
    result.sort((a, b) {
      final aFree = a.isFree && !a.membershipRequired;
      final bFree = b.isFree && !b.membershipRequired;
      if (aFree != bFree) return aFree ? -1 : 1;

      final aHeight = a.resolutionHeight ?? 0;
      final bHeight = b.resolutionHeight ?? 0;
      if (aHeight != bHeight) return bHeight.compareTo(aHeight);

      final aLatency = a.latency?.inMilliseconds ?? 1 << 30;
      final bLatency = b.latency?.inMilliseconds ?? 1 << 30;
      return aLatency.compareTo(bLatency);
    });
    return result;
  }

  /// The preferred minimum target when looking for a free HD source.
  /// Providers may return lower resolutions as fallback candidates.
  static const int preferredMinimumHeight = 1080;
  static const int fourKHeight = 2160;
}
