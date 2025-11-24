// lib/pages/editproductpage.dart
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io' as io show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:apiflutter/services/api_service.dart';

class EditProductPage extends StatefulWidget {
  // Jika product != null => edit mode; product harus berupa Map<String, dynamic>
  final Map<String, dynamic>? product;
  final dynamic tokoId; // optional toko id (jika ingin override)

  const EditProductPage({super.key, this.product, this.tokoId});

  @override
  State<EditProductPage> createState() => _EditProductPageState();
}

class _EditProductPageState extends State<EditProductPage> {
  final _formKey = GlobalKey<FormState>();
  final ApiService api = ApiService();

  final TextEditingController _namaCtrl = TextEditingController();
  final TextEditingController _kategoriCtrl = TextEditingController();
  final TextEditingController _hargaCtrl = TextEditingController();
  final TextEditingController _stokCtrl = TextEditingController();
  final TextEditingController _deskripsiCtrl = TextEditingController();

  bool _saving = false;
  Uint8List? _pickedImageBytes; // web or bytes
  String? _pickedImageFilename; // filename for web
  io.File? _pickedImageFile; // mobile file path

  bool get isEdit => widget.product != null;
  dynamic productId;

  @override
  void initState() {
    super.initState();
    if (isEdit) {
      final p = Map<String, dynamic>.from(widget.product!);
      // prefills (keys coba beberapa kemungkinan)
      _namaCtrl.text = p['nama_produk']?.toString() ?? p['name']?.toString() ?? '';
      _kategoriCtrl.text = (p['id_kategori'] ?? p['kategori'] ?? '').toString();
      _hargaCtrl.text = p['harga']?.toString() ?? p['price']?.toString() ?? '';
      _stokCtrl.text = p['stok']?.toString() ?? p['stock']?.toString() ?? '';
      _deskripsiCtrl.text = p['deskripsi']?.toString() ?? p['description']?.toString() ?? '';

      // try extract id field
      productId = _extractProductId(p);
    }
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _kategoriCtrl.dispose();
    _hargaCtrl.dispose();
    _stokCtrl.dispose();
    _deskripsiCtrl.dispose();
    super.dispose();
  }

