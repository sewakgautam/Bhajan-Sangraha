import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../l10n/app_localizations.dart';
import '../services/ad_service.dart';

/// Lazy-loaded YouTube embed shown on the bhajan detail screen when a
/// bhajan has a `youtube_url`. Uses [YoutubePlayerThumbnail] so the WebView
/// (and network request) is only created after the user taps play — the
/// detail screen swipes through a whole list of bhajans via [PageView], so
/// eagerly building a player per page would be wasteful.
///
/// NOTE: this deliberately does NOT force `displayWithHybridComposition` on
/// the underlying WebView. That does fix the video rendering above other
/// widgets (e.g. the header) while scrolling — but on at least one real
/// device it broke video rendering entirely (GPU buffer allocation
/// failures: "GetGpuPixelFormat: No map for format", "GraphicBufferAllocator:
/// Failed to allocate"). A visible-but-occasionally-misordered video beats a
/// blank one, so stick with the package's default (non-hybrid) composition
/// unless a safer fix is found.
///
/// Shown as a full-width 16:9 preview card — tapping it plays inline within
/// that same card; the player's own fullscreen button (enabled below) is
/// how it's actually watched comfortably. Once the video finishes, a native
/// ad fills the same slot (see [_VideoEndAd]) — that's the moment users are
/// naturally pausing anyway, and it's the one placement that doesn't cost a
/// tap or interrupt anything.
class YoutubePlayerSection extends StatefulWidget {
  const YoutubePlayerSection({super.key, required this.youtubeUrl});

  final String youtubeUrl;

  @override
  State<YoutubePlayerSection> createState() => _YoutubePlayerSectionState();
}

class _YoutubePlayerSectionState extends State<YoutubePlayerSection> {
  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _playerSubscription;
  bool _videoEnded = false;

  @override
  void initState() {
    super.initState();
    final videoId = YoutubePlayerController.convertUrlToId(widget.youtubeUrl);
    if (videoId != null) {
      final controller = YoutubePlayerController.fromVideoId(
        videoId: videoId,
        autoPlay: false,
        params: const YoutubePlayerParams(showFullscreenButton: true),
      );
      _controller = controller;
      _playerSubscription = controller.stream.listen((value) {
        if (value.playerState == PlayerState.ended && !_videoEnded) {
          setState(() => _videoEnded = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _playerSubscription?.cancel();
    _controller?.close();
    super.dispose();
  }

  void _watchAgain() {
    final controller = _controller;
    if (controller == null) return;
    setState(() => _videoEnded = false);
    controller.seekTo(seconds: 0, allowSeekAhead: true);
    controller.playVideo();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _videoEnded
                  ? const _VideoEndAd()
                  : YoutubePlayerThumbnail(
                      controller: controller,
                      thumbnailQuality: ThumbnailQuality.high,
                    ),
            ),
          ),
          const SizedBox(height: 10),
          if (_videoEnded)
            InkWell(
              onTap: _watchAgain,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(Icons.replay, size: 16, color: colorScheme.tertiary),
                    const SizedBox(width: 6),
                    Text(
                      l10n.watchAgain,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                    ),
                  ],
                ),
              ),
            )
          else
            Row(
              children: [
                Icon(Icons.smart_display_outlined, size: 16, color: colorScheme.tertiary),
                const SizedBox(width: 6),
                Text(
                  l10n.watchOnYoutube,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A native ad filling the same 16:9 slot the video just occupied. Only
/// constructed once a video actually finishes, so it's never requested for
/// a video someone didn't watch through.
class _VideoEndAd extends StatefulWidget {
  const _VideoEndAd();

  @override
  State<_VideoEndAd> createState() => _VideoEndAdState();
}

class _VideoEndAdState extends State<_VideoEndAd> {
  NativeAd? _nativeAd;
  bool _requestedThemedAd = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reads Theme.of(context) for themed colors, so wait for the first
    // build; guarded so a later theme change doesn't reload the ad.
    if (!_requestedThemedAd) {
      _requestedThemedAd = true;
      _loadAd();
    }
  }

  void _loadAd() {
    final colorScheme = Theme.of(context).colorScheme;
    final nativeAd = NativeAd(
      adUnitId: AdService.nativeAdUnitId,
      request: const AdRequest(),
      nativeTemplateStyle: NativeTemplateStyle(
        // `small`, not `medium` — Google's medium template wants ~320dp of
        // height to avoid clipping, but this slot is a 16:9 box (~190dp at
        // typical phone width) to match the video it replaces.
        templateType: TemplateType.small,
        mainBackgroundColor: colorScheme.surfaceContainerHighest,
        cornerRadius: 12,
        callToActionTextStyle: NativeTemplateTextStyle(
          textColor: colorScheme.onPrimary,
          backgroundColor: colorScheme.primary,
          style: NativeTemplateFontStyle.bold,
          size: 12,
        ),
        primaryTextStyle: NativeTemplateTextStyle(
          textColor: colorScheme.onSurface,
          style: NativeTemplateFontStyle.bold,
          size: 14,
        ),
        secondaryTextStyle: NativeTemplateTextStyle(
          textColor: colorScheme.onSurfaceVariant,
          size: 12,
        ),
        tertiaryTextStyle: NativeTemplateTextStyle(
          textColor: colorScheme.onSurfaceVariant,
          size: 11,
        ),
      ),
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          if (mounted) setState(() => _nativeAd = ad as NativeAd);
        },
        onAdFailedToLoad: (ad, error) => ad.dispose(),
      ),
    );
    nativeAd.load();
  }

  @override
  void dispose() {
    _nativeAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _nativeAd;
    final colorScheme = Theme.of(context).colorScheme;
    if (ad == null) return ColoredBox(color: colorScheme.surface);
    return AdWidget(ad: ad);
  }
}
