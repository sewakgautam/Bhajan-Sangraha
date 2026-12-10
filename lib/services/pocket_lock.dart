import 'package:flutter/foundation.dart';

/// Whether the screen is locked for carrying the phone in a pocket.
///
/// Bhajan and mantra audio plays through a YouTube embed, and YouTube's
/// player does not allow background playback — lock the phone and the sound
/// stops. So the only way to keep listening with the phone away is to leave
/// the app in the foreground, which leaves a live screen against a leg.
///
/// This is the other half of that: the app stays foregrounded and playing,
/// and an overlay takes every touch so none of it reaches the app. Unlocking
/// is a press-and-hold rather than a tap, because a tap is exactly what a
/// pocket produces by accident.
///
/// A ValueNotifier and not a field on NowPlayingService: it outlives any one
/// track, applies to puja audio and to reading just as much, and the overlay
/// sits above the whole navigator rather than inside the player.
class PocketLock {
  PocketLock._();
  static final PocketLock instance = PocketLock._();

  final ValueNotifier<bool> locked = ValueNotifier<bool>(false);

  bool get isLocked => locked.value;

  void lock() => locked.value = true;
  void unlock() => locked.value = false;
}
