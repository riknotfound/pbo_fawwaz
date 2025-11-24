// lib/guestpage.dart
import 'dart:async';
import 'package:apiflutter/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
class GuestPage extends StatefulWidget {
  const GuestPage({Key? key}) : super(key: key);

  @override
  State<GuestPage> createState() => _GuestPageState();
}

class _GuestPageState extends State<GuestPage> {
  final ApiService _api = ApiService();
  bool _isLoggedIn = false;
  String? _userName;
  bool _loading = true;
  List<Map<String, dynamic>> _products = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _initStateAsync();
  }

  Future<void> _initStateAsync() async {
    await _checkSession();
    if (_isLoggedIn) {
      await _loadProfile();
      await _loadProducts();
    }
    setState(() => _loading = false);
  }

  Future<void> _checkSession() async {
    final token = await ApiService.getToken();
    setState(() {
      _isLoggedIn = token != null && token.isNotEmpty;
    });
  }

  Future<void> _loadProfile() async {
    try {
      final res = await _api.getProfile();
      if (res['success'] == true && res['data'] != null) {
        final Map<String, dynamic> data = Map<String, dynamic>.from(res['data']);
        setState(() {
          // contoh: server punya field 'nama' atau 'name' atau 'username'
          _userName = (data['nama'] ?? data['name'] ?? data['username'])?.toString();
        });
      } else {
        // kalau error, jangan crash: tetap biarkan user tetap login state tapi tanpa nama
        setState(() {
          _userName = null;
        });
      }
    } catch (e) {
      setState(() {
        _userName = null;
      });
    }
  }

  Future<void> _loadProducts() async {
    setState(() {
      _error = null;
    });
    try {
      final res = await _api.getProductsByStore();
      if (res['success'] == true) {
        final dynamic data = res['data'] ?? res['products'] ?? [];
        final list = <Map<String, dynamic>>[];
        if (data is List) {
          for (final item in data) {
            if (item is Map) list.add(Map<String, dynamic>.from(item));
            else list.add({'value': item});
          }
        } else if (data is Map) {
          list.add(Map<String, dynamic>.from(data));
        }
        setState(() {
          _products = list;
        });
      } else {
        // kalau gagal, coba getProducts() publik
        final pub = await _api.getProducts();
        if (pub['success'] == true && pub['products'] != null) {
          final p = pub['products'];
          final list = <Map<String, dynamic>>[];
          if (p is List) {
            for (final item in p) {
              if (item is Map) list.add(Map<String, dynamic>.from(item));
              else list.add({'value': item});
            }
          }
          setState(() {
            _products = list;
          });
        } else {
          setState(() {
            _error = res['message']?.toString() ?? 'Gagal memuat produk';
          });
        }
      }
    } catch (e) {
      setState(() {
        _error = 'Exception: $e';
      });
    }
  }

  void _onLoginTap() {
    Navigator.of(context).pushNamed('/login').then((_) => _refreshAfterAuth());
  }

  void _onRegisterTap() {
    Navigator.of(context).pushNamed('/register').then((_) => _refreshAfterAuth());
  }

  Future<void> _refreshAfterAuth() async {
    setState(() {
      _loading = true;
    });
    await _checkSession();
    if (_isLoggedIn) {
      await _loadProfile();
      await _loadProducts();
    } else {
      // logged out or cancelled
      setState(() {
        _userName = null;
        _products = [];
      });
    }
    setState(() {
      _loading = false;
    });
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Beranda',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              if (_isLoggedIn) {
                Navigator.of(context).pushNamed('/profile');
              } else {
                _onLoginTap();
              }
            },
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.person, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotLoggedInCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(12),
                child: const Icon(Icons.store, size: 28, color: Colors.black54),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text("Selamat datang di Marketplace",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    SizedBox(height: 6),
                    Text("Kelola toko dan produkmu dengan mudah.",
                        style: TextStyle(color: Colors.black54)),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _onRegisterTap,
                  icon: const Icon(Icons.storefront_outlined),
                  label: const Text("Daftar Toko / Akun"),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    backgroundColor: Colors.blueAccent,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _onLoginTap,
                  icon: const Icon(Icons.login_outlined),
                  label: const Text("Masuk"),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    side: const BorderSide(color: Colors.black12),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildLoggedInHeader() {
    final name = _userName ?? 'Pengguna';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Card(
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: ListTile(
          leading: CircleAvatar(child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'P')),
          title: Text("Selamat datang, $name", style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text("Kelola toko dan produkmu dengan mudah."),
          trailing: IconButton(
            icon: const Icon(Icons.person),
            onPressed: () => Navigator.of(context).pushNamed('/profile'),
          ),
        ),
      ),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> p) {
    final title = (p['nama_produk'] ?? p['title'] ?? p['name'] ?? 'Produk contoh').toString();
    final price = (p['harga'] ?? p['price'] ?? '-').toString();
    final imageUrl = (p['gambar'] ?? p['image'] ?? p['images'] ?? '').toString();
    return Container(
      width: 200,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: imageUrl.isNotEmpty
                ? Image.network(imageUrl, fit: BoxFit.cover, width: double.infinity, errorBuilder: (_, __, ___) => const Placeholder())
                : const Placeholder(),
          ),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text("Harga: $price"),
        ],
      ),
    );
  }

  Widget _buildProductsSection() {
    if (_loading) {
      return const Center(child: Padding(
        padding: EdgeInsets.all(24.0),
        child: CircularProgressIndicator(),
      ));
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16.0),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              children: [
                Text("Terjadi kesalahan: $_error"),
                const SizedBox(height: 10),
                ElevatedButton(onPressed: _loadProducts, child: const Text("Coba lagi"))
              ],
            ),
          ),
        ),
      );
    }

    if (_products.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              children: [
                const Text("Belum ada produk yang tersedia."),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _isLoggedIn ? () => Navigator.of(context).pushNamed('/product_create') : _onLoginTap,
                  child: Text(_isLoggedIn ? "Tambah Produk" : "Masuk untuk menambah"),
                )
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 220,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: _products.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => _buildProductCard(_products[i]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF00B4DB), Color(0xFF46E2C6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              if (!_isLoggedIn) _buildNotLoggedInCard() else _buildLoggedInHeader(),
              Expanded(
                child: ListView(
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Text("Rekomendasi", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                    _buildProductsSection(),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Card(
                        elevation: 4,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: ListTile(
                          leading: const Icon(Icons.info_outline),
                          title: const Text("Tentang Aplikasi"),
                          subtitle: const Text("Versi: 1.0"),
                          trailing: TextButton.icon(
                            onPressed: _onLoginTap,
                            icon: const Icon(Icons.login),
                            label: const Text("Masuk"),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
