// lib/pages/productdetail.dart
import 'package:apiflutter/pages/editproduct.dart';
import 'package:apiflutter/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class ProductDetailPage extends StatefulWidget {
  final Map<String, dynamic>? product;
  final dynamic productId;

  const ProductDetailPage({super.key, this.product, this.productId});

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  final ApiService api = ApiService();

  Map<String, dynamic>? _product;
  bool _loading = false;
  String? _error;

  final PageController _pageController = PageController();
  int _pageIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.product != null) {
      _product = Map<String, dynamic>.from(widget.product!);
    } else if (widget.productId != null) {
      _loadProductById(widget.productId);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadProductById(dynamic id) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await api.getProducts();
      if (res['success'] == true) {
        final List items = res['products'] ?? res['data'] ?? [];
        Map<String, dynamic>? found;
        for (final it in items) {
          if (it is Map) {
            final map = Map<String, dynamic>.from(it);
            final keys = ['id', 'id_produk', 'product_id', 'id_product', 'id_toko_produk'];
            for (final k in keys) {
              if (map.containsKey(k) && map[k] != null && map[k].toString() == id.toString()) {
                found = map;
                break;
              }
            }
            if (found != null) break;
            if (map['id']?.toString() == id.toString()) {
              found = map;
              break;
            }
          }
        }

        if (found != null) {
          if (!mounted) return;
          setState(() {
            _product = found;
            _loading = false;
          });
        } else {
          if (!mounted) return;
          setState(() {
            _error = 'Produk tidak ditemukan (id: $id)';
            _loading = false;
          });
        }
      } else {
        if (!mounted) return;
        setState(() {
          _error = res['message']?.toString() ?? 'Gagal mengambil produk';
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Exception saat ambil produk: $e';
        _loading = false;
      });
    }
  }

  String _firstImageUrl(Map<String, dynamic> p) {
    try {
      final images = p['images'];
      if (images is List && images.isNotEmpty) {
        final first = images[0];
        if (first is String) return first;
        if (first is Map && (first['url'] != null || first['path'] != null)) return (first['url'] ?? first['path']).toString();
      }
    } catch (_) {}
    return '';
  }

  List<String> _imagesList(Map<String, dynamic> p) {
    try {
      final images = p['images'];
      if (images is List && images.isNotEmpty) {
        final out = images.map((e) {
          if (e is String) return e;
          if (e is Map && (e['url'] != null || e['path'] != null)) return (e['url'] ?? e['path']).toString();
          return e.toString();
        }).where((s) => s != null && s.toString().isNotEmpty).map((e) => e.toString()).toList();
        if (out.isNotEmpty) return out;
      }
    } catch (_) {}
    final f = _firstImageUrl(p);
    return f.isNotEmpty ? [f] : [];
  }

  bool _isStoreProduct(Map<String, dynamic> p) {
    try {
      if (p.containsKey('_source') && p['_source'] == 'store') return true;
      if (p.containsKey('id_toko') || p.containsKey('id_toko_produk')) return true;
      if (p.containsKey('toko') && p['toko'] != null) return true;
    } catch (_) {}
    return false;
  }

  String _storeName(dynamic toko) {
    try {
      if (toko == null) return '-';
      if (toko is String) return toko;
      if (toko is Map) return (toko['nama_toko'] ?? toko['nama'] ?? toko['name'] ?? '-').toString();
    } catch (_) {}
    return '-';
  }

  /// Cari nomor WA:
  /// 1) cek langsung product['toko']['kontak'] atau ['kontak_toko']
  /// 2) cek fields product seperti 'kontak' / 'phone' (kadang ada)
  /// 3) jika ada id_toko -> panggil api.getStoreById(id)
  Future<String?> _getWhatsappNumber(Map<String, dynamic> p) async {
    try {
      // 1. langsung di object toko
      final tokoObj = p['toko'];
      if (tokoObj != null && tokoObj is Map) {
        final v1 = tokoObj['kontak'] ?? tokoObj['kontak_toko'] ?? tokoObj['phone'] ?? tokoObj['no_hp'];
        if (v1 != null && v1.toString().trim().isNotEmpty) return _normalizePhone(v1.toString());
      }

      // 2. beberapa API menaruh di root product
      final rootCandidates = [p['kontak'], p['kontak_toko'], p['phone'], p['no_hp'], p['telp']];
      for (final c in rootCandidates) {
        if (c != null && c.toString().trim().isNotEmpty) return _normalizePhone(c.toString());
      }

      // 3. fallback: jika ada id_toko / id_store ambil detail toko dari API
      final tokoId = p['id_toko'] ?? p['id_toko_produk'] ?? p['id_store'] ?? p['store_id'] ?? p['toko_id'];
      if (tokoId != null) {
        final res = await api.getStoreById(tokoId);
        if (res['success'] == true && res['data'] != null) {
          final data = res['data'];
          if (data is Map) {
            final v2 = data['kontak'] ?? data['kontak_toko'] ?? data['phone'] ?? data['no_hp'];
            if (v2 != null && v2.toString().trim().isNotEmpty) return _normalizePhone(v2.toString());
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// remove non-digit and ensure leading country code if needed
  /// - jika nomor dimulai 0 -> ganti 0 -> country code '62' (Indonesia)
  /// - jika sudah diawali +62 atau 62 -> biarkan (hilangkan +)
  String _normalizePhone(String raw) {
    var s = raw.trim();
    // remove spaces and non-digit except plus
    s = s.replaceAll(RegExp(r'[^\d\+]'), '');
    // if starts with + -> remove +
    if (s.startsWith('+')) s = s.substring(1);
    // if starts with 0 -> replace with 62
    if (s.startsWith('0')) s = '62' + s.substring(1);
    return s;
  }

  Future<void> _openWhatsappForOrder(Map<String, dynamic> p) async {
    final nama = (p['nama_produk'] ?? p['name'] ?? p['title'] ?? '').toString();
    final harga = (p['harga'] ?? p['price'] ?? '').toString();
    final tokoName = p['toko'] != null && p['toko'] is Map ? (p['toko']['nama'] ?? p['toko']['nama_toko'])?.toString() ?? '' : '';
    final nomor = await _getWhatsappNumber(p);

    if (nomor == null || nomor.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nomor WhatsApp penjual tidak tersedia')));
      return;
    }

    final pesan = Uri.encodeComponent("Halo, saya ingin membeli produk *$nama*${harga.isNotEmpty ? ' (Rp $harga)' : ''}${tokoName.isNotEmpty ? ' dari $tokoName' : ''}. Apakah masih tersedia?");
    final url = Uri.parse('https://wa.me/$nomor?text=$pesan');

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak dapat membuka WhatsApp')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal membuka WhatsApp: $e')));
    }
  }

  Future<void> _onEditPressed() async {
    if (_product == null) return;
    final res = await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditProductPage(product: _product!)));
    if (res == true) {
      final id = _product?['id'] ?? _product?['id_produk'];
      if (id != null) await _loadProductById(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Produk'),
        actions: [
          if (_product != null && _isStoreProduct(_product!))
            IconButton(onPressed: _onEditPressed, icon: const Icon(Icons.edit)),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: _product != null
          ? FloatingActionButton.extended(
              onPressed: () => _openWhatsappForOrder(_product!),
              icon: const Icon(Icons.whatshot),
              label: const Text('Order via WhatsApp'),
              backgroundColor: Colors.green,
            )
          : null,
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!, style: const TextStyle(color: Colors.red)));
    if (_product == null) return const Center(child: Text('Produk tidak dipilih'));

    final p = _product!;
    final images = _imagesList(p);
    final nama = (p['nama_produk'] ?? p['name'] ?? p['title'] ?? 'Produk').toString();
    final harga = (p['harga'] ?? p['price'] ?? '').toString();
    final stok = (p['stok'] ?? p['stock'] ?? '').toString();
    final deskripsi = (p['deskripsi'] ?? p['description'] ?? '').toString();
    final kategori = (p['nama_kategori'] ?? p['kategori'] ?? p['category'] ?? p['id_kategori'] ?? '').toString();
    final toko = p['toko'] ?? p['store'] ?? null;

    return ListView(
      children: [
        SizedBox(
          height: 300,
          child: images.isNotEmpty
              ? Stack(
                  children: [
                    PageView.builder(
                      controller: _pageController,
                      onPageChanged: (i) => setState(() => _pageIndex = i),
                      itemCount: images.length,
                      itemBuilder: (context, idx) {
                        final url = images[idx];
                        return Container(
                          color: Colors.grey[100],
                          child: Image.network(
                            url,
                            fit: BoxFit.cover,
                            loadingBuilder: (c, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return const Center(child: CircularProgressIndicator());
                            },
                            errorBuilder: (c, e, s) => const Center(child: Icon(Icons.broken_image, size: 72, color: Colors.black26)),
                          ),
                        );
                      },
                    ),
                    Positioned(
                      bottom: 8,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(images.length, (i) {
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: _pageIndex == i ? 10 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _pageIndex == i ? Colors.white : Colors.white54,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                )
              : Container(
                  height: 220,
                  color: Colors.grey[100],
                  child: const Center(child: Icon(Icons.image_not_supported, size: 80, color: Colors.black26)),
                ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nama, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(harga.isNotEmpty ? 'Rp $harga' : '-', style: const TextStyle(fontSize: 18, color: Colors.green)),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.storefront_outlined, size: 16, color: Colors.black54),
              const SizedBox(width: 6),
              Expanded(child: Text(toko != null ? _storeName(toko) : 'Toko: -', style: const TextStyle(color: Colors.black54))),
              const SizedBox(width: 8),
              const Icon(Icons.category_outlined, size: 16, color: Colors.black54),
              const SizedBox(width: 6),
              Text(kategori.isNotEmpty ? kategori : '-', style: const TextStyle(color: Colors.black54)),
            ]),
            const SizedBox(height: 12),
            Text('Stok: ${stok.isNotEmpty ? stok : "-"}', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 6),
            const Text('Deskripsi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(deskripsi.isNotEmpty ? deskripsi : '-', style: const TextStyle(color: Colors.black87)),
            const SizedBox(height: 18),

            // Actions: order WA + buy (dummy)
            Row(children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.whatshot),
                  label: const Text('Order via WhatsApp'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  onPressed: () async {
                    await _openWhatsappForOrder(p);
                  },
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                icon: const Icon(Icons.payment),
                label: const Text('Beli'),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Proses pembelian (dummy)')));
                },
              ),
            ]),
            const SizedBox(height: 18),

            OutlinedButton(
              onPressed: () async {
                final id = _product?['id'] ?? _product?['id_produk'];
                if (id != null) {
                  await _loadProductById(id);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reloaded')));
                }
              },
              child: const Text('Reload (debug)'),
            ),

            const SizedBox(height: 24),
          ]),
        ),
      ],
    );
  }
}
