import 'package:flutter/material.dart';

import 'auth_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum AuthTab { login, register }

class _AuthScreenState extends State<AuthScreen> {
  final AuthService _authService = AuthService();

  final GlobalKey<FormState> _loginFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _registerFormKey = GlobalKey<FormState>();

  final TextEditingController _loginUsername = TextEditingController();
  final TextEditingController _loginPassword = TextEditingController();
  final TextEditingController _regFullName = TextEditingController();
  final TextEditingController _regUsername = TextEditingController();
  final TextEditingController _regPassword = TextEditingController();
  final TextEditingController _regConfirm = TextEditingController();

  AuthTab _activeTab = AuthTab.login;
  String? _errorMessage;
  String? _successMessage;

  @override
  void dispose() {
    _loginUsername.dispose();
    _loginPassword.dispose();
    _regFullName.dispose();
    _regUsername.dispose();
    _regPassword.dispose();
    _regConfirm.dispose();
    super.dispose();
  }

  void _showMessage({String? error, String? success}) {
    setState(() {
      _errorMessage = error;
      _successMessage = success;
    });
  }

  void _switchTab(AuthTab tab) {
    setState(() {
      _activeTab = tab;
      _errorMessage = null;
      _successMessage = null;
    });
  }

  Future<void> _handleRegister() async {
    if (!_registerFormKey.currentState!.validate()) {
      return;
    }

    final String fullName = _regFullName.text.trim();
    final String username = _regUsername.text.trim();
    final String password = _regPassword.text;
    final String confirm = _regConfirm.text;

    final AuthResult result = await _authService.register(
      fullName: fullName,
      username: username,
      email: '$username@floodwatch.local',
      password: password,
      confirm: confirm,
      role: 'user',
    );

    if (!result.success) {
      _showMessage(error: result.message);
      return;
    }

    _registerFormKey.currentState?.reset();
    _regFullName.clear();
    _regUsername.clear();
    _regPassword.clear();
    _regConfirm.clear();

    _showMessage(success: result.message);

    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      _switchTab(AuthTab.login);
    }
  }

  Future<void> _handleLogin() async {
    if (!_loginFormKey.currentState!.validate()) {
      return;
    }

    final AuthResult result = await _authService.login(
      identifier: _loginUsername.text,
      password: _loginPassword.text,
      scope: AuthLoginScope.user,
    );
    if (!result.success) {
      _showMessage(error: result.message);
      return;
    }

    final String? username = await _authService.getCurrentSession();
    _showMessage(success: 'Login successful! Session: ${username ?? ''}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Container(color: const Color(0xF20F172A)),
          Center(
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 400),
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
                boxShadow: const <BoxShadow>[
                  BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 10)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(Icons.water_drop, color: Color(0xFF0891B2)),
                      SizedBox(width: 8),
                      Text(
                        'Flood Watch',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _TabButton(
                          label: 'Login',
                          isActive: _activeTab == AuthTab.login,
                          onTap: () => _switchTab(AuthTab.login),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TabButton(
                          label: 'Register',
                          isActive: _activeTab == AuthTab.register,
                          onTap: () => _switchTab(AuthTab.register),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_errorMessage != null)
                    _AuthMessage(
                      text: _errorMessage!,
                      color: const Color(0xFF7F1D1D),
                    ),
                  if (_successMessage != null)
                    _AuthMessage(
                      text: _successMessage!,
                      color: const Color(0xFF064E3B),
                    ),
                  const SizedBox(height: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _activeTab == AuthTab.login ? _buildLoginForm() : _buildRegisterForm(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _loginFormKey,
      child: Column(
        key: const ValueKey<String>('login'),
        children: <Widget>[
          _AuthInput(
            controller: _loginUsername,
            hint: 'Email or Username',
            validator: (String? value) =>
                (value == null || value.trim().isEmpty) ? 'Email or username is required' : null,
          ),
          const SizedBox(height: 10),
          _AuthInput(
            controller: _loginPassword,
            hint: 'Password',
            obscure: true,
            validator: (String? value) =>
                (value == null || value.isEmpty) ? 'Password is required' : null,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0891B2),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: _handleLogin,
              child: const Text('Login'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterForm() {
    return Form(
      key: _registerFormKey,
      child: Column(
        key: const ValueKey<String>('register'),
        children: <Widget>[
          _AuthInput(
            controller: _regFullName,
            hint: 'Full Name',
            validator: (String? value) =>
                (value == null || value.trim().isEmpty) ? 'Full Name is required' : null,
          ),
          const SizedBox(height: 10),
          _AuthInput(
            controller: _regUsername,
            hint: 'Username',
            validator: (String? value) =>
                (value == null || value.trim().isEmpty) ? 'Username is required' : null,
          ),
          const SizedBox(height: 10),
          _AuthInput(
            controller: _regPassword,
            hint: 'Password',
            obscure: true,
            validator: (String? value) =>
                (value == null || value.isEmpty) ? 'Password is required' : null,
          ),
          const SizedBox(height: 10),
          _AuthInput(
            controller: _regConfirm,
            hint: 'Confirm Password',
            obscure: true,
            validator: (String? value) {
              if (value == null || value.isEmpty) {
                return 'Please confirm your password';
              }
              if (value != _regPassword.text) {
                return 'Passwords do not match';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0891B2),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: _handleRegister,
              child: const Text('Register'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: isActive ? Colors.white : const Color(0xFF94A3B8),
        backgroundColor: isActive ? const Color(0xFF0891B2) : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(vertical: 10),
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }
}

class _AuthInput extends StatelessWidget {
  const _AuthInput({
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.validator,
  });

  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      validator: validator,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
        filled: true,
        fillColor: const Color(0xFF0F172A),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _AuthMessage extends StatelessWidget {
  const _AuthMessage({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
    );
  }
}
