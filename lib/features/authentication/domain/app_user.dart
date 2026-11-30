/// The signed-in person, as the app sees them.
class AppUser {
  const AppUser({required this.uid, required this.displayName, required this.email, this.photoUrl});

  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
}

/// Contract for sign-in. The presentation layer only knows this interface.
abstract interface class AuthRepository {
  Stream<AppUser?> authStateChanges();
  AppUser? get currentUser;
  Future<void> signInWithEmail(String email, String password);
  Future<void> registerWithEmail(String name, String email, String password);
  Future<void> signInWithGoogle();
  Future<void> sendPasswordReset(String email);
  Future<void> updateDisplayName(String name);
  Future<void> signOut();

  /// Removes the user's own data, leaves shared lists, then deletes the
  /// account. Throws an [AuthFailure] with code `requires-recent-login` when
  /// Firebase wants a fresh sign-in first.
  Future<void> deleteAccount();
}

/// Error with a Firebase-style code, mapped to text by AppStrings.authError.
class AuthFailure implements Exception {
  const AuthFailure(this.code);
  final String code;

  @override
  String toString() => 'AuthFailure($code)';
}
