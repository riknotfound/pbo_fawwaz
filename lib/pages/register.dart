// lib/pages/register.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import 'login.dart';
import 'mainpage.dart';

class Register extends StatefulWidget {
  const Register({super.key});

  @override
  State<Register> createState() => _RegisterState();
}

class _RegisterState extends State<Register> {
  final _namaCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _kontakCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _loading = false;
  String? _error;

  final ApiService api = ApiService();

  @override
  void dispose() {
    _namaCtrl.dispose();
    _kontakCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _doRegister() async {
    final nama = _namaCtrl.text.trim();
    final kontak = _kontakCtrl.text.trim();
    final username = _usernameCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (nama.isEmpty || kontak.isEmpty || username.isEmpty || password.isEmpty) {
      setState(() => _error = 'Nama, kontak, username, dan kata sandi wajib diisi');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await api.register(
      nama: nama,
      kontak: kontak,
      username: username,
      password: password,
    );

    if (res['success'] == true) {
      final token = res['token']?.toString();
      if (token != null && token.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token);
        if (res['data'] != null) {
          await prefs.setString('user_data', jsonEncode(res['data']));
        }
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainPage()));
      } else {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Berhasil'),
            content: Text(res['message']?.toString() ?? 'Registrasi berhasil. Silakan masuk.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Login()));
                },
                child: const Text('Ke Login'),
              ),
            ],
          ),
        );
      }
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Registrasi gagal';
      });
    }

    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final grad1 = const Color(0xFF0EA5E9);
    final grad2 = const Color(0xFF4FD1C5);
    final accent = const Color(0xFF1FB6FF);

    final screenW = MediaQuery.of(context).size.width;
    final isWide = screenW > 600;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [grad1, grad2], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 420 : double.infinity),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(0.12)),
                      child: const Icon(Icons.person_add_alt_1_outlined, size: 56, color: Colors.white),
                    ),
                    const SizedBox(height: 14),
                    const Text('DAFTAR', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 20),

                    Material(
                      elevation: 10,
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                        child: Column(
                          children: [
                            if (_error != null) ...[
                              Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 10),
                            ],

                            _buildInput(controller: _namaCtrl, hint: 'Nama Lengkap', icon: Icons.person_outline),
                            const SizedBox(height: 12),
                            _buildInput(controller: _usernameCtrl, hint: 'Username / Email', icon: Icons.email_outlined),
                            const SizedBox(height: 12),
                            _buildInput(controller: _kontakCtrl, hint: 'Nomor Telepon', icon: Icons.phone_android_outlined, keyboardType: TextInputType.phone),
                            const SizedBox(height: 12),
                            _buildInput(controller: _passwordCtrl, hint: 'Kata sandi', icon: Icons.lock_outline, obscure: true),

                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _loading ? null : _doRegister,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                                  elevation: 0,
                                ),
                                child: _loading
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                    : const Text('Daftar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              ),
                            ),

                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Login())),
                              child: const Text('Sudah punya akun? Masuk', style: TextStyle(fontSize: 13, color: Colors.black54)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFFF5F5F7),
        hintText: hint,
        prefixIcon: Icon(icon, color: Colors.black54),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
      ),
    );
  }
}
