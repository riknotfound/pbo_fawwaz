// lib/pages/daftar_toko_page.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';

class DaftarTokoPage extends StatefulWidget {
  const DaftarTokoPage({super.key});
  @override
  State<DaftarTokoPage> createState() => _DaftarTokoPageState();
}

class _DaftarTokoPageState extends State<DaftarTokoPage> {
  final _formKey = GlobalKey<FormState>();
  final namaCtrl = TextEditingController();
  final deskCtrl = TextEditingController();
  final kontakCtrl = TextEditingController();
  final alamatCtrl = TextEditingController();

  // For mobile:
  File? imageFile;
  // For web:
  Uint8List? imageBytes;
  String? imageName;

  bool loading = false;
  String? errorMsg;

  final ImagePicker _picker = ImagePicker();

  Future<void> pickImage() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;

    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      setState(() {
        imageBytes = bytes;
        imageName = picked.name; // may be helpful for upload filename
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

    if (imageFile == null && imageBytes == null) {
      setState(() => errorMsg = "Gambar toko wajib diupload");
      return;
    }

    setState(() {
      loading = true;
      errorMsg = null;
    });

    final api = ApiService();

    final result = await api.createStore(
      namaToko: namaCtrl.text.trim(),
      deskripsi: deskCtrl.text.trim(),
      kontakToko: kontakCtrl.text.trim(),
      alamat: alamatCtrl.text.trim(),
      // pass either path (mobile) or bytes (web)
      imagePath: imageFile?.path,
      imageBytes: imageBytes,
      imageFilename: imageName,
    );

    setState(() => loading = false);

    if (!mounted) return;

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Toko berhasil dibuat")));
      Navigator.pop(context);
    } else {
      setState(() => errorMsg = result['message']?.toString() ?? 'Gagal');
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget preview;
    if (kIsWeb) {
      preview = imageBytes != null
          ? Image.memory(imageBytes!, width: double.infinity, height: 150, fit: BoxFit.cover)
          : const Center(child: Text("Tap untuk upload gambar (web)"));
    } else {
      preview = imageFile != null
          ? Image.file(imageFile!, width: double.infinity, height: 150, fit: BoxFit.cover)
          : const Center(child: Text("Tap untuk upload gambar"));
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Buat Toko Baru")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(children: [
            if (errorMsg != null) Text(errorMsg!, style: const TextStyle(color: Colors.red)),
            TextFormField(controller: namaCtrl, decoration: const InputDecoration(labelText: "Nama Toko"), validator: (v) => v == null || v.isEmpty ? "Wajib diisi" : null),
            TextFormField(controller: deskCtrl, decoration: const InputDecoration(labelText: "Deskripsi"), maxLines: 2, validator: (v) => v == null || v.isEmpty ? "Wajib diisi" : null),
            TextFormField(controller: kontakCtrl, decoration: const InputDecoration(labelText: "Kontak"), validator: (v) => v == null || v.isEmpty ? "Wajib diisi" : null),
            TextFormField(controller: alamatCtrl, decoration: const InputDecoration(labelText: "Alamat"), maxLines: 2, validator: (v) => v == null || v.isEmpty ? "Wajib diisi" : null),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: pickImage,
              child: Container(
                width: double.infinity,
                height: 150,
                color: Colors.grey[200],
                child: preview,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: loading ? null : submit,
              child: loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Daftarkan Toko"),
            ),
          ]),
        ),
      ),
    );
  }
}
