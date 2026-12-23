import 'package:flutter/widgets.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/oauth_config.dart';
import 'firestore_user_scope.dart';

class AuthUser {
  final String email;
  final String fullName;
  final String? uid;

  const AuthUser({required this.email, required this.fullName, this.uid});
}

class AuthService extends ChangeNotifier {
  static String _fullNameKey(String uid) => 'auth.full_name.$uid';
  static const Set<String> allowedEmailDomains = {
    'gmail.com',
    'googlemail.com',
    'outlook.com',
    'hotmail.com',
    'live.com',
    'msn.com',
    'yahoo.com',
    'icloud.com',
    'me.com',
    'mac.com',
    'aol.com',
    'proton.me',
    'protonmail.com',
  };

  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  late SharedPreferences _prefs;
  bool _initialized = false;
  AuthUser? _currentUser;

  AuthService() {
    _firebaseAuth.authStateChanges().listen(_onAuthStateChanged);
  }

  bool get isInitialized => _initialized;
  bool get isLoggedIn => _currentUser != null;
  AuthUser? get currentUser => _currentUser;
  User? get firebaseUser => _firebaseAuth.currentUser;

  static bool isAllowedEmailDomain(String email) {
    final normalized = email.trim().toLowerCase();
    final atIndex = normalized.lastIndexOf('@');
    if (atIndex <= 0 || atIndex == normalized.length - 1) {
      return false;
    }
    final domain = normalized.substring(atIndex + 1);
    return allowedEmailDomains.contains(domain);
  }

  static String allowedDomainMessage() {
    final domains = allowedEmailDomains.toList()..sort();
    return 'Use an email from an approved domain: ${domains.join(', ')}.';
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _initialized = true;
    // Auth state is handled by authStateChanges listener
    if (_firebaseAuth.currentUser != null) {
      await _restoreUserFromFirebase();
    }
  }

  void _onAuthStateChanged(User? user) {
    if (user != null && _initialized) {
      _restoreUserFromFirebase();
    } else if (user == null) {
      _currentUser = null;
      notifyListeners();
    }
  }

