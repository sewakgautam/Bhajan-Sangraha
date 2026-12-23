// The Play Store capture harness's stand-in for Firebase Auth.
//
// Some screens only show what they show to a particular person — the RSVP
// list is the host's alone — so captures need a uid. This supplies one
// without creating an account anywhere: nothing here touches a network.
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';

const demoUid = 'demo-me';

class FakeAuthPlatform extends FirebaseAuthPlatform {
  FakeAuthPlatform();

  late final UserPlatform _user = _FakeUser(this);

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) => this;

  @override
  UserPlatform? get currentUser => _user;

  @override
  set currentUser(UserPlatform? user) {}

  @override
  Stream<UserPlatform?> authStateChanges() => Stream.value(_user);

  @override
  Stream<UserPlatform?> idTokenChanges() => Stream.value(_user);

  @override
  Stream<UserPlatform?> userChanges() => Stream.value(_user);
}

class _FakeMultiFactor extends MultiFactorPlatform {
  _FakeMultiFactor(super.auth);
}

class _FakeUser extends UserPlatform {
  _FakeUser(FirebaseAuthPlatform auth)
    : super(
        auth,
        _FakeMultiFactor(auth),
        PigeonUserDetails(
          userInfo: PigeonUserInfo(
            uid: demoUid,
            isAnonymous: false,
            isEmailVerified: false,
          ),
          providerData: const [],
        ),
      );
}
