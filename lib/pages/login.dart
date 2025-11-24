// lib/pages/login.dart
import 'dart:convert';
import 'package:apiflutter/pages/register.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import 'mainpage.dart'; // pastikan mainpage.dart ada

class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final TextEditingController _usernameCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  final ApiService api = ApiService();

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _doLogin() async {
    final username = _usernameCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (username.isEmpty || password.isEmpty) {
      setState(() => _error = 'Username dan kata sandi wajib diisi');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await api.login(username: username, password: password);

    if (res['success'] == true && res['token'] != null) {
      final token = res['token'].toString();

      // simpan token
      await ApiService.saveToken(token);

      // simpan data user jika ada
      if (res['data'] != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_data', jsonEncode(res['data']));
      }

      if (!mounted) return;
      // pindah ke halaman utama
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainPage()));
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Gagal masuk';
      });
    }

    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    // warna gradien mirip mockup
    final grad1 = const Color(0xFF0EA5E9);
    final grad2 = const Color(0xFF4FD1C5);
    final accent = const Color(0xFF1FB6FF);

    final screenW = MediaQuery.of(context).size.width;
    final isWide = screenW > 600;

    return Scaffold(
      // tanpa AppBar standar, kita buat header di body agar sesuai mockup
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
                    // icon lingkaran
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.12),
                      ),
                      child: const Icon(Icons.check_circle_outline, size: 56, color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    const Text('SELAMAT DATANG', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 20),

                    // kartu putih melengkung
                    Material(
                      elevation: 10,
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                        child: Column(
                          children: [
                            // input dan pesan error
                            if (_error != null) ...[
                              Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 10),
                            ],

                            // username
                            _buildInput(
                              controller: _usernameCtrl,
                              hint: 'Username / Email',
                              icon: Icons.person_outline,
                              obscure: false,
                            ),
                            const SizedBox(height: 12),

                            // password
                            _buildInput(
                              controller: _passwordCtrl,
                              hint: 'Kata sandi',
                              icon: Icons.lock_outline,
                              obscure: true,
                            ),

                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {
                                  // aksi lupa kata sandi (kosongkan, bisa diisi nanti)
                                },
                                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 30)),
                                child: const Text('Lupa kata sandi?', style: TextStyle(fontSize: 13, color: Colors.black54)),
                              ),
                            ),

                            const SizedBox(height: 6),

                            // tombol login oval
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _loading ? null : _doLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                                  elevation: 0,
                                ),
                                child: _loading
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                    : const Text('Masuk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              ),
                            ),

                            const SizedBox(height: 8),

                            TextButton(
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Register())),
                              child: const Text('Belum punya akun? Daftar', style: TextStyle(fontSize: 13, color: Colors.black54)),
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
    required bool obscure,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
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