  static String? _extractProductId(Map<String, dynamic> p) {
    final keys = ['id', 'id_produk', 'product_id', 'id_product'];
    for (final k in keys) {
      if (p.containsKey(k) && p[k] != null) return p[k].toString();
    }
    // sometimes server returns 'data' inside 'data'
    if (p.containsKey('data') && p['data'] is Map) {
      return _extractProductId(Map<String, dynamic>.from(p['data']));
    }
    return null;
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    try {
      final XFile? file = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
      if (file == null) return;

      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        setState(() {
          _pickedImageBytes = bytes;
          _pickedImageFilename = file.name;
          _pickedImageFile = null;
        });
      } else {
        setState(() {
          _pickedImageFile = io.File(file.path);
          _pickedImageBytes = null;
          _pickedImageFilename = null;
        });
      }
    } catch (e) {
      // ignore or show message
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memilih gambar: $e')));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    final nama = _namaCtrl.text.trim();
    final idKategori = _kategoriCtrl.text.trim();
    final harga = _hargaCtrl.text.trim();
    final stok = _stokCtrl.text.trim();
    final deskripsi = _deskripsiCtrl.text.trim();
    final tokoId = widget.tokoId?.toString();

    try {
      Map<String, dynamic> res;
      if (isEdit && productId != null) {
        // update
        res = await api.updateProduct(
          id: productId,
          namaProduk: nama,
          idKategori: idKategori,
          harga: harga,
          stok: stok,
          deskripsi: deskripsi,
          idToko: tokoId,
        );
      } else {
        // create
        res = await api.createProduct(
          namaProduk: nama,
          idKategori: idKategori,
          harga: harga,
          stok: stok,
          deskripsi: deskripsi,
          idToko: tokoId,
        );
      }

      if (res['success'] == true) {
        // attempt to find product id from response so we can upload image
        dynamic returned = res['data'] ?? res;
        String? newId;
        if (returned is Map) {
          // sometimes API returns nested 'data' or 'product'
          if (returned['data'] is Map && (returned['data']['id'] != null)) {
            newId = returned['data']['id'].toString();
          } else if (returned['id'] != null) {
            newId = returned['id'].toString();
          } else if (returned['data'] is List && returned['data'].isNotEmpty && returned['data'][0]['id'] != null) {
            newId = returned['data'][0]['id'].toString();
          } else if (returned['product'] is Map && returned['product']['id'] != null) {
            newId = returned['product']['id'].toString();
          }
        }
        // fallback to existing productId if editing
        newId ??= productId?.toString();

        // upload image if selected and we have an id
        if (( _pickedImageBytes != null || _pickedImageFile != null) && newId != null) {
          // prepare bytes for web or path for mobile
          if (_pickedImageBytes != null) {
            final uploadRes = await api.uploadProductImage(
              productId: newId,
              imageBytes: _pickedImageBytes,
              imageFilename: _pickedImageFilename ?? 'upload.jpg',
            );
            if (uploadRes['success'] == true) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gambar berhasil diupload')));
            } else {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload gambar gagal: ${uploadRes['message'] ?? ''}')));
            }
          } else if (_pickedImageFile != null) {
            final uploadRes = await api.uploadProductImage(
              productId: newId,
              imagePath: _pickedImageFile!.path,
            );
            if (uploadRes['success'] == true) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gambar berhasil diupload')));
            } else {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload gambar gagal: ${uploadRes['message'] ?? ''}')));
            }
          }
        }

        // success
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message']?.toString() ?? 'Sukses')));
        if (mounted) Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: ${res['message'] ?? 'Unknown'}')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Exception: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildPreviewImage() {
    if (_pickedImageBytes != null) {
      return Image.memory(_pickedImageBytes!, width: 96, height: 96, fit: BoxFit.cover);
    }
    if (_pickedImageFile != null) {
      return Image.file(_pickedImageFile!, width: 96, height: 96, fit: BoxFit.cover);
    }
    // show image from product if editing and product has image url
    if (isEdit) {
      final src = widget.product;
      if (src != null) {
        // try several image keys
        final possible = src['images'] ?? src['image'] ?? src['gambar'] ?? src['photos'] ?? src['foto'];
        if (possible is String && possible.isNotEmpty) {
          return Image.network(possible, width: 96, height: 96, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image, size: 48));
        }
        if (possible is List && possible.isNotEmpty) {
          final first = possible[0];
          if (first is String) return Image.network(first, width: 96, height: 96, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image, size: 48));
          if (first is Map && (first['url'] != null || first['path'] != null)) {
            final url = (first['url'] ?? first['path']).toString();
            return Image.network(url, width: 96, height: 96, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image, size: 48));
          }
        }
      }
    }
    return const Icon(Icons.image_not_supported, size: 48, color: Colors.black26);
  }

  @override
  Widget build(BuildContext context) {
    final title = isEdit ? 'Edit Produk' : 'Tambah Produk';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            onPressed: _saving ? null : _save,
            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.save),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // image picker + preview
              Row(
                children: [
                  Container(width: 96, height: 96, decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: Colors.grey[100]), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _buildPreviewImage())),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.image_outlined),
                          label: const Text('Pilih Gambar'),
                        ),
                        const SizedBox(height: 8),
                        const Text('Format: JPG/PNG. Opsional.'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _namaCtrl,
                decoration: const InputDecoration(labelText: 'Nama Produk'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _kategoriCtrl,
                decoration: const InputDecoration(labelText: 'ID Kategori'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Kategori wajib diisi' : null,
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _hargaCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Harga wajib diisi' : null,
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _stokCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stok'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Stok wajib diisi' : null,
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _deskripsiCtrl,
                decoration: const InputDecoration(labelText: 'Deskripsi'),
                maxLines: 4,
                minLines: 2,
              ),

              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.save),
                  label: Text(_saving ? 'Menyimpan...' : (isEdit ? 'Simpan Perubahan' : 'Buat Produk')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
