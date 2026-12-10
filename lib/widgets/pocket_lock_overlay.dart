import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/now_playing_service.dart';
import '../services/pocket_lock.dart';
import '../services/puja_audio_service.dart';

/// How long the unlock button must be held.
///
/// Long enough that a pocket lining brushing it cannot finish the gesture,
/// short enough not to feel broken. A tap deliberately does nothing: a tap
/// is precisely what a pocket produces by accident.
const Duration _holdToUnlock = Duration(milliseconds: 800);

/// Swallows every touch while [PocketLock] is on, so the phone can go in a
/// pocket without the app being driven by it.
///
/// Wrapped around the whole app above the navigator (see main.dart), which
/// is what makes it cover the player bar, the navigation bar and any open
/// sheet — anything less and a pocket would still reach what was left out.
///
/// Renders nothing at all when unlocked: no absorber in the tree and no
/// extra layer on the path everyone is on.
class PocketLockOverlay extends StatelessWidget {
  const PocketLockOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: PocketLock.instance.locked,
      builder: (context, locked, child) {
        if (!locked) return child!;
        return Stack(
          children: [
            // Still painted and still playing underneath — just unreachable.
            child!,
            const Positioned.fill(child: _LockFace()),
          ],
        );
      },
      child: child,
    );
  }
}

class _LockFace extends StatefulWidget {
  const _LockFace();

  @override
  State<_LockFace> createState() => _LockFaceState();
}

class _LockFaceState extends State<_LockFace> {
  Timer? _timer;
  bool _holding = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startHold() {
    setState(() => _holding = true);
    _timer = Timer(_holdToUnlock, () {
      if (!mounted) return;
      _timer = null;
      setState(() => _holding = false);
      PocketLock.instance.unlock();
    });
  }

  void _cancelHold() {
    _timer?.cancel();
    _timer = null;
    if (mounted && _holding) setState(() => _holding = false);
  }

  /// What is making sound, so a glance through a pocket shows the lock did
  /// not also stop the bhajan. Null when nothing is playing — the lock is
  /// just as useful while reading lyrics, and then there is nothing to say.
  String? _playingLabel(AppLocalizations l10n) {
    if (PujaAudioService.instance.isPlaying) return l10n.pocketLockPuja;
    final np = NowPlayingService.instance;
    if (np.videoId != null) return np.title;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final gold = scheme.tertiary;
    final label = _playingLabel(l10n);

    return Stack(
      children: [
        // The absorber. Opaque enough to read as "off", not so opaque that
        // it looks like the app died behind it.
        Positioned.fill(
          child: AbsorbPointer(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.93)),
          ),
        ),
        Positioned.fill(
          child: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: gold.withValues(alpha: 0.55),
                        width: 2,
                      ),
                    ),
                    child: Icon(Icons.lock_outline, size: 30, color: gold),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.pocketLockTitle,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: Text(
                      l10n.pocketLockBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                  if (label != null && label.isNotEmpty) ...[
                    const SizedBox(height: 34),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF7ED492),
                            ),
                          ),
                          const SizedBox(width: 9),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 210),
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 56),
                  // Above the absorber, so this is the one thing on screen
                  // that answers a finger.
                  Semantics(
                    button: true,
                    label: l10n.pocketLockHoldToUnlock,
                    child: Listener(
                      onPointerDown: (_) => _startHold(),
                      onPointerUp: (_) => _cancelHold(),
                      onPointerCancel: (_) => _cancelHold(),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 26),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _holding
                              ? scheme.primary.withValues(alpha: 0.9)
                              : Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: _holding
                                ? scheme.primary
                                : gold.withValues(alpha: 0.5),
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          _holding
                              ? l10n.pocketLockHolding
                              : l10n.pocketLockHoldToUnlock,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.pocketLockTapWontDoIt,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
