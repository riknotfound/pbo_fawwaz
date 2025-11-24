// lib/pages/storedetailpage.dart
import 'dart:convert';
import 'package:apiflutter/pages/addproductpage.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import 'daftartoko.dart';

class StoreDetailPage extends StatefulWidget {
  final Map<String, dynamic> toko;

  const StoreDetailPage(this.toko, {super.key});

  @override
  State<StoreDetailPage> createState() => _StoreDetailPageState();
}

class _StoreDetailPageState extends State<StoreDetailPage> {
  bool loading = false;
  String? error;
  Map<String, dynamic>? toko;
  List<Map<String, dynamic>> products = [];

  @override
  void initState() {
    super.initState();
    toko = widget.toko;
    _loadProducts();
  }

Future<void> _loadProducts() async {
  setState(() {
    loading = true;
    error = null;
  });

  try {
    // try to find toko id commonly used fields (dipakai hanya untuk fallback filter)
    final id = toko?['id'] ?? toko?['id_toko'] ?? toko?['id_store'] ?? toko?['idToko'];
    if (id == null) {
      products = [];
      setState(() => loading = false);
      return;
    }

    // Panggil endpoint khusus toko (server akan menggunakan token untuk tahu toko)
    final res = await ApiService().getProductsByStore();

    if (res['success'] == true) {
      dynamic d = res['data'];

      // Jika server mengembalikan list kosong, masih oke
      if (d is List) {
        // Untuk jaga-jaga: lakukan client-side filter berdasarkan id toko jika diperlukan
        final storeIdStr = id.toString();
        final filtered = d.where((e) {
          try {
            final m = Map<String, dynamic>.from(e);
            final ownerKeys = ['id_toko','id_store','id_owner','toko_id','owner_id','store_id'];
            for (var k in ownerKeys) {
              if (m.containsKey(k) && m[k]?.toString() == storeIdStr) return true;
            }
            if (m['toko'] is Map && (m['toko']['id']?.toString() ?? '') == storeIdStr) return true;
          } catch (_) {}
          return false;
        }).map((e) => Map<String, dynamic>.from(e)).toList();

        // Jika filtered non-empty, gunakan; kalau filtered kosong gunakan seluruh d
        products = filtered.isNotEmpty ? filtered : d.map((e) => Map<String, dynamic>.from(e)).toList();
      } else if (d is Map) {
        products = [Map<String, dynamic>.from(d)];
      } else {
        products = [];
      }
    } else {
      products = [];
      if (res['message'] != null) error = res['message'].toString();
    }
  } catch (e) {
    error = 'Exception: $e';
  } finally {
    if (mounted) setState(() => loading = false);
  }
}


  Future<void> _refreshStore() async {
    setState(() {
      loading = true;
      error = null;
    });

    final res = await ApiService().getMyStore();
    if (res['success'] == true && res['data'] != null) {
      final data = res['data'];
      if (data is List && data.isNotEmpty) {
        toko = Map<String, dynamic>.from(data[0]);
      } else if (data is Map) {
        toko = Map<String, dynamic>.from(data);
      }
    } else {
      error = res['message'] ?? "Gagal memuat toko";
    }

    await _loadProducts();
    if (mounted) setState(() => loading = false);
  }

  Future<void> _openAddProduct() async {
    final tokoId = toko?['id'] ?? toko?['id_toko'] ?? toko?['id_store'];
    final res = await Navigator.push(context, MaterialPageRoute(builder: (_) => AddProductPage(tokoId: tokoId)));
    if (res == true) {
      // refresh products after adding
      await _loadProducts();
    }
  }

  Future<void> _deleteStore() async {
    final id = toko?['id'] ?? toko?['id_toko'] ?? toko?['id_store'];
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("ID Toko tidak ditemukan")));
      return;
    }

    final confirm = await showDialog(context: context, builder: (_) => AlertDialog(
      title: const Text('Hapus Toko'),
      content: const Text('Yakin ingin menghapus toko ini?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
      ],
    ));

    if (confirm != true) return;

    setState(() => loading = true);
    final res = await ApiService().deleteStore(id);
    setState(() => loading = false);

    if (res['success'] == true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message']?.toString() ?? 'Toko dihapus')));
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message']?.toString() ?? 'Gagal menghapus toko')));
    }
  }

  String _firstImageUrl(Map<String, dynamic> product) {
    try {
      final images = product['images'] ?? product['gambar'] ?? product['image'] ?? product['images_url'];
      if (images is List && images.isNotEmpty) {
        final first = images[0];
        if (first is String) return first;
        if (first is Map) {
          return first['url']?.toString() ?? first['path']?.toString() ?? '';
        }
      }
      if (images is String) return images;
    } catch (_) {}
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final nama = toko?['nama_toko'] ?? toko?['nama'] ?? '-';
    final deskripsi = toko?['deskripsi'] ?? '-';
    final gambar = toko?['gambar'];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Toko'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refreshStore),
        ],
      ),
      floatingActionButton: (toko != null)
          ? FloatingActionButton.extended(
              onPressed: _openAddProduct,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Produk'),
            )
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // header
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: gambar != null && gambar != ''
                        ? Image.network(gambar, height: 180, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.store, size: 80))
                        : Container(height: 180, color: Colors.grey.shade300, child: const Center(child: Icon(Icons.store, size: 80))),
                  ),
                  const SizedBox(height: 12),
                  Text(nama.toString(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(deskripsi.toString(), style: const TextStyle(fontSize: 16)),
                  const SizedBox(height: 16),

                  // products header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Produk', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text('${products.length} item'),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
                  if (products.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: Text('Belum ada produk'))),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: products.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final p = products[i];
                      final title = p['nama_produk'] ?? p['nama'] ?? '-';
                      final price = p['harga']?.toString() ?? p['price']?.toString() ?? '-';
                      final img = _firstImageUrl(p);

                      return Card(
                        child: ListTile(
                          leading: img != ''
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.network(img, width: 64, height: 64, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image)),
                                )
                              : const Icon(Icons.image, size: 40),
                          title: Text(title.toString()),
                          subtitle: Text('Harga: $price'),
                          onTap: () {
                            // bisa buka detail produk jika ada halaman product detail
                          },
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(child: ElevatedButton.icon(onPressed: () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const DaftarTokoPage())).then((_) => _refreshStore());
                      }, icon: const Icon(Icons.edit), label: const Text('Edit Toko'))),
                      const SizedBox(width: 10),
                      Expanded(child: OutlinedButton.icon(onPressed: _deleteStore, icon: const Icon(Icons.delete, color: Colors.red), label: const Text('Hapus Toko', style: TextStyle(color: Colors.red)))),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
