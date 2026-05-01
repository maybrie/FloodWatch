import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth_service.dart';
import 'app_palette.dart';
import 'report_models.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const String _profileKey = 'floodwatch_profiles';
  static const String _profilesTable = 'user_profiles';

  bool _isLoading = true;
  String _username = '';
  Map<String, dynamic> _profile = <String, dynamic>{};

  SupabaseClient? get _supabaseClient {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<Map<String, dynamic>> _getProfiles() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(_profileKey) ?? '{}';
    final Object? decoded = jsonDecode(raw);
    final Map<String, dynamic> localProfiles =
        decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};

    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return localProfiles;
    }

    try {
      final List<dynamic> rows = await client.from(_profilesTable).select(
            'username, full_name, gender, birthday, phone, email, display_username, address, avatar',
          );

      final Map<String, dynamic> profiles = <String, dynamic>{...localProfiles};
      for (final dynamic row in rows) {
        if (row is! Map<String, dynamic>) {
          continue;
        }
        final String username = (row['username'] ?? '').toString();
        if (username.isEmpty) {
          continue;
        }

        profiles[username] = <String, dynamic>{
          'fullName': (row['full_name'] ?? '').toString(),
          'gender': (row['gender'] ?? '').toString(),
          'birthday': (row['birthday'] ?? '').toString(),
          'phone': (row['phone'] ?? '').toString(),
          'email': (row['email'] ?? '').toString(),
          'displayUsername': (row['display_username'] ?? '').toString(),
          'address': (row['address'] ?? '').toString(),
          'avatar': (row['avatar'] ?? '').toString().isEmpty ? null : (row['avatar'] ?? '').toString(),
        };
      }

      await prefs.setString(_profileKey, jsonEncode(profiles));
      return profiles;
    } catch (_) {
      return localProfiles;
    }
  }

  Future<void> _loadProfile() async {
    final AuthService authService = AuthService();
    final String? session = await authService.getCurrentSession();
    final String username = session ?? '';
    final Map<String, dynamic> users = await authService.getUsers();
    final Map<String, dynamic> profiles = await _getProfiles();

    final Object? foundProfile = profiles[username];
    final Map<String, dynamic> profile =
        foundProfile is Map<String, dynamic> ? foundProfile : <String, dynamic>{};

    if (!mounted) {
      return;
    }

    setState(() {
      final Map<String, dynamic>? account =
          users[username] is Map<String, dynamic> ? users[username] as Map<String, dynamic> : null;
      _username = username;
      _profile = <String, dynamic>{
        'fullName': profile['fullName'] ??
            account?['fullName'] ??
            username,
        'gender': profile['gender'] ?? '',
        'birthday': profile['birthday'] ?? '',
        'phone': profile['phone'] ?? '',
        'email': profile['email'] ?? account?['email'] ?? '',
        'displayUsername': profile['displayUsername'] ?? username,
        'address': profile['address'] ?? '',
        'avatar': profile['avatar'],
      };
      _isLoading = false;
    });
  }

  Future<void> _goToEditProfile() async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _EditProfilePage(
          username: _username,
          initialProfile: _profile,
          storageKey: _profileKey,
        ),
      ),
    );

    if (changed == true) {
      await _loadProfile();
    }
  }

  Future<void> _goToChangePassword() async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _ChangePasswordPage(username: _username),
      ),
    );

    if (changed == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully.'),
        ),
      );
    }
  }

  Future<void> _goToMyReports() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _MyReportsPage(username: _username),
      ),
    );
  }

  Future<void> _logout() async {
    await AuthService().clearSession();
    if (!mounted) {
      return;
    }
    Navigator.pushNamedAndRemoveUntil(context, '/login', (Route<dynamic> _) => false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppPalette.navy,
        body: Center(child: CircularProgressIndicator(color: AppPalette.teal)),
      );
    }

    return Scaffold(
      backgroundColor: AppPalette.navy,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const _HeaderBar(title: 'Profile', showBack: false),
              _ProfileHero(
                fullName: _textOrDash(_profile['fullName'] as String?),
                username: '@${_textOrDash(_profile['displayUsername'] as String?)}',
                avatarBase64: _profile['avatar'] as String?,
                onEditTap: _goToEditProfile,
              ),
              const SizedBox(height: 14),
              _InfoSection(
                fields: <_InfoFieldData>[
                  _InfoFieldData('Full Name', _profile['fullName'] as String?),
                  _InfoFieldData('Gender', _profile['gender'] as String?),
                  _InfoFieldData('Birthday', _profile['birthday'] as String?),
                  _InfoFieldData('Phone Number', _profile['phone'] as String?),
                  _InfoFieldData('Email', _profile['email'] as String?),
                  _InfoFieldData('Username', '@${_profile['displayUsername'] ?? _username}'),
                  _InfoFieldData('Address', _profile['address'] as String?),
                ],
              ),
              const SizedBox(height: 12),
              _MenuSection(
                onMyReports: _goToMyReports,
                onChangePassword: _goToChangePassword,
                onHelp: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Help & Support will be available soon.'),
                    ),
                  );
                },
                onLogout: _logout,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _textOrDash(String? value) {
    final String text = (value ?? '').trim();
    return text.isEmpty ? '—' : text;
  }
}

