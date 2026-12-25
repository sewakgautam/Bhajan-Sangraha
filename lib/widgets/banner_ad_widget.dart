import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../services/ad_service.dart';

/// A single banner, no taller than it has to be. Collapses to nothing until
/// the ad has actually loaded, and again if it fails, so a slow/absent ad
/// network never leaves a placeholder-shaped hole in the layout.
///
/// Sized with [AdSize.getInlineAdaptiveBannerAdSize] rather than the large
/// anchored adaptive size this used to ask for. The large size reserves a
/// slot up to about 90dp tall on a normal phone, and AdMob then centres
/// whatever it serves inside it — so a plain 320x50 creative arrived with
/// ~20dp of dead space above AND below it, which on the reading screen was
/// pure loss: the lyrics were the thing being squeezed to make room for
/// padding around an ad.
///
/// Inline adaptive asks for "anything up to [maxHeight]" instead, and the
/// loaded ad reports its real height through `getPlatformAdSize()`. The
/// container is then built to that height, so the box matches the creative
/// and there is no letterboxing left to trim.
class BannerAdWidget extends StatefulWidget {
  const BannerAdWidget({super.key, this.width, this.maxHeight = 50});

  /// How wide an ad to ask for. Defaults to the full device width.
  ///
  /// Needed by callers that sit inside a padded list: asking for the device
  /// width there returns an ad wider than the space it is given, which
  /// overflows. They pass the width actually available instead.
  final double? width;

  /// The tallest ad to accept, in logical pixels.
  ///
  /// 50 is the standard banner height and the smallest AdMob fills
  /// reliably. Raising it earns a little more per impression and costs that
  /// many pixels on every screen that shows one; it is a deliberate choice
  /// per screen, not something to set globally and forget.
  final double maxHeight;

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  BannerAd? _bannerAd;
  bool _requested = false;

  /// What the ad actually came back as, which for an inline adaptive size
  /// is only known after it loads: the requested [InlineAdaptiveSize]
  /// carries height 0 by design.
  AdSize? _loadedSize;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Width (for the adaptive size) is only known once we have a
    // MediaQuery, so the ad is loaded here rather than in initState.
    // Asked once, not once per dependency change until the first answer: the
    // keyboard opening is enough to trigger this again, and each extra
    // request leaked the ad it replaced.
    if (!_requested) {
      _requested = true;
      _loadAd();
    }
  }

  Future<void> _loadAd() async {
    await AdService.instance.ready;
    if (!mounted) return;
    final width = (widget.width ?? MediaQuery.sizeOf(context).width).truncate();
    final size = AdSize.getInlineAdaptiveBannerAdSize(
      width,
      widget.maxHeight.truncate(),
    );

    final bannerAd = BannerAd(
      adUnitId: AdService.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) async {
          // The height to draw comes from the platform, not from the size
          // that was requested. Without this the container would be 0 high
          // and the ad invisible.
          final loaded = await (ad as BannerAd).getPlatformAdSize();
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _bannerAd = ad;
            _loadedSize = loaded;
          });
        },
        onAdFailedToLoad: (ad, error) => ad.dispose(),
      ),
    );
    bannerAd.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _bannerAd;
    final size = _loadedSize;
    // A loaded ad whose height the platform could not report would be drawn
    // into a zero-high box, which is worse than not drawing it: the slot is
    // reserved, nothing is visible, and the impression is wasted.
    if (ad == null || size == null || size.height <= 0) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: size.width.toDouble(),
      height: size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
