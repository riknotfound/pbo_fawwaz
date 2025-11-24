// lib/pages/homepage.dart
import 'package:apiflutter/pages/daftartoko.dart';
import 'package:apiflutter/pages/profilpage.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Future<void> _handleDaftarToko() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("auth_token");

    // kalau belum login → arahkan ke halaman login
    if (token == null || token.isEmpty) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const Login()));
      return;
    }

    // sudah login → boleh daftar toko
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DaftarTokoPage()),
    );
  }

  Future<void> _openProfil() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("auth_token");

    if (token == null || token.isEmpty) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const Login()));
      return;
    }

    Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilPage()));
  }

  @override
  Widget build(BuildContext context) {
    final grad1 = const Color(0xFF0EA5E9);
    final grad2 = const Color(0xFF4FD1C5);
    final accent = const Color(0xFF1FB6FF);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [grad1, grad2], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Beranda', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    IconButton(
                      onPressed: () => _openProfil(),
                      icon: const Icon(Icons.person, color: Colors.white),
                      tooltip: 'Profil',
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // kartu welcome
                Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.storefront_rounded, size: 30),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                            Text('Selamat datang di Marketplace', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            SizedBox(height: 6),
                            Text('Kelola toko dan produkmu dengan mudah.', style: TextStyle(color: Colors.black54)),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // aksi cepat
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _handleDaftarToko,
                        icon: const Icon(Icons.storefront),
                        label: const Text('Daftar Toko'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _openProfil,
                        icon: const Icon(Icons.person_outline),
                        label: const Text('Profil'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black87,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // contoh area konten (produk / promosi)
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Rekomendasi', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        // placeholder daftar kartu
                        SizedBox(
                          height: 120,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 4,
                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                            itemBuilder: (_, i) => Material(
                              elevation: 6,
                              borderRadius: BorderRadius.circular(14),
                              color: Colors.white,
                              child: Container(
                                width: 200,
                                padding: const EdgeInsets.all(12),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Expanded(child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.grey[200]))),
                                  const SizedBox(height: 8),
                                  const Text('Produk contoh', style: TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 4),
                                  const Text('Harga: -', style: TextStyle(color: Colors.black54)),
                                ]),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // footer actions
                        Card(
                          elevation: 6,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(children: [
                              ListTile(
                                leading: const Icon(Icons.info_outline),
                                title: const Text('Tentang Aplikasi'),
                                subtitle: const Text('Versi: 1.0'),
                                onTap: () {},
                              ),
                              const Divider(),
                              ListTile(
                                leading: const Icon(Icons.login),
                                title: const Text('Masuk'),
                                onTap: () async {
                                  final prefs = await SharedPreferences.getInstance();
                                  await prefs.remove('auth_token');
                                  await prefs.remove('user_data');
                                  Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const Login()), (route) => false);
                                },
                              ),
                            ]),
                          ),
                        ),

                        const SizedBox(height: 36),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