class _HeaderBar extends StatelessWidget {
  const _HeaderBar({
    required this.title,
    this.showBack = true,
  });

  final String title;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: AppPalette.navySoft,
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 36,
            height: 36,
            child: showBack
                ? OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      shape: const CircleBorder(),
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Icon(Icons.arrow_back, color: Colors.white, size: 18),
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.fullName,
    required this.username,
    required this.avatarBase64,
    required this.onEditTap,
  });

  final String fullName;
  final String username;
  final String? avatarBase64;
  final VoidCallback onEditTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppPalette.navySoft,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        children: <Widget>[
          _AvatarCircle(size: 96, avatarBase64: avatarBase64),
          const SizedBox(height: 14),
          Text(
            fullName,
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            username,
            style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.95), fontSize: 13),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.teal,
                foregroundColor: AppPalette.navy,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: onEditTap,
              child: const Text(
                'Edit Profile',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoFieldData {
  const _InfoFieldData(this.label, this.value);

  final String label;
  final String? value;
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.fields});

  final List<_InfoFieldData> fields;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppPalette.navySoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: fields
            .map(
              (_InfoFieldData field) => Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      field.label.toUpperCase(),
                      style: TextStyle(
                        color: AppPalette.slate.withValues(alpha: 0.85),
                        letterSpacing: 0.8,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      (field.value == null || field.value!.trim().isEmpty) ? '—' : field.value!,
                      style: TextStyle(
                        color: (field.value == null || field.value!.trim().isEmpty)
                            ? AppPalette.slate.withValues(alpha: 0.65)
                            : Colors.white,
                        fontSize: 15,
                        fontStyle: (field.value == null || field.value!.trim().isEmpty)
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _MenuSection extends StatelessWidget {
  const _MenuSection({
    required this.onMyReports,
    required this.onChangePassword,
    required this.onHelp,
    required this.onLogout,
  });

  final VoidCallback onMyReports;
  final VoidCallback onChangePassword;
  final VoidCallback onHelp;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      decoration: BoxDecoration(
        color: AppPalette.navySoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: <Widget>[
          _MenuItem(
            icon: Icons.description_outlined,
            label: 'My Reports',
            onTap: onMyReports,
          ),
          _MenuItem(
            icon: Icons.lock_outline,
            label: 'Change Password',
            onTap: onChangePassword,
          ),
          _MenuItem(
            icon: Icons.support_agent,
            label: 'Help & Support',
            onTap: onHelp,
          ),
          _MenuItem(
            icon: Icons.logout,
            label: 'Log out',
            onTap: onLogout,
            danger: true,
          ),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Color textColor = danger ? const Color(0xFFFFA3A3) : Colors.white;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: danger
                    ? const Color(0x55EF4444)
                    : AppPalette.teal.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: danger ? const Color(0xFFFFB4B4) : AppPalette.teal),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
              ),
            ),
            Icon(Icons.chevron_right, color: AppPalette.slate.withValues(alpha: 0.8)),
          ],
        ),
      ),
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  const _AvatarCircle({
    required this.size,
    required this.avatarBase64,
  });

  final double size;
  final String? avatarBase64;

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = _decodeAvatar(avatarBase64);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: 2.8),
        color: AppPalette.teal.withValues(alpha: 0.16),
      ),
      child: ClipOval(
        child: bytes == null
            ? const Icon(Icons.person, color: AppPalette.teal, size: 42)
            : Image.memory(bytes, fit: BoxFit.cover),
      ),
    );
  }

  Uint8List? _decodeAvatar(String? base64Data) {
    if (base64Data == null || base64Data.isEmpty) {
      return null;
    }
    try {
      return base64Decode(base64Data);
    } catch (_) {
      return null;
    }
  }
}

