import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthResult {
  const AuthResult({
    required this.success,
    required this.message,
    this.role = 'user',
  });

  final bool success;
  final String message;
  final String role;
}

enum AuthLoginScope {
  user,
  admin,
}

class AppUserRecord {
  const AppUserRecord({
    required this.username,
    required this.fullName,
    required this.email,
    required this.role,
  });

  final String username;
  final String fullName;
  final String email;
  final String role;

  bool get isAdmin => role.trim().toLowerCase() == 'admin';
}

class AppUserDetailRecord {
  const AppUserDetailRecord({
    required this.username,
    required this.fullName,
    required this.phone,
    required this.address,
    this.avatarBase64,
  });

  final String username;
  final String fullName;
  final String phone;
  final String address;
  final String? avatarBase64;
}

class AuthService {
  static const String usersKey = 'floodwatch_users';
  static const String sessionKey = 'floodwatch_session';
  static const String _dbInitializedKey = 'floodwatch_auth_initialized_v1';
  static const String _usersTable = 'app_users';
  static const String _profilesKey = 'floodwatch_profiles';
  static const String _profilesTable = 'user_profiles';
  static const String hardcodedAdminUsername = 'admin';
  static const String hardcodedAdminEmail = 'admin@floodwatch.gov.ph';
  static const String hardcodedAdminPassword = 'admin123';

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  SupabaseClient? get _supabaseClient {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> initializeDatabase() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> users = await _getUsersFromLocal();
    users[hardcodedAdminUsername] = <String, dynamic>{
      'fullName': 'Administrator',
      'email': hardcodedAdminEmail,
      'password': hardcodedAdminPassword,
      'role': 'admin',
    };

    _enforceSingleAdmin(users);

    await _saveUsersToLocal(users);

    await _syncUsersToCloud(users);

    await prefs.setBool(_dbInitializedKey, true);
  }

  Future<Map<String, dynamic>> getUsers() async {
    final Map<String, dynamic> localUsers = await _getUsersFromLocal();
    _enforceSingleAdmin(localUsers);
    final Map<String, dynamic>? cloudUsers = await _getUsersFromCloud();
    if (cloudUsers == null) {
      return localUsers;
    }

    final Map<String, dynamic> merged = <String, dynamic>{...localUsers, ...cloudUsers};
    _enforceSingleAdmin(merged);
    await _saveUsersToLocal(merged);

    if (localUsers.isNotEmpty) {
      await _syncUsersToCloud(localUsers);
    }

    return merged;
  }

