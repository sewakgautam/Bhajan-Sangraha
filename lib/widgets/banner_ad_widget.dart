import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../services/ad_service.dart';

/// A single adaptive banner, sized to the device width. Collapses to
/// nothing until the ad has actually loaded, and again if it fails, so a
/// slow/absent ad network never leaves a placeholder-shaped hole in the
/// layout.
class BannerAdWidget extends StatefulWidget {
  const BannerAdWidget({super.key, this.width});

  /// How wide an ad to ask for. Defaults to the full device width.
  ///
  /// Needed by callers that sit inside a padded list: asking for the device
  /// width there returns an ad wider than the space it is given, which
  /// overflows. They pass the width actually available instead.
  final double? width;

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  BannerAd? _bannerAd;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Width (for the adaptive size) is only known once we have a
    // MediaQuery, so the ad is loaded here rather than in initState.
    if (_bannerAd == null) {
      _loadAd();
    }
  }

  Future<void> _loadAd() async {
    final width = (widget.width ?? MediaQuery.sizeOf(context).width)
        .truncate();
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !mounted) return;

    final bannerAd = BannerAd(
      adUnitId: AdService.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (mounted) setState(() => _bannerAd = ad as BannerAd);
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
    if (ad == null) return const SizedBox.shrink();
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
