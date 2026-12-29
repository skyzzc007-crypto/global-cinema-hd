enum ViewingAccess {
  freeConfirmed,
  accountRequired,
  membershipRequired,
  rentalOrPurchase,
  unknown,
}

enum PlaybackMode {
  officialInApp,
  officialExternal,
  directAuthorizedStream,
}

class PlatformViewingOption {
  const PlatformViewingOption({
    required this.platform,
    required this.title,
    required this.watchUri,
    required this.access,
    required this.playbackMode,
    this.maxHeight,
    this.language,
    this.episodeLabel,
  });

  final String platform;
  final String title;
  final Uri watchUri;
  final ViewingAccess access;
  final PlaybackMode playbackMode;
  final int? maxHeight;
  final String? language;
  final String? episodeLabel;

  bool get isConfirmedFree => access == ViewingAccess.freeConfirmed;
}

/// Ranking for official platform results. Unknown access is never assumed free.
/// The app may show paid/unknown entries only when explicitly labelled, but
/// free confirmed options are always ranked first.
class PlatformViewingPolicy {
  const PlatformViewingPolicy();

  List<PlatformViewingOption> rank(
    Iterable<PlatformViewingOption> options,
  ) {
    final result = options.toList();
    result.sort((a, b) {
      final aFree = a.isConfirmedFree ? 0 : 1;
      final bFree = b.isConfirmedFree ? 0 : 1;
      if (aFree != bFree) return aFree.compareTo(bFree);

      final aHeight = a.maxHeight ?? 0;
      final bHeight = b.maxHeight ?? 0;
      if (aHeight != bHeight) return bHeight.compareTo(aHeight);

      return a.platform.compareTo(b.platform);
    });
    return result;
  }

  static const supportedPlatformIds = <String>{
    'bilibili',
    'youku',
    'tencent_video',
    'iqiyi',
  };

  static const preferredMinimumHeight = 1080;
  static const fourKHeight = 2160;
}
