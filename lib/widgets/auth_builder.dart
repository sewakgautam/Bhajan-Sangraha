import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/widgets.dart';

import '../services/auth_service.dart';

/// Rebuilds its child whenever who is signed in changes.
///
/// The easy way to stop a screen reading `AuthService.instance.currentUser`
/// in `build()`, which is a snapshot and cannot notice a sign-in, a sign-out
/// or a session restored after the first frame. Wrap the part that shows the
/// account and read [AuthService] inside, as before:
///
/// ```dart
/// AuthBuilder(
///   builder: (context, _) => _AccountPanel(...),
/// )
/// ```
///
/// The [user] passed to [builder] is the raw Firebase user, which is also
/// non-null for the anonymous identity the mandali feature creates — so for
/// "is there a real account?" keep asking [AuthService.hasAccount] rather
/// than checking it for null.
class AuthBuilder extends StatelessWidget {
  const AuthBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, fb.User? user) builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<fb.User?>(
      valueListenable: AuthService.instance.userListenable,
      builder: (context, user, _) => builder(context, user),
    );
  }
}