  Future<Map<String, dynamic>> _getUsersFromLocal() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(usersKey) ?? '{}';
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return <String, dynamic>{};
  }

  Future<void> saveUsers(Map<String, dynamic> users) async {
    _enforceSingleAdmin(users);
    await _saveUsersToLocal(users);
    await _syncUsersToCloud(users);
  }

  void _enforceSingleAdmin(Map<String, dynamic> users) {
    users.forEach((String username, dynamic value) {
      if (value is! Map<String, dynamic>) {
        return;
      }

      final String normalizedUsername = username.trim().toLowerCase();
      final String normalizedEmail = (value['email'] ?? '').toString().trim().toLowerCase();
      final String role = (value['role'] ?? 'user').toString().trim().toLowerCase();
      final bool isHardcodedAdmin =
          normalizedUsername == hardcodedAdminUsername && normalizedEmail == hardcodedAdminEmail;

      value['role'] = isHardcodedAdmin ? 'admin' : (role == 'administrator' || role == 'admin' || role.isEmpty ? 'user' : role);

      if (isHardcodedAdmin) {
        value['fullName'] = 'Administrator';
        value['email'] = hardcodedAdminEmail;
        value['password'] = hardcodedAdminPassword;
      }
    });

    users[hardcodedAdminUsername] = <String, dynamic>{
      'fullName': 'Administrator',
      'email': hardcodedAdminEmail,
      'password': hardcodedAdminPassword,
      'role': 'admin',
    };
  }

  bool _isHardcodedAdminIdentifier(String identifier) {
    final String normalized = identifier.trim().toLowerCase();
    return normalized == hardcodedAdminUsername || normalized == hardcodedAdminEmail;
  }

  Future<bool> isCurrentSessionAdmin() async {
    final String? username = await getCurrentSession();
    if (username == null || username.trim().isEmpty) {
      return false;
    }

    return username.trim().toLowerCase() == hardcodedAdminUsername;
  }

  Future<void> _saveUsersToLocal(Map<String, dynamic> users) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(usersKey, jsonEncode(users));
  }

  Future<Map<String, dynamic>?> _getUsersFromCloud() async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return null;
    }

    try {
      final List<dynamic> rows = await client
          .from(_usersTable)
          .select('username, full_name, email, password, role')
          .order('created_at', ascending: true);

      final Map<String, dynamic> users = <String, dynamic>{};
      for (final dynamic row in rows) {
        if (row is! Map<String, dynamic>) {
          continue;
        }

        final String username = (row['username'] ?? '').toString().trim().toLowerCase();
        if (username.isEmpty) {
          continue;
        }

        users[username] = <String, dynamic>{
          'fullName': (row['full_name'] ?? '').toString(),
          'email': (row['email'] ?? '').toString().trim().toLowerCase(),
          'password': (row['password'] ?? '').toString(),
          'role': (row['role'] ?? 'user').toString().trim().toLowerCase(),
        };
      }

      return users;
    } catch (_) {
      return null;
    }
  }

  Future<List<AppUserRecord>> listUsers() async {
    final Map<String, dynamic> users = await getUsers();
    final List<AppUserRecord> records = <AppUserRecord>[];

    users.forEach((String username, dynamic value) {
      if (value is! Map<String, dynamic>) {
        return;
      }
      records.add(
        AppUserRecord(
          username: username,
          fullName: (value['fullName'] ?? '').toString(),
          email: (value['email'] ?? '').toString(),
          role: (value['role'] ?? 'user').toString().trim().toLowerCase(),
        ),
      );
    });

    records.sort((AppUserRecord a, AppUserRecord b) {
      if (a.isAdmin && !b.isAdmin) {
        return -1;
      }
      if (!a.isAdmin && b.isAdmin) {
        return 1;
      }
      return a.username.compareTo(b.username);
    });

    return records;
  }

  Future<List<AppUserDetailRecord>> listUserDetails() async {
    final Map<String, dynamic> users = await getUsers();
    final Map<String, Map<String, dynamic>> profiles = await _getProfiles();
    final List<AppUserDetailRecord> details = <AppUserDetailRecord>[];

    users.forEach((String username, dynamic value) {
      if (value is! Map<String, dynamic>) {
        return;
      }

      final String role = (value['role'] ?? 'user').toString().trim().toLowerCase();
      if (role == 'admin') {
        return;
      }

      final Map<String, dynamic> profile = profiles[username] ?? <String, dynamic>{};
      details.add(
        AppUserDetailRecord(
          username: username,
          fullName: (profile['fullName'] ?? value['fullName'] ?? '').toString(),
          phone: (profile['phone'] ?? '').toString(),
          address: (profile['address'] ?? '').toString(),
          avatarBase64: (profile['avatar'] ?? '').toString().trim().isEmpty
              ? null
              : (profile['avatar'] ?? '').toString(),
        ),
      );
    });

    details.sort((AppUserDetailRecord a, AppUserDetailRecord b) => a.username.compareTo(b.username));
    return details;
  }

  Future<void> updateUserRole({
    required String username,
    required String role,
  }) async {
    final Map<String, dynamic> users = await getUsers();
    final Object? existing = users[username.toLowerCase()];
    if (existing is! Map<String, dynamic>) {
      return;
    }

    final String normalizedUsername = username.trim().toLowerCase();
    final String normalizedRole = role.trim().toLowerCase();
    if (normalizedUsername == hardcodedAdminUsername) {
      existing['role'] = 'admin';
    } else {
      existing['role'] = normalizedRole == 'admin' ? 'user' : normalizedRole;
    }
    users[normalizedUsername] = existing;
    await saveUsers(users);
  }

  Future<void> deleteUser(String username) async {
    final String normalized = username.trim().toLowerCase();
    if (normalized.isEmpty || normalized == 'admin') {
      return;
    }

    final Map<String, dynamic> users = await getUsers();
    users.remove(normalized);
    await _saveUsersToLocal(users);

    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return;
    }

    try {
      await client.from(_usersTable).delete().eq('username', normalized);
    } catch (_) {
      // Keep local delete behavior if cloud sync is unavailable.
    }
  }

  Future<Map<String, Map<String, dynamic>>> _getProfiles() async {
    final Map<String, Map<String, dynamic>> merged = <String, Map<String, dynamic>>{};

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(_profilesKey) ?? '{}';
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      decoded.forEach((String key, dynamic value) {
        if (value is Map<String, dynamic>) {
          merged[key] = value;
        }
      });
    }

    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return merged;
    }

    try {
      final List<dynamic> rows = await client.from(_profilesTable).select(
            'username, full_name, gender, birthday, phone, email, display_username, address, avatar',
          );
      for (final dynamic row in rows) {
        if (row is! Map<String, dynamic>) {
          continue;
        }
        final String username = (row['username'] ?? '').toString().trim().toLowerCase();
        if (username.isEmpty) {
          continue;
        }

        merged[username] = <String, dynamic>{
          'fullName': (row['full_name'] ?? '').toString(),
          'gender': (row['gender'] ?? '').toString(),
          'birthday': (row['birthday'] ?? '').toString(),
          'phone': (row['phone'] ?? '').toString(),
          'email': (row['email'] ?? '').toString(),
          'displayUsername': (row['display_username'] ?? '').toString(),
          'address': (row['address'] ?? '').toString(),
          'avatar': (row['avatar'] ?? '').toString(),
        };
      }
    } catch (_) {
      // Fallback to local profiles when cloud is unavailable.
    }

    return merged;
  }

  Future<void> _syncUsersToCloud(Map<String, dynamic> users) async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return;
    }

    try {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
      users.forEach((String username, dynamic value) {
        if (value is! Map<String, dynamic>) {
          return;
        }

        rows.add(<String, dynamic>{
          'username': username.trim().toLowerCase(),
          'full_name': (value['fullName'] ?? '').toString(),
          'email': (value['email'] ?? '').toString().trim().toLowerCase(),
          'password': (value['password'] ?? '').toString(),
          'role': (value['role'] ?? 'user').toString().trim().toLowerCase(),
          'updated_at': DateTime.now().toIso8601String(),
        });
      });

      if (rows.isEmpty) {
        return;
      }

      await client.from(_usersTable).upsert(rows, onConflict: 'username');
    } catch (_) {
      // Ignore cloud sync failures and keep local auth available.
    }
  }

  Future<void> startSession(String username) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(sessionKey, username);
  }

  Future<String> getCurrentSessionRole() async {
    final String? username = await getCurrentSession();
    if (username == null || username.isEmpty) {
      return 'user';
    }

    if (username.trim().toLowerCase() == hardcodedAdminUsername) {
      return 'admin';
    }

    return 'user';
  }

  Future<AuthResult> register({
    required String fullName,
    required String username,
    required String email,
    required String password,
    required String confirm,
    String role = 'user',
  }) async {
    if (password != confirm) {
      return const AuthResult(success: false, message: 'Passwords do not match');
    }

    final String normalizedUsername = username.trim().toLowerCase();
    final String normalizedEmail = email.trim().toLowerCase();
    if (normalizedUsername.isEmpty || normalizedEmail.isEmpty || fullName.trim().isEmpty) {
      return const AuthResult(success: false, message: 'Please complete all fields');
    }
    if (!_emailPattern.hasMatch(normalizedEmail)) {
      return const AuthResult(success: false, message: 'Please enter a valid email');
    }

    final String normalizedRole = role.trim().toLowerCase().isEmpty
        ? 'user'
        : role.trim().toLowerCase();

    if (normalizedUsername == hardcodedAdminUsername || normalizedEmail == hardcodedAdminEmail) {
      return const AuthResult(success: false, message: 'The administrator account is reserved.');
    }
    if (normalizedRole == 'admin' || normalizedRole == 'administrator') {
      return const AuthResult(success: false, message: 'Admin registration is disabled.');
    }

    final Map<String, dynamic> users = await getUsers();
    if (users.containsKey(normalizedUsername)) {
      return const AuthResult(success: false, message: 'Username already exists. Please sign in.');
    }

    final bool emailExists = users.values.any((dynamic value) {
      if (value is! Map<String, dynamic>) {
        return false;
      }
      final String storedEmail = (value['email'] ?? '').toString().trim().toLowerCase();
      return storedEmail == normalizedEmail;
    });
    if (emailExists) {
      return const AuthResult(success: false, message: 'Email already exists');
    }

    final SupabaseClient? client = _supabaseClient;
    if (client != null) {
      try {
        await client.auth.signUp(
          email: normalizedEmail,
          password: password,
          data: <String, dynamic>{
            'username': normalizedUsername,
            'full_name': fullName.trim(),
            'role': normalizedRole,
          },
        );
        await client.auth.signOut();
      } on AuthException catch (error) {
        final String message = error.message.toLowerCase();
        if (message.contains('rate limit') || message.contains('email rate limit')) {
          users[normalizedUsername] = <String, dynamic>{
            'fullName': fullName.trim(),
            'email': normalizedEmail,
            'password': password,
            'role': normalizedRole,
          };
          await saveUsers(users);
          return const AuthResult(
            success: true,
            message: 'Account created. Auth verification is delayed due to rate limit; you can sign in now.',
          );
        }
        if (message.contains('already') || message.contains('exists')) {
          return const AuthResult(success: false, message: 'Email already exists');
        }
        return AuthResult(success: false, message: error.message);
      } catch (_) {
        return const AuthResult(
          success: false,
          message: 'Unable to create account right now. Please try again.',
        );
      }
    }

    users[normalizedUsername] = <String, dynamic>{
      'fullName': fullName.trim(),
      'email': normalizedEmail,
      'password': password,
      'role': normalizedRole,
    };
    await saveUsers(users);

    return AuthResult(success: true, message: 'Account created!', role: normalizedRole);
  }

  Future<AuthResult> login({
    required String identifier,
    required String password,
    AuthLoginScope scope = AuthLoginScope.user,
  }) async {
    final String normalizedIdentifier = identifier.trim().toLowerCase();
    if (normalizedIdentifier.isEmpty || password.isEmpty) {
      return const AuthResult(success: false, message: 'Please enter email/username and password');
    }

    final bool isAdminLogin = scope == AuthLoginScope.admin;

    if (_isHardcodedAdminIdentifier(normalizedIdentifier)) {
      if (!isAdminLogin) {
        return const AuthResult(success: false, message: 'Please use the admin login page for this account');
      }
      if (password != hardcodedAdminPassword) {
        return const AuthResult(success: false, message: 'Invalid login');
      }

      await startSession(hardcodedAdminUsername);
      return const AuthResult(success: true, message: 'Login successful!', role: 'admin');
    }

    if (isAdminLogin) {
      return const AuthResult(success: false, message: 'Admin accounts only can sign in here');
    }

    final Map<String, dynamic> users = await getUsers();
    String? matchedUsername;
    String? matchedEmail;
    Map<String, dynamic>? found;

    final Object? byUsername = users[normalizedIdentifier];
    if (byUsername is Map<String, dynamic>) {
      matchedUsername = normalizedIdentifier;
      found = byUsername;
      matchedEmail = (byUsername['email'] ?? '').toString().trim().toLowerCase();
    } else {
      for (final MapEntry<String, dynamic> entry in users.entries) {
        final dynamic value = entry.value;
        if (value is! Map<String, dynamic>) {
          continue;
        }
        final String storedEmail = (value['email'] ?? '').toString().trim().toLowerCase();
        if (storedEmail == normalizedIdentifier) {
          matchedUsername = entry.key;
          found = value;
          matchedEmail = storedEmail;
          break;
        }
      }
    }

    // Prefer stored app users first so existing accounts can sign in even when
    // Supabase Auth is temporarily rate-limited.
    if (found is Map<String, dynamic>) {
      if (found['password'] != password) {
        return const AuthResult(success: false, message: 'Invalid login');
      }

      await startSession(matchedUsername ?? normalizedIdentifier);
      return const AuthResult(success: true, message: 'Login successful!', role: 'user');
    }

    final SupabaseClient? client = _supabaseClient;
    final String emailForAuth = _emailPattern.hasMatch(normalizedIdentifier)
        ? normalizedIdentifier
        : (matchedEmail ?? '');

    if (client != null && emailForAuth.isNotEmpty) {
      try {
        final AuthResponse response = await client.auth.signInWithPassword(
          email: emailForAuth,
          password: password,
        );

        if (response.user == null) {
          return const AuthResult(success: false, message: 'Invalid login');
        }
      } on AuthException {
        return const AuthResult(success: false, message: 'Invalid login');
      } catch (_) {
        return const AuthResult(success: false, message: 'Unable to login right now. Please try again.');
      }

      if (matchedUsername == null) {
        for (final MapEntry<String, dynamic> entry in users.entries) {
          final dynamic value = entry.value;
          if (value is! Map<String, dynamic>) {
            continue;
          }
          final String storedEmail = (value['email'] ?? '').toString().trim().toLowerCase();
          if (storedEmail == emailForAuth) {
            matchedUsername = entry.key;
            found = value;
            break;
          }
        }
      }

      // If auth succeeded but user is not in app_users yet, map from email and
      // create a local row so app role/session logic can continue.
      if (found is! Map<String, dynamic>) {
        final User? authUser = client.auth.currentUser;
        final String usernameFromMeta = (authUser?.userMetadata?['username'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        final String fallbackUsername = usernameFromMeta.isNotEmpty
            ? usernameFromMeta
            : emailForAuth.split('@').first.trim().toLowerCase();
        final String safeUsername = fallbackUsername.isEmpty ? normalizedIdentifier : fallbackUsername;
        final String fullNameFromMeta = (authUser?.userMetadata?['full_name'] ?? '').toString().trim();
        final String roleFromMeta = (authUser?.userMetadata?['role'] ?? 'user')
            .toString()
            .trim()
            .toLowerCase();

        final Map<String, dynamic> hydrated = <String, dynamic>{
          'fullName': fullNameFromMeta,
          'email': emailForAuth,
          'password': password,
          'role': (roleFromMeta == 'admin' || roleFromMeta == 'administrator' || roleFromMeta.isEmpty)
              ? 'user'
              : roleFromMeta,
        };
        users[safeUsername] = hydrated;
        await saveUsers(users);
        matchedUsername = safeUsername;
        found = hydrated;
      }

      await startSession(matchedUsername ?? normalizedIdentifier);
      return const AuthResult(success: true, message: 'Login successful!', role: 'user');
    }

    return const AuthResult(success: false, message: 'Invalid login');
  }

  Future<void> clearSession() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(sessionKey);

    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return;
    }

    try {
      await client.auth.signOut();
    } catch (_) {
      // Keep local logout behavior if cloud logout is unavailable.
    }
  }

  Future<String?> getCurrentSession() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? storedSession = prefs.getString(sessionKey);
    if (storedSession != null && storedSession.isNotEmpty) {
      return storedSession;
    }

    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return null;
    }

    final User? currentUser = client.auth.currentUser;
    if (currentUser == null) {
      return null;
    }

    final String currentEmail = (currentUser.email ?? '').trim().toLowerCase();
    if (currentEmail.isEmpty) {
      return null;
    }

    final Map<String, dynamic> users = await getUsers();
    for (final MapEntry<String, dynamic> entry in users.entries) {
      final dynamic value = entry.value;
      if (value is! Map<String, dynamic>) {
        continue;
      }
      final String storedEmail = (value['email'] ?? '').toString().trim().toLowerCase();
      if (storedEmail == currentEmail) {
        await startSession(entry.key);
        return entry.key;
      }
    }

    return null;
  }
}
