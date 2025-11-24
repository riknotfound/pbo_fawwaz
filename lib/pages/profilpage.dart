// lib/pages/profilpage.dart
import 'dart:convert';

import 'package:apiflutter/pages/daftartoko.dart';
import 'package:apiflutter/pages/storedetailpage.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import 'login.dart';

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  bool loading = true;
  String? error;
  Map<String, dynamic>? user;
  dynamic toko; // bisa Map atau List tergantung API

  @override
  void initState() {
    super.initState();
    _loadProfileAndStore();
  }

  Future<void> _loadProfileAndStore() async {
    setState(() {
      loading = true;
      error = null;
    });

    final token = await ApiService.getToken();
    if (token == null || token.isEmpty) {
      setState(() {
        loading = false;
        user = null;
        toko = null;
      });
      return;
    }

    try {
      final profileRes = await ApiService().getProfile();
      if (profileRes['success'] == true && profileRes['data'] != null) {
        user = Map<String, dynamic>.from(profileRes['data']);
      } else {
        error = profileRes['message']?.toString() ?? 'Gagal mengambil profil';
      }

      final storeRes = await ApiService().getMyStore();
      if (storeRes['success'] == true) {
        final data = storeRes['data'];
        if (data is List && data.isNotEmpty) {
          toko = data[0];
        } else {
          toko = data;
        }
      }
    } catch (e) {
      error = 'Exception: $e';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _logout() async {
    await ApiService.removeToken();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const Login()),
      (route) => false,
    );
  }

  void _openDaftarToko() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DaftarTokoPage()),
    ).then((_) => _loadProfileAndStore());
  }

  Widget _buildUserCard(Color accent) {
    final displayName = user?['nama']?.toString() ?? user?['name']?.toString() ?? 'Pengguna';
    final username = user?['username']?.toString() ?? '-';
    final kontak = user?['kontak']?.toString() ?? '-';

    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: accent.withOpacity(0.18),
              child: Text(displayName.isNotEmpty ? displayName[0].toUpperCase() : '?', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(displayName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text('Username: $username'),
                const SizedBox(height: 4),
                Text('Kontak: $kontak'),
              ]),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                // refresh data
                await _loadProfileAndStore();
              },
              child: const Text('Segarkan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoreCard(Color accent) {
    if (toko == null) {
      return Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(14),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Anda belum mendaftarkan toko.', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _openDaftarToko,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Daftarkan Toko'),
            ),
          ]),
        ),
      );
    }

    final namaToko = (toko['nama_toko'] ?? toko['nama'] ?? '-').toString();
    final deskripsi = (toko['deskripsi'] ?? toko['alamat'] ?? '-').toString();
    final gambar = toko['gambar']?.toString();

    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        leading: (gambar != null && gambar.isNotEmpty)
            ? ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  gambar,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.store),
                ),
              )
            : Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.grey[200]),
                child: const Icon(Icons.store, size: 36, color: Colors.black54),
              ),
        title: Text(namaToko, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(deskripsi, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: ElevatedButton(
          onPressed: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => StoreDetailPage(toko)));
          },
          style: ElevatedButton.styleFrom(backgroundColor: accent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: const Text('Kelola Toko'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final grad1 = const Color(0xFF0EA5E9);
    final grad2 = const Color(0xFF4FD1C5);
    final accent = const Color(0xFF1FB6FF);

    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    if (user == null) {
      return Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(gradient: LinearGradient(colors: [grad1, grad2], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
          child: SafeArea(
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.person_outline, size: 64, color: Colors.white),
                const SizedBox(height: 12),
                const Text('Anda belum masuk', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const Login()));
                    _loadProfileAndStore();
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: accent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: const Text('Masuk'),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: LinearGradient(colors: [grad1, grad2], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // header
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const SizedBox(width: 6),
                    const Text('Profil', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 12),

                // content card
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _buildUserCard(accent),
                        const SizedBox(height: 12),
                        Align(alignment: Alignment.centerLeft, child: Text('Toko Saya', style: Theme.of(context).textTheme.bodyLarge)),
                        const SizedBox(height: 8),
                        _buildStoreCard(accent),
                        const SizedBox(height: 18),
                        // other account actions
                        Card(
                          elevation: 6,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(children: [
                              ListTile(
                                leading: const Icon(Icons.settings),
                                title: const Text('Pengaturan Akun'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () {},
                              ),
                              const Divider(),
                              ListTile(
                                leading: const Icon(Icons.exit_to_app),
                                title: const Text('Keluar'),
                                onTap: _logout,
                              ),
                            ]),
                          ),
                        ),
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
