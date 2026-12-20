import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/hydrowatch_theme.dart';
import 'home_screen.dart';
import 'main_shell_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      await ApiService.login(
        identifier: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainShellScreen()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HydroColors.bgSoft,
      body: SingleChildScrollView(
        child: Column(
          children: [
            CurvedHeader(
              height: 250,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  HydroDropLogo(size: 88),
                  SizedBox(height: 12),
                  Text(
                    'HYDROWATCH',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'MASUK',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: HydroColors.ultraDark,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const _FieldLabel('Nama/Email'),
                      _SoftInput(
                        controller: _emailCtrl,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Nama atau email wajib diisi.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      const _FieldLabel('Password'),
                      _SoftInput(
                        controller: _passCtrl,
                        obscure: true,
                        validator: (val) {
                          if (val == null || val.isEmpty) {
                            return 'Password wajib diisi.';
                          }
                          return null;
                        },
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Fitur reset password segera hadir')),
                            );
                          },
                          child: const Text(
                            'Lupa Password?',
                            style: TextStyle(
                              color: HydroColors.ultraDark,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          onPressed: _submitting ? null : _handleLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: HydroColors.ultraDark,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: _submitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'MASUK',
                                  style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.8),
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Tidak punya akun? ',
                            style: TextStyle(fontSize: 12, color: HydroColors.ultraDark),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(builder: (_) => const RegisterScreen()),
                              );
                            },
                            child: const Text(
                              'Daftar Akun',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: HydroColors.ultraDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      final phone = _phoneCtrl.text.trim();
      await ApiService.register(
        nama: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        noHp: phone.isEmpty ? null : phone,
        password: _passCtrl.text,
      );
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainShellScreen()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HydroColors.bgSoft,
      body: SingleChildScrollView(
        child: Column(
          children: [
            CurvedHeader(
              height: 220,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  HydroDropLogo(size: 78),
                  SizedBox(height: 10),
                  Text(
                    'HYDROWATCH',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'DAFTAR',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: HydroColors.ultraDark,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _FieldLabel('Nama'),
                      _SoftInput(
                        controller: _nameCtrl,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Nama wajib diisi.';
                          }
                          if (val.trim().length < 2) {
                            return 'Nama minimal 2 karakter.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      const _FieldLabel('Email'),
                      _SoftInput(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        validator: (val) {
                          final v = val?.trim() ?? '';
                          if (v.isEmpty) return 'Email wajib diisi.';
                          final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                          if (!emailRegex.hasMatch(v)) {
                            return 'Format email tidak valid.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      const _FieldLabel('No HP'),
                      _SoftInput(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        validator: (val) {
                          final v = val?.trim() ?? '';
                          if (v.isNotEmpty && v.length < 8) {
                            return 'No HP minimal 8 digit.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      const _FieldLabel('Password'),
                      _SoftInput(
                        controller: _passCtrl,
                        obscure: true,
                        validator: (val) {
                          if (val == null || val.isEmpty) {
                            return 'Password wajib diisi.';
                          }
                          if (val.length < 4) {
                            return 'Password minimal 4 karakter.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      const _FieldLabel('Konfirmasi Password'),
                      _SoftInput(
                        controller: _confirmCtrl,
                        obscure: true,
                        validator: (val) {
                          if (val != _passCtrl.text) {
                            return 'Konfirmasi password tidak sama.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          onPressed: _submitting ? null : _handleRegister,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: HydroColors.ultraDark,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: _submitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'DAFTAR',
                                  style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.8),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: HydroColors.ultraDark,
        ),
      ),
    );
  }
}

class _SoftInput extends StatelessWidget {
  final TextEditingController controller;
  final bool obscure;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  const _SoftInput({
    required this.controller,
    this.obscure = false,
    this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(fontSize: 13, color: HydroColors.ultraDark),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        filled: true,
        fillColor: HydroColors.fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}