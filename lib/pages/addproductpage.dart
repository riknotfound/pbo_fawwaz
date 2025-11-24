// lib/pages/add_product_page.dart
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';

class AddProductPage extends StatefulWidget {
  final dynamic tokoId; // optional, bisa dipakai untuk kirim id_toko
  const AddProductPage({this.tokoId, super.key});

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  final _formKey = GlobalKey<FormState>();
  final namaCtrl = TextEditingController();
  String? selectedKategoriId;
  final hargaCtrl = TextEditingController();
  final stokCtrl = TextEditingController(text: '1');
  final deskCtrl = TextEditingController();

  // image
  File? imageFile;
  Uint8List? imageBytes;
  String? imageName;
  final ImagePicker _picker = ImagePicker();

  bool loading = false;
  String? errorMsg;

  List<Map<String, dynamic>> categories = [];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final res = await ApiService().getCategories();
    if (res['success'] == true && res['data'] != null) {
      final raw = res['data'];
      List<Map<String, dynamic>> list = [];
      if (raw is List) {
        for (var e in raw) {
          try {
            list.add(Map<String, dynamic>.from(e));
          } catch (_) {}
        }
      }
      setState(() {
        categories = list;
        if (categories.isNotEmpty) {
          // pilih kategori pertama kalau belum ada pilihan
          selectedKategoriId = categories.first['id_kategori']?.toString() ??
              categories.first['id']?.toString();
        }
      });
    } else {
      // jika gagal, biarkan pengguna mengisi manual (tetap ada fallback)
      // tampilkan pesan optional (tidak mem-block)
      // setState(() => errorMsg = res['message']?.toString());
    }
  }

  Future<void> pickImage() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;
    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      setState(() {
        imageBytes = bytes;
        imageName = picked.name;
        imageFile = null;
      });
    } else {
      setState(() {
        imageFile = File(picked.path);
        imageBytes = null;
        imageName = picked.name;
      });
    }
  }

  Future<void> submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (selectedKategoriId == null) {
      setState(() => errorMsg = 'Pilih kategori produk');
      return;
    }

    setState(() {
      loading = true;
      errorMsg = null;
    });

    try {
      final api = ApiService();
      final res = await api.createProduct(
        namaProduk: namaCtrl.text.trim(),
        idKategori: selectedKategoriId!.toString(),
        harga: hargaCtrl.text.trim(),
        stok: stokCtrl.text.trim(),
        deskripsi: deskCtrl.text.trim(),
        idToko: widget.tokoId?.toString(),
      );

      if (res['success'] == true) {
        // try to extract product id from response
        dynamic productId;
        final data = res['data'];
        if (data is Map) {
          productId = data['id'] ?? data['id_produk'] ?? data['product_id'] ?? data['idProduct'];
          if (productId == null && data['product'] is Map) {
            productId = data['product']['id'] ?? data['product']['id_produk'];
          }
        }
        if (productId == null && res['data'] is Map) {
          final d = Map<String, dynamic>.from(res['data']);
          productId = d['id'] ?? d['id_produk'];
        }

        // jika productId tersedia dan ada gambar -> upload
        if (productId != null && (imageFile != null || imageBytes != null)) {
          final up = await api.uploadProductImage(
            productId: productId,
            imagePath: imageFile?.path,
            imageBytes: imageBytes,
            imageFilename: imageName,
          );

          if (up['success'] == true) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Produk dan gambar berhasil ditambahkan')));
            Navigator.pop(context, true);
            return;
          } else {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Produk dibuat tapi gambar gagal: ${up['message'] ?? ''}')));
            Navigator.pop(context, true);
            return;
          }
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Produk berhasil dibuat')));
        Navigator.pop(context, true);
        return;
      } else {
        setState(() => errorMsg = res['message']?.toString() ?? 'Gagal membuat produk');
      }
    } catch (e) {
      setState(() => errorMsg = 'Exception: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    namaCtrl.dispose();
    hargaCtrl.dispose();
    stokCtrl.dispose();
    deskCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget preview;
    if (kIsWeb) {
      preview = imageBytes != null
          ? Image.memory(imageBytes!, width: double.infinity, height: 150, fit: BoxFit.cover)
          : const Center(child: Text('Tap untuk upload gambar (web)'));
    } else {
      preview = imageFile != null
          ? Image.file(imageFile!, width: double.infinity, height: 150, fit: BoxFit.cover)
          : const Center(child: Text('Tap untuk upload gambar'));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Produk')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              if (errorMsg != null) Text(errorMsg!, style: const TextStyle(color: Colors.red)),
              TextFormField(controller: namaCtrl, decoration: const InputDecoration(labelText: 'Nama Produk'), validator: (v) => v == null || v.isEmpty ? 'Wajib diisi' : null),
              const SizedBox(height: 8),

              // KATEGORI: dropdown jika data kategori tersedia, fallback ke TextField
              categories.isNotEmpty
                  ? DropdownButtonFormField<String>(
                      value: selectedKategoriId,
                      decoration: const InputDecoration(labelText: 'Kategori'),
                      items: categories.map((c) {
                        final id = c['id_kategori']?.toString() ?? c['id']?.toString() ?? '';
                        final name = c['nama_kategori'] ?? c['nama'] ?? c['nama_kategori'] ?? id;
                        return DropdownMenuItem(value: id, child: Text(name.toString()));
                      }).toList(),
                      onChanged: (v) => setState(() => selectedKategoriId = v),
                      validator: (v) => v == null || v.isEmpty ? 'Pilih kategori' : null,
                    )
                  : TextFormField(controller: TextEditingController(text: '1'), decoration: const InputDecoration(labelText: 'ID Kategori (fallback)'), validator: (v) => v == null || v.isEmpty ? 'Wajib diisi' : null),

              const SizedBox(height: 8),
              TextFormField(controller: hargaCtrl, decoration: const InputDecoration(labelText: 'Harga'), keyboardType: TextInputType.number, validator: (v) => v == null || v.isEmpty ? 'Wajib diisi' : null),
              TextFormField(controller: stokCtrl, decoration: const InputDecoration(labelText: 'Stok'), keyboardType: TextInputType.number, validator: (v) => v == null || v.isEmpty ? 'Wajib diisi' : null),
              TextFormField(controller: deskCtrl, decoration: const InputDecoration(labelText: 'Deskripsi'), maxLines: 3),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: pickImage,
                child: Container(width: double.infinity, height: 150, color: Colors.grey[200], child: preview),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: loading ? null : submit,
                child: loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Tambah Produk'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
