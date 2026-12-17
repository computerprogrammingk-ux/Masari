import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthRepository {
  AuthRepository._();

  static final AuthRepository instance = AuthRepository._();

  final SupabaseClient _client = Supabase.instance.client;

  // Local profile keys (kept for existing app screens).
  static const String _nameKey = 'masari_profile_name';
  static const String _profileEmailKey = 'masari_profile_email';

  // ====================================================
  // CHECK ACCOUNT
  // ====================================================

  Future<bool> hasAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_profileEmailKey);

    return email != null && email.isNotEmpty;
  }

  // ====================================================
  // CHECK LOGIN SESSION
  // ====================================================

  Future<bool> isLoggedIn() async {
    return _client.auth.currentSession != null;
  }

  // ====================================================
  // REGISTER - SUPABASE AUTH
  // ====================================================

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final normalizedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();

    if (normalizedName.isEmpty ||
        !_isValidEmail(normalizedEmail) ||
        password.length < 8) {
      return false;
    }

    final response = await _client.auth.signUp(
      email: normalizedEmail,
      password: password,
      data: {'full_name': normalizedName},
    );

    final user = response.user;

    if (user == null || response.session == null) {
      return false;
    }

    // The database trigger creates the profile automatically.
    await _saveLocalProfile(name: normalizedName, email: normalizedEmail);

    return true;
  }

  // ====================================================
  // LOGIN - SUPABASE AUTH
  // ====================================================

  Future<bool> login({required String email, required String password}) async {
    final normalizedEmail = email.trim().toLowerCase();

    if (!_isValidEmail(normalizedEmail) || password.isEmpty) {
      return false;
    }

    final response = await _client.auth.signInWithPassword(
      email: normalizedEmail,
      password: password,
    );

    final user = response.user;

    if (user == null) {
      return false;
    }

    await _loadAndSaveCloudProfile(user);

    return true;
  }

  // ====================================================
  // LOGOUT
  // ====================================================

  Future<void> logout() async {
    await _client.auth.signOut();

    // Keep local profile and SQLite trip data.
  }

  // ====================================================
  // CHANGE PASSWORD
  // ====================================================

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null ||
        user.email == null ||
        currentPassword.isEmpty ||
        newPassword.length < 8 ||
        currentPassword == newPassword) {
      return false;
    }

    // Verify the current password before changing it.
    await _client.auth.signInWithPassword(
      email: user.email!,
      password: currentPassword,
    );

    await _client.auth.updateUser(UserAttributes(password: newPassword));

    return true;
  }

  // ====================================================
  // UPDATE PROFILE
  // ====================================================

  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {
    final normalizedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();

    if (normalizedName.isEmpty || !_isValidEmail(normalizedEmail)) {
      throw ArgumentError('الاسم أو البريد الإلكتروني غير صحيح');
    }

    final user = _client.auth.currentUser;

    if (user == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }

    final response = await _client.auth.updateUser(
      UserAttributes(
        email: normalizedEmail == user.email ? null : normalizedEmail,
        data: {'full_name': normalizedName},
      ),
    );

    final updatedUser = response.user ?? _client.auth.currentUser;
    final savedEmail = updatedUser?.email ?? normalizedEmail;

    await _client
        .from('profiles')
        .update({
          'full_name': normalizedName,
          'email': savedEmail,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', user.id);

    await _saveLocalProfile(name: normalizedName, email: savedEmail);
  }

  // ====================================================
  // GET PROFILE
  // ====================================================

  Future<Map<String, String>> getProfile() async {
    final prefs = await SharedPreferences.getInstance();

    return {
      'name': prefs.getString(_nameKey) ?? 'مستخدم مساري',
      'email': prefs.getString(_profileEmailKey) ?? '',
    };
  }

  // ====================================================
  // LOAD PROFILE FROM SUPABASE
  // ====================================================

  Future<void> _loadAndSaveCloudProfile(User user) async {
    final profile = await _client
        .from('profiles')
        .select('full_name, email')
        .eq('id', user.id)
        .maybeSingle();

    final metadataName = user.userMetadata?['full_name'];

    final name =
        profile?['full_name'] as String? ??
        metadataName as String? ??
        'مستخدم مساري';

    final email = profile?['email'] as String? ?? user.email ?? '';

    await _saveLocalProfile(name: name, email: email);
  }

  // ====================================================
  // SAVE PROFILE LOCALLY
  // ====================================================

  Future<void> _saveLocalProfile({
    required String name,
    required String email,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_nameKey, name);
    await prefs.setString(_profileEmailKey, email);
  }

  // ====================================================
  // EMAIL VALIDATION
  // ====================================================

  bool _isValidEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }
}
