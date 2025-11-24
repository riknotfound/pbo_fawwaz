// lib/pages/productpage.dart
import 'package:apiflutter/pages/addproductpage.dart';
import 'package:apiflutter/pages/editproduct.dart';
import 'package:apiflutter/pages/productdetail.dart';
import 'package:flutter/material.dart';
import 'package:apiflutter/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProductPage extends StatefulWidget {
  const ProductPage({super.key});

  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage> {
  bool loading = true;
  String? errormsg;
  List<dynamic> products = [];
  dynamic myStore; // store data if user has a store

  // debug: simpan respon terakhir dari API
  Map<String, dynamic>? lastRawResp;

  // warna sesuai homepage.dart
  final Color grad1 = const Color(0xFF0EA5E9);
  final Color grad2 = const Color(0xFF4FD1C5);
  final Color accent = const Color(0xFF1FB6FF);

  @override
  void initState() {
    super.initState();
    loadProductsAndStore();
  }

  Future<void> loadProductsAndStore() async {
    setState(() {
      loading = true;
      errormsg = null;
      lastRawResp = null;
    });

    final api = ApiService();

    // ambil info toko (untuk menampilkan FAB)
    final storeRes = await api.getMyStore();
    if (storeRes['success'] == true && storeRes['data'] != null) {
      final data = storeRes['data'];
      myStore = (data is List && data.isNotEmpty) ? data[0] : data;
    } else {
      myStore = null;
    }

    try {
      // 1) ambil produk toko (spesifik)
      final prodRes = await api.getProductsByStore();
      print('DEBUG: productpage prodRes = $prodRes');
      lastRawResp = (prodRes is Map) ? Map<String, dynamic>.from(prodRes) : {'value': prodRes};

      List<dynamic> storeProducts = [];
      if (prodRes['success'] == true && prodRes['data'] != null) {
        final maybe = prodRes['data'];
        if (maybe is List) {
          storeProducts = maybe.map((e) => e is Map ? Map<String, dynamic>.from(e) : {'value': e}).toList();
        }
      }

      // 2) ambil produk publik (global) untuk gabungan
      final pubRes = await api.getProducts();
      print('DEBUG: productpage public getProducts => $pubRes');
      List<dynamic> publicProducts = [];
      if (pubRes['success'] == true) {
        final maybe = pubRes['products'] ?? pubRes['data'] ?? pubRes['result'] ?? pubRes;
        if (maybe is List) {
          publicProducts = maybe.map((e) => e is Map ? Map<String, dynamic>.from(e) : {'value': e}).toList();
        }
      }

      // 3) merge unik berdasarkan id heuristik
      String? getId(Map<String, dynamic> p) {
        final keys = ['id', 'id_produk', 'product_id', 'id_product', 'id_toko_produk'];
        for (final k in keys) {
          if (p.containsKey(k) && p[k] != null) return p[k]?.toString();
        }
        // fallback: coba 'nama_produk' + harga (kurang ideal)
        if (p.containsKey('nama_produk') && p.containsKey('harga')) {
          return '${p['nama_produk']}_${p['harga']}';
        }
        return null;
      }

      final Map<String, Map<String, dynamic>> mapById = {};

      // prefer menempatkan produk toko dulu (so user sees theirs on top)
      for (final item in storeProducts) {
        try {
          final m = Map<String, dynamic>.from(item);
          final id = getId(m) ?? UniqueKey().toString();
          // set canonical id field so EditProductPage can extract it
          m['id'] = id;
          // mark as store product
          m['_source'] = 'store';
          mapById[id] = m;
        } catch (_) {}
      }

      // then add public products if not duplicate
      for (final item in publicProducts) {
        try {
          final m = Map<String, dynamic>.from(item);
          final id = getId(m) ?? UniqueKey().toString();
          m['id'] = id;
          if (!mapById.containsKey(id)) {
            m['_source'] = 'public';
            mapById[id] = m;
          } else {
            // If duplicate exists but public has additional fields (e.g. images),
            // merge missing keys (optional)
            final existing = mapById[id]!;
            m.forEach((k, v) {
              if ((existing[k] == null || existing[k].toString().isEmpty) && v != null) {
                existing[k] = v;
              }
            });
            existing['_source'] = existing['_source'] ?? 'store';
          }
        } catch (_) {}
      }

      final merged = mapById.values.toList();

      setState(() {
        products = merged;
        loading = false;
        // keep lastRawResp for debug if needed
      });
    } catch (e, st) {
      print('DEBUG loadProductsAndStore EX: $e\n$st');
      setState(() {
        errormsg = 'Exception: $e';
        products = [];
        loading = false;
      });
    }
  }

  String _firstImage(Map<String, dynamic> p) {
    final api = ApiService();
    return api.firstImageUrl(p);
  }

  // Header kecil konsisten dengan homepage (title + profil/refresh icon)
  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [grad1, grad2], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      child: Row(
        children: [
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Produk',
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            onPressed: () async {
              await loadProductsAndStore();
              final pub = await ApiService().getProducts();
              print('DEBUG: public getProducts() => $pub');
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Public products: ${pub['total'] ?? '-'}')));
              }
            },
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh & test',
          ),
        ],
      ),
    );
  }

  // Kartu putih besar yang menampung list produk (mirip card di homepage)
  Widget _buildContentContainer(Widget child) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.08), blurRadius: 12, offset: Offset(0, 6)),
          ],
        ),
        child: child,
      ),
    );
  }

  Widget _buildProductCard(BuildContext context, Map<String, dynamic> p) {
    final imageUrl = _firstImage(p);
    final nama = p['nama_produk']?.toString() ?? '-';
    final harga = p['harga']?.toString() ?? '-';
    final stok = p['stok']?.toString() ?? '-';

    return Material(
      color: Colors.white,
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () async {
  debugPrint('TAP PRODUCT: $p');

  final product = Map<String, dynamic>.from(p);

  final id = product['id'] ??
      product['id_produk'] ??
      product['product_id'] ??
      product['id_product'] ??
      product['id_toko_produk'];

  if (product['id'] == null && id != null) {
    product['id'] = id.toString();
  }

  final result = await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ProductDetailPage(
        product: product,
        productId: id,
      ),
    ),
  );

  if (result == true) {
    await loadProductsAndStore();
  }
},
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 84,
                  height: 84,
                  color: Colors.grey[100],
                  child: imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => const Icon(Icons.image, size: 36, color: Colors.black26),
                        )
                      : const Icon(Icons.image_not_supported, size: 36, color: Colors.black26),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(nama, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('Harga: Rp $harga', style: const TextStyle(color: Colors.black87)),
                  const SizedBox(height: 4),
                  Text('Stok: $stok', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                ]),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () async {
                      // debug print memastikan 'p' berisi id
                      print('DEBUG: open EditProductPage product = $p');

                      final result = await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => EditProductPage(product: p)),
                      );

                      if (result == true) {
                        await loadProductsAndStore();
                      }
                    },
                    icon: Icon(Icons.edit, color: accent),
                    tooltip: 'Edit',
                  ),
                  IconButton(
                    onPressed: () async {
                      // implement delete jika perlu
                      final id = p['id'] ?? p['id_produk'];
                      if (id == null) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ID produk tidak ditemukan')));
                        return;
                      }
                      // optional: show confirm dialog then call ApiService().deleteProduct(id) if you have endpoint
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Hapus belum diimplementasikan')));
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    tooltip: 'Hapus',
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildBody() {
    if (loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(accent)),
            const SizedBox(height: 12),
            const Text('Memuat produk...', style: TextStyle(color: Colors.black54)),
          ],
        ),
      );
    }

    if (errormsg != null) {
      return Center(child: Text(errormsg!, style: const TextStyle(color: Colors.red)));
    }

    if (products.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined, size: 64, color: Colors.black26),
            const SizedBox(height: 12),
            const Text('Belum ada produk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            const Text('Tambahkan produk melalui tombol +', style: TextStyle(color: Colors.black54)),
            const SizedBox(height: 18),
            if (lastRawResp != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'DEBUG resp: ${lastRawResp.toString()}',
                  style: const TextStyle(fontSize: 12, color: Colors.black38),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 6),
      itemCount: products.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final p = Map<String, dynamic>.from(products[index]);
        return _buildProductCard(context, p);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          _buildHeader(context),
          _buildContentContainer(_buildBody()),
        ],
      ),
      floatingActionButton: myStore != null
          ? FloatingActionButton(
              onPressed: () async {
                final storeId = (myStore is Map)
                    ? (myStore['id'] ?? myStore['id_toko'] ?? myStore['id_store'])
                    : myStore;
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AddProductPage(tokoId: storeId)),
                );
                if (result == true) {
                  await loadProductsAndStore();
                }
              },
              backgroundColor: accent,
              child: const Icon(Icons.add),
              tooltip: 'Tambah Produk',
            )
          : null,
    );
  }
}