class _EditProfilePage extends StatefulWidget {
  const _EditProfilePage({
    required this.username,
    required this.initialProfile,
    required this.storageKey,
  });

  final String username;
  final Map<String, dynamic> initialProfile;
  final String storageKey;

  @override
  State<_EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<_EditProfilePage> {
  static const String _profilesTable = 'user_profiles';

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  String _gender = '';
  String _birthday = '';
  String? _avatarBase64;
  String? _errorMessage;
  bool _isSaving = false;

  SupabaseClient? get _supabaseClient {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _fullNameController.text = (widget.initialProfile['fullName'] ?? '').toString();
    _phoneController.text = (widget.initialProfile['phone'] ?? '').toString();
    _emailController.text = (widget.initialProfile['email'] ?? '').toString();
    _usernameController.text = ((widget.initialProfile['displayUsername'] ?? widget.username) as String);
    _addressController.text = (widget.initialProfile['address'] ?? '').toString();
    _gender = (widget.initialProfile['gender'] ?? '').toString();
    _birthday = (widget.initialProfile['birthday'] ?? '').toString();
    _avatarBase64 = widget.initialProfile['avatar'] as String?;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 84,
    );
    if (file == null) {
      return;
    }
    final Uint8List bytes = await file.readAsBytes();
    if (!mounted) {
      return;
    }
    setState(() {
      _avatarBase64 = base64Encode(bytes);
    });
  }

