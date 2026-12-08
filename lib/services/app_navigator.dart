import 'package:flutter/widgets.dart';

/// The app's navigator.
///
/// For pushing a route from above the navigator, where there is no route
/// context to push from — the shared player's bar lives there (see
/// [NowPlayingHost]) and has to be able to open the bhajan it is playing.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