  Future<void> _restoreUserFromFirebase() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      _currentUser = null;
      notifyListeners();
      return;
    }

    // Prefer SharedPreferences (set during signup) over displayName for reliable name display
    final fullName =
        _prefs.getString(_fullNameKey(user.uid)) ?? user.displayName ?? '';

    _currentUser = AuthUser(
      email: user.email ?? '',
      fullName: fullName,
      uid: user.uid,
    );
    notifyListeners();
  }

  /// Sign in with email and password
  Future<bool> login({required String email, required String password}) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (credential.user != null) {
        await _restoreUserFromFirebase();
        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth login error: ${e.code} - ${e.message}');
      rethrow;
    }
  }

  /// Create a new account with email and password
  Future<bool> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    if (!isAllowedEmailDomain(trimmedEmail)) {
      throw FirebaseAuthException(
        code: 'unauthorized-domain',
        message: allowedDomainMessage(),
      );
    }

    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      if (credential.user != null) {
        final uid = credential.user!.uid;
        await credential.user!.updateProfile(displayName: fullName);
        await _prefs.setString(_fullNameKey(uid), fullName);
        await _saveFirestoreProfile(
          uid: uid,
          email: trimmedEmail,
          fullName: fullName,
        );
        await credential.user!
            .reload(); // Ensure profile is fresh before restore
        await _restoreUserFromFirebase();
        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth signup error: ${e.code} - ${e.message}');
      rethrow;
    }
  }

  /// Send password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> logout() async {
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await _firebaseAuth.signOut();
    _currentUser = null;
    notifyListeners();
  }

  GoogleSignIn _buildGoogleSignIn() {
    final serverClientId = OauthConfig.googleWebClientId.trim();
    return GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId: serverClientId.isEmpty ? null : serverClientId,
    );
  }

  Future<OAuthCredential> _googleCredentialFromAccount(
    GoogleSignIn googleSignIn,
    GoogleSignInAccount account,
  ) async {
    final auth = await account.authentication;
    if (auth.idToken == null) {
      await googleSignIn.signOut();
      throw FirebaseAuthException(
        code: 'google-missing-id-token',
        message:
            'Google did not return an ID token. Add a Web app in Firebase Console and pass '
            '--dart-define=GOOGLE_WEB_CLIENT_ID=....apps.googleusercontent.com, '
            'or add your Android SHA-1 and download an updated google-services.json.',
      );
    }
    return GoogleAuthProvider.credential(
      accessToken: auth.accessToken,
      idToken: auth.idToken,
    );
  }

  Future<UserCredential> _signInFirebaseWithGoogleAccount(
    GoogleSignIn googleSignIn,
    GoogleSignInAccount account,
  ) async {
    final credential = await _googleCredentialFromAccount(
      googleSignIn,
      account,
    );
    return _firebaseAuth.signInWithCredential(credential);
  }

  /// Re-authenticate the current user with Google (for sensitive settings).
  Future<void> reauthenticateWithGoogle() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'No signed in user found.',
      );
    }
    final googleSignIn = _buildGoogleSignIn();
    final account = await googleSignIn.signIn();
    if (account == null) {
      throw FirebaseAuthException(
        code: 'google-sign-in-canceled',
        message: 'Google sign-in was canceled.',
      );
    }
    final credential = await _googleCredentialFromAccount(
      googleSignIn,
      account,
    );
    await user.reauthenticateWithCredential(credential);
  }

  /// Used after fingerprint unlock: silent Google sign-in when possible, else account picker.
  /// [expectedEmail] ensures the same Google account as when fingerprint was enabled.
  Future<bool> signInWithGoogleBiometric({
    required String expectedEmail,
  }) async {
    final googleSignIn = _buildGoogleSignIn();
    GoogleSignInAccount? account = await googleSignIn.signInSilently();
    account ??= await googleSignIn.signIn();
    if (account == null) {
      return false;
    }

    final picked = account.email.trim().toLowerCase();
    if (picked.isEmpty || picked != expectedEmail.trim().toLowerCase()) {
      await googleSignIn.signOut();
      await _firebaseAuth.signOut();
      throw FirebaseAuthException(
        code: 'google-account-mismatch',
        message:
            'Choose the Google account you used when enabling fingerprint login.',
      );
    }

    final userCred = await _signInFirebaseWithGoogleAccount(
      googleSignIn,
      account,
    );
    final user = userCred.user;
    if (user == null) {
      return false;
    }

    final name = user.displayName?.trim() ?? '';
    if (name.isNotEmpty) {
      await _prefs.setString(_fullNameKey(user.uid), name);
      await _saveFirestoreProfile(
        uid: user.uid,
        email: user.email ?? account.email,
        fullName: name,
      );
    }
    await _restoreUserFromFirebase();
    return true;
  }

  /// Sign in with Google (Firebase). On Android, [OauthConfig.googleWebClientId]
  /// (or a refreshed `google-services.json` with OAuth clients) is usually required
  /// so Google returns an ID token for Firebase.
  Future<bool> signInWithGoogle() async {
    final googleSignIn = _buildGoogleSignIn();

    final account = await googleSignIn.signIn();
    if (account == null) {
      return false;
    }

    final userCred = await _signInFirebaseWithGoogleAccount(
      googleSignIn,
      account,
    );
    final user = userCred.user;
    if (user == null) {
      return false;
    }

    final isNewUser = userCred.additionalUserInfo?.isNewUser ?? false;
    final normalizedEmail = (user.email ?? account.email).trim().toLowerCase();
    if (isNewUser && !isAllowedEmailDomain(normalizedEmail)) {
      if (normalizedEmail.isNotEmpty) {
        await _deleteLocalUserData(email: normalizedEmail, uid: user.uid);
      }
      await googleSignIn.signOut();
      await user.delete();
      await _firebaseAuth.signOut();
      _currentUser = null;
      notifyListeners();
      throw FirebaseAuthException(
        code: 'unauthorized-domain',
        message: allowedDomainMessage(),
      );
    }

    final name = user.displayName?.trim() ?? '';
    if (name.isNotEmpty) {
      await _prefs.setString(_fullNameKey(user.uid), name);
      await _saveFirestoreProfile(
        uid: user.uid,
        email: user.email ?? account.email,
        fullName: name,
      );
    }
    await _restoreUserFromFirebase();
    return true;
  }

  Future<void> updateFullName(String fullName) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'No signed in user found.',
      );
    }

    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      throw FirebaseAuthException(
        code: 'invalid-display-name',
        message: 'Name cannot be empty.',
      );
    }

    await user.updateDisplayName(trimmedName);
    await _prefs.setString(_fullNameKey(user.uid), trimmedName);
    await _saveFirestoreProfile(
      uid: user.uid,
      email: user.email ?? '',
      fullName: trimmedName,
    );
    await user.reload();
    await _restoreUserFromFirebase();
  }

  Future<void> updateEmail(String email) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'No signed in user found.',
      );
    }

    final trimmedEmail = email.trim();
    if (!isAllowedEmailDomain(trimmedEmail)) {
      throw FirebaseAuthException(
        code: 'unauthorized-domain',
        message: allowedDomainMessage(),
      );
    }
    await user.verifyBeforeUpdateEmail(trimmedEmail);
    // Keep local state in sync so UI immediately reflects the intended change.
    _currentUser = AuthUser(
      email: trimmedEmail,
      fullName: _currentUser?.fullName ?? user.displayName ?? '',
      uid: user.uid,
    );
    await _saveFirestoreProfile(
      uid: user.uid,
      email: trimmedEmail,
      fullName: _currentUser?.fullName ?? user.displayName ?? '',
    );
    notifyListeners();
  }

  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _firebaseAuth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'No signed in user found.',
      );
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );

    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
    await user.reload();
    await _restoreUserFromFirebase();
  }

  Future<void> deleteAccount({required String password}) async {
    final user = _firebaseAuth.currentUser;
    final email = user?.email;
    final uid = user?.uid;
    if (user == null || email == null || email.isEmpty || uid == null) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'No signed in user found.',
      );
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );

    await user.reauthenticateWithCredential(credential);
    await _deleteLocalUserData(email: email, uid: uid);
    await user.delete();
    _currentUser = null;
    notifyListeners();
  }

  Future<void> _deleteLocalUserData({
    required String email,
    required String uid,
  }) async {
    final keysToRemove = <String>{
      _fullNameKey(uid),
      'transactions.$email',
      'budget.$email',
      'custom_categories.$email',
      'savings_categories.$email',
      'face_id.$uid',
      'face_id.$email',
      'profile_image.$uid',
    };

    for (final key in keysToRemove) {
      await _prefs.remove(key);
    }
    await _deleteFirestoreUserData(uid);
  }

  Future<void> _saveFirestoreProfile({
    required String uid,
    required String email,
    required String fullName,
  }) async {
    await FirestoreUserScope.firestore.collection('users').doc(uid).set({
      'email': email.trim(),
      'fullName': fullName.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _deleteFirestoreUserData(String uid) async {
    final userRef = FirestoreUserScope.firestore.collection('users').doc(uid);
    const childCollections = [
      'transactions',
      'budgets',
      'categories',
      'savings_categories',
    ];

    for (final collectionName in childCollections) {
      final snapshot = await userRef.collection(collectionName).get();
      if (snapshot.docs.isEmpty) continue;

      final batch = FirestoreUserScope.firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }

    await userRef.delete();
  }
}

class AuthScope extends InheritedNotifier<AuthService> {
  const AuthScope({super.key, required AuthService auth, required super.child})
    : super(notifier: auth);

  static AuthService of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope not found in widget tree.');
    return scope!.notifier!;
  }

  static AuthService read(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<AuthScope>();
    assert(element != null, 'AuthScope not found in widget tree.');
    final scope = element!.widget as AuthScope;
    return scope.notifier!;
  }
}