  Future<void> _pickBirthday() async {
    final DateTime initialDate = DateTime.tryParse(_birthday) ?? DateTime(2000, 1, 1);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked == null) {
      return;
    }
    setState(() {
      _birthday =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _save() async {
    final String fullName = _fullNameController.text.trim();
    if (fullName.isEmpty) {
      setState(() => _errorMessage = 'Full name is required.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(widget.storageKey) ?? '{}';
    final Object? decoded = jsonDecode(raw);
    final Map<String, dynamic> profiles =
        decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};

    final Object? existingProfile = profiles[widget.username];
    final Map<String, dynamic> existing =
        existingProfile is Map<String, dynamic> ? existingProfile : <String, dynamic>{};

    profiles[widget.username] = <String, dynamic>{
      ...existing,
      'fullName': fullName,
      'gender': _gender,
      'birthday': _birthday,
      'phone': _phoneController.text.trim(),
      'email': _emailController.text.trim(),
      'displayUsername': _usernameController.text.trim().isEmpty
          ? widget.username
          : _usernameController.text.trim(),
      'address': _addressController.text.trim(),
      'avatar': _avatarBase64,
    };

    await prefs.setString(widget.storageKey, jsonEncode(profiles));

    final SupabaseClient? client = _supabaseClient;
    if (client != null) {
      try {
        await client.from(_profilesTable).upsert(
          <String, dynamic>{
            'username': widget.username,
            'full_name': fullName,
            'gender': _gender,
            'birthday': _birthday,
            'phone': _phoneController.text.trim(),
            'email': _emailController.text.trim().toLowerCase(),
            'display_username': _usernameController.text.trim().isEmpty
                ? widget.username
                : _usernameController.text.trim(),
            'address': _addressController.text.trim(),
            'avatar': _avatarBase64,
            'updated_at': DateTime.now().toIso8601String(),
          },
          onConflict: 'username',
        );
      } catch (_) {
        // Keep local save behavior when cloud sync is unavailable.
      }
    }

    final AuthService authService = AuthService();
    final Map<String, dynamic> users = await authService.getUsers();
    final Object? existingUser = users[widget.username];
    if (existingUser is Map<String, dynamic>) {
      existingUser['fullName'] = fullName;
      existingUser['email'] = _emailController.text.trim().toLowerCase();
      users[widget.username] = existingUser;
      await authService.saveUsers(users);
    }

    if (!mounted) {
      return;
    }

    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile updated!'),
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.navy,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              const _HeaderBar(title: 'Edit Profile'),
              Container(
                width: double.infinity,
                color: AppPalette.navySoft,
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Column(
                  children: <Widget>[
                    GestureDetector(
                      onTap: _pickAvatar,
                      child: Stack(
                        children: <Widget>[
                          _AvatarCircle(size: 88, avatarBase64: _avatarBase64),
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.3),
                                shape: BoxShape.circle,
                              ),
                              child: const Center(
                                child: Icon(Icons.camera_alt, color: Colors.white),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: const BoxDecoration(
                                color: AppPalette.teal,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.camera_alt, size: 14, color: AppPalette.navy),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap to change photo',
                      style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.95), fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x553C1010),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFFFFB4B4), fontWeight: FontWeight.w600),
                  ),
                ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                decoration: BoxDecoration(
                  color: AppPalette.navySoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: <Widget>[
                    _EditField(label: 'Full Name', child: _lineInput(_fullNameController, 'Your full name')),
                    _EditField(
                      label: 'Gender / Birthday',
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _gender.isEmpty ? null : _gender,
                              dropdownColor: AppPalette.navyCard,
                              style: const TextStyle(color: Colors.white),
                              decoration: _fieldDecoration('Select'),
                              items: const <String>[
                                'Male',
                                'Female',
                                'Other',
                                'Prefer not to say',
                              ]
                                  .map(
                                    (String item) => DropdownMenuItem<String>(
                                      value: item,
                                      child: Text(item),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (String? value) {
                                setState(() => _gender = value ?? '');
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: _pickBirthday,
                              child: InputDecorator(
                                decoration: _fieldDecoration('Select date'),
                                child: Text(
                                  _birthday.isEmpty ? 'YYYY-MM-DD' : _birthday,
                                  style: TextStyle(
                                    color: _birthday.isEmpty
                                        ? AppPalette.slate.withValues(alpha: 0.7)
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _EditField(label: 'Phone Number', child: _lineInput(_phoneController, '+63 9XX XXX XXXX')),
                    _EditField(label: 'Email', child: _lineInput(_emailController, 'you@example.com')),
                    _EditField(
                      label: 'Username',
                      child: Row(
                        children: <Widget>[
                          Text('@', style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.9))),
                          const SizedBox(width: 6),
                          Expanded(child: _lineInput(_usernameController, 'username')),
                        ],
                      ),
                    ),
                    _EditField(
                      label: 'Address',
                      showBorder: false,
                      child: _lineInput(
                        _addressController,
                        'House No., Street, Brgy, City, Province',
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.teal,
                      foregroundColor: AppPalette.navy,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _isSaving ? null : _save,
                    child: Text(_isSaving ? 'Saving...' : 'Save Changes'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lineInput(TextEditingController controller, String hint) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: _fieldDecoration(hint),
    );
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: AppPalette.slate.withValues(alpha: 0.7)),
      border: InputBorder.none,
      isDense: true,
    );
  }
}

class _EditField extends StatelessWidget {
  const _EditField({
    required this.label,
    required this.child,
    this.showBorder = true,
  });

  final String label;
  final Widget child;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        border: showBorder
            ? Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06)))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              color: AppPalette.slate.withValues(alpha: 0.88),
              fontSize: 11,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          child,
        ],
      ),
    );
  }
}

class _ChangePasswordPage extends StatefulWidget {
  const _ChangePasswordPage({required this.username});

  final String username;

  @override
  State<_ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<_ChangePasswordPage> {
  final TextEditingController _currentController = TextEditingController();
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _feedback;
  bool _isPositive = false;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    final AuthService authService = AuthService();
    final Map<String, dynamic> users = await authService.getUsers();
    final Object? userObject = users[widget.username];

    if (userObject is! Map<String, dynamic>) {
      _setFeedback('Account not found.', false);
      return;
    }

    final String currentPw = _currentController.text;
    final String newPw = _newController.text;
    final String confirmPw = _confirmController.text;

    if ((userObject['password'] ?? '') != currentPw) {
      _setFeedback('Current password is incorrect.', false);
      return;
    }
    if (newPw.length < 6) {
      _setFeedback('New password must be at least 6 characters.', false);
      return;
    }
    if (newPw != confirmPw) {
      _setFeedback('New passwords do not match.', false);
      return;
    }
    if (newPw == currentPw) {
      _setFeedback('New password must be different from current.', false);
      return;
    }

    userObject['password'] = newPw;
    users[widget.username] = userObject;
    await authService.saveUsers(users);

    _currentController.clear();
    _newController.clear();
    _confirmController.clear();
    _setFeedback('Password updated!', true);

    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  void _setFeedback(String text, bool ok) {
    if (!mounted) {
      return;
    }
    setState(() {
      _feedback = text;
      _isPositive = ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.navy,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              const _HeaderBar(title: 'Change Password'),
              if (_feedback != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isPositive ? const Color(0x55306512) : const Color(0x553C1010),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _feedback!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _isPositive ? const Color(0xFFB9F6CA) : const Color(0xFFFFB4B4),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                decoration: BoxDecoration(
                  color: AppPalette.navySoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: <Widget>[
                    _PasswordField(
                      label: 'Current Password',
                      controller: _currentController,
                      obscure: _obscureCurrent,
                      onToggle: () => setState(() => _obscureCurrent = !_obscureCurrent),
                    ),
                    _PasswordField(
                      label: 'New Password',
                      controller: _newController,
                      obscure: _obscureNew,
                      onToggle: () => setState(() => _obscureNew = !_obscureNew),
                    ),
                    _PasswordField(
                      label: 'Confirm New Password',
                      controller: _confirmController,
                      obscure: _obscureConfirm,
                      onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                      showBorder: false,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.teal,
                      foregroundColor: AppPalette.navy,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _updatePassword,
                    child: const Text('Update Password'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.label,
    required this.controller,
    required this.obscure,
    required this.onToggle,
    this.showBorder = true,
  });

  final String label;
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggle;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        border: showBorder
            ? Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06)))
            : null,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    color: AppPalette.slate.withValues(alpha: 0.88),
                    fontSize: 11,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                TextField(
                  controller: controller,
                  obscureText: obscure,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'Enter ${label.toLowerCase()}',
                    hintStyle: TextStyle(color: AppPalette.slate.withValues(alpha: 0.72)),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onToggle,
            icon: Icon(
              obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              color: AppPalette.slate.withValues(alpha: 0.95),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyReportsPage extends StatefulWidget {
  const _MyReportsPage({required this.username});

  final String username;

  @override
  State<_MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<_MyReportsPage> {
  bool _loading = true;
  List<ReportEntry> _reports = <ReportEntry>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<ReportEntry> reports = await ReportRepository.loadForUser(widget.username);
    reports.sort((ReportEntry a, ReportEntry b) => b.createdAt.compareTo(a.createdAt));
    if (!mounted) {
      return;
    }
    setState(() {
      _reports = reports;
      _loading = false;
    });
  }

  Future<void> _delete(ReportEntry report) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppPalette.navySoft,
          title: const Text('Delete report?', style: TextStyle(color: Colors.white)),
          content: Text(
            'This action cannot be undone.',
            style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.95)),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel', style: TextStyle(color: AppPalette.slate)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete', style: TextStyle(color: Color(0xFFFF8A8A))),
            ),
          ],
        );
      },
    );

    if (confirm != true) {
      return;
    }

    await ReportRepository.deleteById(report.id);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report deleted.'),
        ),
      );
    }
  }

  Future<void> _edit(ReportEntry report) async {
    final TextEditingController nameController = TextEditingController(text: report.name);
    final TextEditingController addressController = TextEditingController(text: report.address);
    String selectedLevel = FloodLevels.byValue(report.level).value;

    final bool? save = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              backgroundColor: AppPalette.navySoft,
              title: const Text('Edit Report', style: TextStyle(color: Colors.white)),
              content: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    TextField(
                      controller: nameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Name',
                        labelStyle: TextStyle(color: AppPalette.slate.withValues(alpha: 0.92)),
                      ),
                    ),
                    TextField(
                      controller: addressController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Address',
                        labelStyle: TextStyle(color: AppPalette.slate.withValues(alpha: 0.92)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: selectedLevel,
                      dropdownColor: AppPalette.navyCard,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(labelText: 'Level'),
                      items: FloodLevels.options
                          .map(
                            (FloodLevelOption option) => DropdownMenuItem<String>(
                              value: option.value,
                              child: Text(option.label),
                            ),
                          )
                          .toList(),
                      onChanged: (String? value) {
                        setDialogState(() => selectedLevel = value ?? selectedLevel);
                      },
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel', style: TextStyle(color: AppPalette.slate)),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Save', style: TextStyle(color: AppPalette.teal)),
                ),
              ],
            );
          },
        );
      },
    );

    if (save == true) {
      await ReportRepository.upsert(
        report.copyWith(
          name: nameController.text.trim().isEmpty ? report.name : nameController.text.trim(),
          address: addressController.text.trim().isEmpty
              ? report.address
              : addressController.text.trim(),
          level: FloodLevels.byValue(selectedLevel).value,
        ),
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report updated.'),
          ),
        );
      }
    }

    nameController.dispose();
    addressController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.navy,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const _HeaderBar(title: 'My Reports'),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: AppPalette.teal))
                  : _reports.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              'You have not submitted any reports yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppPalette.slate.withValues(alpha: 0.9),
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                          itemCount: _reports.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ReportEntry report = _reports[index];
                            final bool isRed = report.level.toLowerCase().contains('red');
                            final bool isYellow = report.level.toLowerCase().contains('yellow');
                            final Color borderColor = isRed
                                ? const Color(0xFFEF4444)
                                : isYellow
                                    ? const Color(0xFFF59E0B)
                                    : const Color(0xFF10B981);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppPalette.navySoft,
                                borderRadius: BorderRadius.circular(16),
                                border: Border(left: BorderSide(color: borderColor, width: 4)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          report.name,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: borderColor.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          report.level,
                                          style: TextStyle(
                                            color: borderColor,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    report.address,
                                    style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.95)),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: <Widget>[
                                      TextButton.icon(
                                        onPressed: () => _delete(report),
                                        icon: const Icon(Icons.delete_outline, size: 18),
                                        style: TextButton.styleFrom(foregroundColor: const Color(0xFFFFA3A3)),
                                        label: const Text('Delete'),
                                      ),
                                      const SizedBox(width: 6),
                                      TextButton.icon(
                                        onPressed: () => _edit(report),
                                        icon: const Icon(Icons.edit_outlined, size: 18),
                                        style: TextButton.styleFrom(foregroundColor: AppPalette.teal),
                                        label: const Text('Edit'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
