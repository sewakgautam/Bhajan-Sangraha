import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../l10n/app_localizations.dart';
import '../services/ad_service.dart';
import '../services/now_playing_service.dart';
import 'now_playing_panel.dart';

/// The video id in a bhajan's `youtube_url`, or null if it has none.
String? bhajanVideoId(String? youtubeUrl) {
  if (youtubeUrl == null || youtubeUrl.isEmpty) return null;
  return YoutubePlayerController.convertUrlToId(youtubeUrl);
}

/// The video card on a bhajan page.
///
/// It owns no player. There is one player in the app, held by
/// [NowPlayingService] and mounted above the navigator, and this card's job
/// is to hand it a video id and then offer it a place to be drawn — so
/// playback carries on when the user swipes to the next bhajan or goes back
/// to the list, instead of dying with this route.
///
/// [isLive] means the shared player is on this bhajan's video and this is
/// the page being looked at, so the video belongs here, in the same card
/// its thumbnail was in. Otherwise the card shows that thumbnail, and
/// tapping it starts the video. Once the video finishes, a native ad fills
/// the same slot — that is the moment users are naturally pausing anyway,
/// and it is the one placement that does not cost a tap.
class BhajanVideoCard extends StatelessWidget {
  const BhajanVideoCard({
    super.key,
    required this.videoId,
    required this.isLive,
    required this.onPlay,
  });

  final String videoId;

  final bool isLive;

  /// Hands the whole list this bhajan was opened from to the player, so it
  /// can carry on to the next video once this one ends.
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: NowPlayingService.instance,
      builder: (context, _) {
        final service = NowPlayingService.instance;
        final l10n = AppLocalizations.of(context)!;

        if (service.isOfflineFor(videoId)) {
          return _CardShell(
            // Taller than 16:9 and that is fine: there is no video to keep
            // the shape of, and the message should not be squeezed.
            aspectRatio: null,
            child: _OfflinePanel(onRetry: service.retryOffline),
          );
        }
        if (isLive && service.hasEnded) {
          return _CardShell(
            label: l10n.watchAgain,
            icon: Icons.replay,
            onTap: service.replay,
            child: const _VideoEndAd(),
          );
        }
        if (isLive) {
          // The player draws itself here, following this slot.
          return const _CardShell(child: NowPlayingSlot());
        }
        return _CardShell(
          label: l10n.watchOnYoutube,
          icon: Icons.smart_display_outlined,
          onTap: onPlay,
          child: _Thumbnail(videoId: videoId, onTap: onPlay),
        );
      },
    );
  }
}

/// The 16:9 card the video, its thumbnail and the end-of-video ad all sit
/// in, with an optional label row underneath.
class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.child,
    this.label,
    this.icon,
    this.onTap,
    this.aspectRatio = 16 / 9,
  });

  final Widget child;
  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;

  /// Null lets the child be as tall as it wants. Everything that stands in
  /// for the video itself keeps 16:9.
  final double? aspectRatio;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = this.label;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: aspectRatio == null
                ? child
                : AspectRatio(aspectRatio: aspectRatio!, child: child),
          ),
          if (label != null) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: colorScheme.tertiary),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shown in the video's place when there is no connection to play it over.
///
/// The video is the one part of a bhajan that needs the network — the
/// lyrics, the meaning and the bookmarks are all on the device — so this
/// says that much and nothing more alarming, and offers the one thing that
/// can help.
class _OfflinePanel extends StatelessWidget {
  const _OfflinePanel({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text('🪷', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 10),
          Text(
            l10n.videoOfflineTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.videoOfflineBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(l10n.videoOfflineRetry),
          ),
        ],
      ),
    );
  }
}

/// YouTube's own thumbnail with a play badge over it.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.videoId, required this.onTap});

  final String videoId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            YoutubePlayerController.getThumbnail(
              videoId: videoId,
              quality: ThumbnailQuality.high,
            ),
            fit: BoxFit.cover,
            // Offline, or a video with no thumbnail at that quality: the
            // play badge below still reads as a video.
            errorBuilder: (context, _, __) =>
                ColoredBox(color: colorScheme.surfaceContainerHighest),
          ),
          Center(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 32,
              ),
            ),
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

  Future<void> _loadAd() async {
    await AdService.instance.ready;
    if (!mounted) return;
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
          if (!mounted) {
            // Scrolled away before it arrived, so nothing else will free it.
            ad.dispose();
            return;
          }
          setState(() => _nativeAd = ad as NativeAd);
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
