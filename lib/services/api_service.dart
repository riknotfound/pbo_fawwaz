import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http_parser/http_parser.dart';

class ApiService{
  final String baseUrl = "https://learncode.biz.id/api";

  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/login');
    final headers = {'Content-Type': 'application/json'};
    final body = jsonEncode({'username': username, 'password': password});

    try {
      final res = await http.post(uri, headers: headers, body: body);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final Map<String, dynamic> bodyJson = jsonDecode(res.body);
        final token = bodyJson['token']?.toString();
        final data = bodyJson['data'] != null ? Map<String, dynamic>.from(bodyJson['data']) : null;

        // save token & user data to prefs (optional)
        if (token != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', token);
        }
        if (data != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('user_data', jsonEncode(data));
        }

        return {
          'success': true,
          'message': bodyJson['message'] ?? 'Login berhasil',
          'token': token,
          'data': data,
        };
      }

      // handle client errors
      if (res.statusCode == 400 || res.statusCode == 401) {
        try {
          final Map<String, dynamic> bodyJson = jsonDecode(res.body);
          final msg = bodyJson['message'] ?? bodyJson['error'] ?? res.body;
          return {'success': false, 'message': msg, 'status': res.statusCode};
        } catch (_) {
          return {'success': false, 'message': 'Login gagal (${res.statusCode})', 'status': res.statusCode};
        }
      }

      // other statuses
      if (res.statusCode == 405) {
        return {'success': false, 'message': 'Method not allowed (405). Pastikan pakai POST.', 'status': 405};
      }

      return {'success': false, 'message': 'Server error (${res.statusCode})', 'status': res.statusCode};
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  /// Simpan token ke SharedPreferences
  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
  }

  /// Ambil token
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  /// Hapus token (logout)
  static Future<void> removeToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_data');
  }

  Future<Map<String, dynamic>> register({
    required String nama,
    required String kontak,
    required String username,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/register');
    final headers = {'Content-Type': 'application/json'};

    final bodyMap = {
      'nama': nama,
      'kontak': kontak,
      'username': username,
      'password': password,
    };

    try {
      final res = await http.post(uri, headers: headers, body: jsonEncode(bodyMap));

      if (res.statusCode == 200 || res.statusCode == 201) {
        final Map<String, dynamic> body = jsonDecode(res.body);
        final token = body['token']?.toString();
        final data = body['data'] != null ? Map<String, dynamic>.from(body['data']) : null;

        // save token & user data
        if (token != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', token);
        }
        if (data != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('user_data', jsonEncode(data));
        }

        return {
          'success': true,
          'message': body['message'] ?? 'Register berhasil',
          'token': token,
          'data': data,
        };
      }

      // handle validation / client errors
      if (res.statusCode == 400 || res.statusCode == 422) {
        try {
          final Map<String, dynamic> body = jsonDecode(res.body);
          // some APIs return errors in different shapes (errors / message)
          final message = body['message'] ?? body['error'] ?? body['errors'] ?? res.body;
          return {'success': false, 'message': message};
        } catch (e) {
          return {'success': false, 'message': 'Register gagal (${res.statusCode})'};
        }
      }

      // other statuses
      return {'success': false, 'message': 'Server error (${res.statusCode})'};

    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  Future<Map<String, dynamic>> getProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      final headers = <String, String>{
        'Content-Type': 'application/json',
      };

      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      int page = 1;
      int lastPage = 1;

      List<Map<String, dynamic>> allProducts = [];

      do {
        final url = Uri.parse('$baseUrl/products?page=$page');
        final res = await http.get(url, headers: headers);

        if (res.statusCode != 200 && res.statusCode != 201) {
          try {
            final body = jsonDecode(res.body);
            final msg = body['message'] ?? body['error'] ?? res.body;
            return {
              'success': false,
              'message': msg,
              'status': res.statusCode
            };
          } catch (e) {
            return {
              'success': false,
              'message': 'Gagal mengambil produk (status ${res.statusCode})',
              'status': res.statusCode
            };
          }
        }

        final decoded = jsonDecode(res.body);

        // Banyak API mengemas list di decoded['data'] — tapi kadang langsung decoded
        final dynamic maybeData = decoded is Map ? (decoded['data'] ?? decoded) : decoded;

        List dataList = [];
        if (maybeData is List) {
          dataList = maybeData;
        } else if (maybeData is Map) {
          // Jika API mengembalikan object (misal { data: {...} }), wrap jadi list
          dataList = [maybeData];
        } else {
          dataList = [];
        }

        allProducts.addAll(
          dataList.map((e) {
            if (e is Map) return Map<String, dynamic>.from(e);
            // jika e adalah primitive / string, pakai fallback
            return {'value': e};
          }).toList(),
        );

        // Ambil pagination jika ada
        if (decoded is Map && decoded['pagination'] != null) {
          lastPage = int.tryParse(decoded['pagination']['last_page'].toString()) ?? lastPage;
        }

        page++;
      } while (page <= lastPage);

      return {
        'success': true,
        'products': allProducts,
        'total': allProducts.length,
      };
    } catch (e) {
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }


  // Daftar toko
  Future<Map<String, dynamic>> createStore({
    required String namaToko,
    required String deskripsi,
    required String kontakToko,
    required String alamat,
    String? imagePath, // untuk mobile (File path)
    Uint8List? imageBytes, // untuk web
    String? imageFilename, // optional, nama file untuk web
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Harus login terlebih dahulu'};
      }

      final uri = Uri.parse('$baseUrl/stores/save'); // sesuai Postman kamu
      final req = http.MultipartRequest('POST', uri);
      req.headers['Authorization'] = 'Bearer $token';

      req.fields['nama_toko'] = namaToko;
      req.fields['deskripsi'] = deskripsi;
      req.fields['kontak_toko'] = kontakToko;
      req.fields['alamat'] = alamat;

      // attach file: mobile (path) OR web (bytes)
      if (imageBytes != null) {
        final name = imageFilename ?? 'upload.jpg';
        final mimeType = lookupMimeType(name, headerBytes: imageBytes) ?? 'image/jpeg';
        final split = mimeType.split('/');
        final multipartFile = http.MultipartFile.fromBytes(
          'gambar',
          imageBytes,
          filename: name,
          contentType: MediaType(split[0], split[1]),
        );
        req.files.add(multipartFile);
      } else if (imagePath != null && imagePath.isNotEmpty) {
        final multipartFile = await http.MultipartFile.fromPath('gambar', imagePath);
        req.files.add(multipartFile);
      }

      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {'success': true, 'message': decoded?['message'] ?? 'Toko dibuat'};
      }

      // kalau error kembalikan body (string) atau parse json
      try {
        final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {'success': false, 'message': decoded?['message'] ?? res.body, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': res.body, 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  // ----------------------------
  // NEW: ambil profile dan simpan ke shared prefs
  // ----------------------------
  Future<Map<String, dynamic>> getProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Tidak ada token'};
      }

      final uri = Uri.parse('$baseUrl/profile');
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final res = await http.get(uri, headers: headers);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final body = jsonDecode(res.body);
        final data = body['data'] != null ? Map<String, dynamic>.from(body['data']) : Map<String, dynamic>.from(body);
        // simpan user_data ke prefs
        await prefs.setString('user_data', jsonEncode(data));
        return {'success': true, 'data': data};
      }

      // handle errors
      if (res.statusCode == 401) {
        // token invalid -> hapus token
        await prefs.remove('auth_token');
      }

      try {
        final body = jsonDecode(res.body);
        final msg = body['message'] ?? body['error'] ?? res.body;
        return {'success': false, 'message': msg, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': 'Gagal mengambil profile (status ${res.statusCode})', 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  // Ambil  toko milik user (GET /stores)
  Future<Map<String, dynamic>> getMyStore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      print('getMyStore: token=$token'); // debug

      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Tidak ada token'};
      }

      final uri = Uri.parse('$baseUrl/stores');
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final res = await http.get(uri, headers: headers);

      print('getMyStore: status=${res.statusCode}');
      print('getMyStore: body=${res.body}');

      if (res.statusCode == 200 || res.statusCode == 201) {
        final body = res.body.isNotEmpty ? jsonDecode(res.body) : null;

        // Normalisasi: body may be { data: [...] } or directly [...]
        dynamic data = body;
        if (body is Map) data = body['data'] ?? body;

        // If data is Map but actually single store, keep it
        if (data is List) {
          return {'success': true, 'data': data};
        } else if (data is Map) {
          return {'success': true, 'data': data};
        } else {
          // nothing useful, return empty list
          return {'success': true, 'data': []};
        }
      }

      if (res.statusCode == 401) {
        // token invalid -> hapus token (optional)
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('auth_token');
      }

      try {
        final body = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        final msg = body != null ? (body['message'] ?? body['error'] ?? res.body) : res.body;
        return {'success': false, 'message': msg, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': 'Gagal mengambil toko (status ${res.statusCode})', 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }


  // Dapatkan toko
  Future<Map<String, dynamic>> getStoreById(dynamic id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Tidak ada token'};
      }

      final uri = Uri.parse('$baseUrl/stores/$id');
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final res = await http.get(uri, headers: headers);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final body = jsonDecode(res.body);
        final data = body['data'] ?? body;
        return {'success': true, 'data': data};
      }

      if (res.statusCode == 401) {
        await prefs.remove('auth_token');
      }

      try {
        final body = jsonDecode(res.body);
        final msg = body['message'] ?? body['error'] ?? res.body;
        return {'success': false, 'message': msg, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': 'Gagal mengambil toko (status ${res.statusCode})', 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  /// Hapus toko berdasarkan id
  Future<Map<String, dynamic>> deleteStore(dynamic id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Tidak ada token'};
      }

      final uri = Uri.parse('$baseUrl/stores/$id');
      final res = await http.delete(uri, headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      });

      if (res.statusCode == 200 || res.statusCode == 204) {
        // hapus cache store lokal jika ada
        await prefs.remove('my_store');
        return {'success': true, 'message': 'Toko berhasil dihapus'};
      }

      try {
        final body = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        final msg = body != null ? (body['message'] ?? body['error'] ?? res.body) : res.body;
        return {'success': false, 'message': msg, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': 'Gagal menghapus toko (status ${res.statusCode})', 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  /// Update toko — gunakan multipart karena kemungkinan mengirim gambar
  /// NOTE: pastikan endpoint ini sesuai di servermu. Saya gunakan '/stores/update/{id}'.
  Future<Map<String, dynamic>> updateStore({
    required dynamic id,
    required String namaToko,
    required String deskripsi,
    required String kontakToko,
    required String alamat,
    String? imagePath, // mobile
    Uint8List? imageBytes, // web
    String? imageFilename,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Harus login terlebih dahulu'};
      }

      // SERVER KAMU PAKAI stores/save UNTUK UPDATE
      final uri = Uri.parse('$baseUrl/stores/save');
      final req = http.MultipartRequest('POST', uri);
      req.headers['Authorization'] = 'Bearer $token';

      // WAJIB: untuk update harus kirim ID di fields
      req.fields['id'] = id.toString();

      req.fields['nama_toko'] = namaToko;
      req.fields['deskripsi'] = deskripsi;
      req.fields['kontak_toko'] = kontakToko;
      req.fields['alamat'] = alamat;

      // upload Gambar
      if (imageBytes != null) {
        final name = imageFilename ?? 'upload.jpg';
        final mimeType =
            lookupMimeType(name, headerBytes: imageBytes) ?? 'image/jpeg';
        final split = mimeType.split('/');

        final multipartFile = http.MultipartFile.fromBytes(
          'gambar',
          imageBytes,
          filename: name,
          contentType: MediaType(split[0], split[1]),
        );
        req.files.add(multipartFile);
      } else if (imagePath != null && imagePath.isNotEmpty) {
        final multipartFile =
            await http.MultipartFile.fromPath('gambar', imagePath);
        req.files.add(multipartFile);
      }

      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);

      // sukses
      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded =
            res.body.isNotEmpty ? jsonDecode(res.body) : {'message': 'Berhasil'};
        if (decoded['data'] != null) {
          await prefs.setString('my_store', jsonEncode(decoded['data']));
        }
        return {
          'success': true,
          'message': decoded['message'] ?? 'Toko berhasil diperbarui',
          'data': decoded['data'],
        };
      }

      // error
      try {
        final decoded =
            res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {
          'success': false,
          'message': decoded?['message'] ?? res.body,
          'status': res.statusCode
        };
      } catch (e) {
        return {
          'success': false,
          'message': res.body,
          'status': res.statusCode
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  //Create product
  Future<Map<String, dynamic>> createProduct({
    required String namaProduk,
    required String idKategori, // server sering menerima string
    required String harga,
    required String stok,
    required String deskripsi,
    String? idToko, // optional; biasanya determined by token
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Harus login terlebih dahulu'};
      }

      final uri = Uri.parse('$baseUrl/products/save');
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final body = jsonEncode({
        'nama_produk': namaProduk,
        'id_kategori': idKategori,
        'harga': harga,
        'stok': stok,
        'deskripsi': deskripsi,
        if (idToko != null) 'id_toko': idToko,
      });

      final res = await http.post(uri, headers: headers, body: body);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {'success': true, 'data': decoded, 'message': decoded?['message'] ?? 'Produk dibuat'};
      }

      try {
        final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {'success': false, 'message': decoded?['message'] ?? res.body, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': res.body, 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  /// Ambil daftar kategori (GET /categories)
  Future<Map<String, dynamic>> getCategories() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      // endpoint categories biasanya public, tapi kita tetap kirim header jika perlu
      final uri = Uri.parse('$baseUrl/categories');
      final headers = <String, String>{
        'Content-Type': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

      final res = await http.get(uri, headers: headers);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final body = jsonDecode(res.body);
        final data = body['data'] ?? body;
        return {'success': true, 'data': data};
      }

      try {
        final body = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        final msg = body != null ? (body['message'] ?? body['error'] ?? res.body) : res.body;
        return {'success': false, 'message': msg, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': 'Gagal mengambil kategori (status ${res.statusCode})', 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  /// Upload image for product
  /// Endpoint: POST /products/images/upload
  /// expects: product_id (field) and file 'gambar' (or 'image' depending server)
  Future<Map<String, dynamic>> uploadProductImage({
    required dynamic productId,
    String? imagePath, // mobile
    Uint8List? imageBytes, // web
    String? imageFilename,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Harus login terlebih dahulu'};
      }

      final uri = Uri.parse('$baseUrl/products/images/upload');
      final req = http.MultipartRequest('POST', uri);
      req.headers['Authorization'] = 'Bearer $token';

      req.fields['product_id'] = productId.toString();

      if (imageBytes != null) {
        final name = imageFilename ?? 'upload.jpg';
        final mimeType = lookupMimeType(name, headerBytes: imageBytes) ?? 'image/jpeg';
        final split = mimeType.split('/');
        final multipartFile = http.MultipartFile.fromBytes(
          'gambar', // using 'gambar' same as other endpoints; jika server pakai 'image' ganti
          imageBytes,
          filename: name,
          contentType: MediaType(split[0], split[1]),
        );
        req.files.add(multipartFile);
      } else if (imagePath != null && imagePath.isNotEmpty) {
        final multipartFile = await http.MultipartFile.fromPath('gambar', imagePath);
        req.files.add(multipartFile);
      } else {
        return {'success': false, 'message': 'Tidak ada file untuk diupload'};
      }

      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {'success': true, 'data': decoded, 'message': decoded?['message'] ?? 'Gambar diupload'};
      }

      try {
        final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {'success': false, 'message': decoded?['message'] ?? res.body, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': res.body, 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }

  // Note: getProducts sudah mengambil 'images' array dari API.
  // Jika ingin mempermudah, tambahkan helper untuk mengambil URL gambar pertama:
  String firstImageUrl(Map<String, dynamic> product) {
    try {
      final images = product['images'];
      if (images is List && images.isNotEmpty) {
        final first = images[0];
        if (first is String) return first;
        if (first is Map && first['url'] != null) return first['url'].toString();
        if (first is Map && first['path'] != null) return first['path'].toString();
      }
    } catch (_) {}
    return '';
  } 

  /// Ambil produk milik toko (server mengambil toko berdasarkan token)
  /// Ambil produk milik toko (server mengambil toko berdasarkan token)
/// - Menambahkan logging debug
/// - Jika toko-specific berhasil tapi kosong -> fallback ke getProducts() (publik)
Future<Map<String, dynamic>> getProductsByStore() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    print('DEBUG: getProductsByStore - token=$token');

    if (token == null || token.isEmpty) {
      print('DEBUG: getProductsByStore - no token, returning error');
      return {'success': false, 'message': 'Tidak ada token'};
    }

    final uri = Uri.parse('$baseUrl/stores/products');
    print('DEBUG: GET -> $uri');

    final res = await http.get(uri, headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    });

    print('DEBUG: getProductsByStore status=${res.statusCode}');
    print('DEBUG: getProductsByStore rawBody=${res.body}');

    if (res.statusCode == 200 || res.statusCode == 201) {
      final body = res.body.isNotEmpty ? jsonDecode(res.body) : null;
      print('DEBUG: getProductsByStore decoded=$body');

      // normalize candidate payload
      final dynamic maybe = body is Map ? (body['data'] ?? body) : body;
      print('DEBUG: getProductsByStore maybe=$maybe');

      // CASE: server returns list of stores each containing 'produk'
      if (maybe is List && maybe.isNotEmpty && maybe[0] is Map && (maybe[0] as Map).containsKey('produk')) {
        List<Map<String, dynamic>> products = [];
        for (final store in maybe) {
          try {
            final s = Map<String, dynamic>.from(store);
            final pList = s['produk'];
            if (pList is List) {
              products.addAll(pList.map((e) => e is Map ? Map<String, dynamic>.from(e) : {'value': e}));
            }
          } catch (e) {
            print('DEBUG: error parsing store produk item: $e');
          }
        }
        print('DEBUG: getProductsByStore combined products count=${products.length}');
        // fallback to public if empty
        if (products.isEmpty) {
          print('DEBUG: getProductsByStore -> products empty, try fallback getProducts()');
          final pub = await getProducts();
          print('DEBUG: fallback getProducts() => $pub');
          if (pub['success'] == true && pub['products'] != null) {
            return {'success': true, 'data': pub['products'], 'fallback': true};
          }
        }
        return {'success': true, 'data': products};
      }

      // CASE: maybe already a list of products
      if (maybe is List) {
        final list = maybe.map((e) => e is Map ? Map<String, dynamic>.from(e) : {'value': e}).toList();
        print('DEBUG: getProductsByStore list products count=${list.length}');
        if (list.isEmpty) {
          print('DEBUG: getProductsByStore -> list empty, try fallback getProducts()');
          final pub = await getProducts();
          print('DEBUG: fallback getProducts() => $pub');
          if (pub['success'] == true && pub['products'] != null) {
            return {'success': true, 'data': pub['products'], 'fallback': true};
          }
        }
        return {'success': true, 'data': list};
      }

      // CASE: maybe is Map with nested 'produk' or 'data'
      if (maybe is Map) {
        final m = Map<String, dynamic>.from(maybe);
        if (m['produk'] is List) {
          final normalized = (m['produk'] as List).map((e) => e is Map ? Map<String, dynamic>.from(e) : {'value': e}).toList();
          print('DEBUG: getProductsByStore produk field count=${normalized.length}');
          if (normalized.isEmpty) {
            final pub = await getProducts();
            print('DEBUG: fallback getProducts() => $pub');
            if (pub['success'] == true && pub['products'] != null) {
              return {'success': true, 'data': pub['products'], 'fallback': true};
            }
          }
          return {'success': true, 'data': normalized};
        } else if (m['data'] is List) {
          final normalized = (m['data'] as List).map((e) => e is Map ? Map<String, dynamic>.from(e) : {'value': e}).toList();
          if (normalized.isEmpty) {
            final pub = await getProducts();
            print('DEBUG: fallback getProducts() => $pub');
            if (pub['success'] == true && pub['products'] != null) {
              return {'success': true, 'data': pub['products'], 'fallback': true};
            }
          }
          return {'success': true, 'data': normalized};
        } else {
          // single object fallback -> convert to list
          final single = Map<String, dynamic>.from(m);
          return {'success': true, 'data': [single]};
        }
      }

      // fallback: nothing useful returned -> coba public
      print('DEBUG: getProductsByStore - nothing useful, fallback getProducts()');
      final pub = await getProducts();
      print('DEBUG: fallback getProducts() => $pub');
      if (pub['success'] == true && pub['products'] != null) {
        return {'success': true, 'data': pub['products'], 'fallback': true};
      }

      // final fallback empty
      return {'success': true, 'data': []};
    }

    // non-2xx status
    final body = res.body.isNotEmpty ? jsonDecode(res.body) : null;
    final msg = body != null ? (body['message'] ?? body['error'] ?? res.body) : res.body;
    print('DEBUG: getProductsByStore error msg=$msg status=${res.statusCode}');
    // If unauthorized, remove token (same behavior as other functions)
    if (res.statusCode == 401) {
      await prefs.remove('auth_token');
    }
    return {'success': false, 'message': msg, 'status': res.statusCode};
  } catch (e, st) {
    print('DEBUG: getProductsByStore EXCEPTION: $e\n$st');
    return {'success': false, 'message': 'Exception: $e'};
  }
}

  /// Update product — gunakan same endpoint '/products/save' (sama seperti create)
  /// Kirimkan field 'id' untuk menandakan update.
  Future<Map<String, dynamic>> updateProduct({
    required dynamic id,
    required String namaProduk,
    required String idKategori,
    required String harga,
    required String stok,
    required String deskripsi,
    String? idToko,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Harus login terlebih dahulu'};
      }

      final uri = Uri.parse('$baseUrl/products/save');
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final body = jsonEncode({
        'id': id.toString(),
        'nama_produk': namaProduk,
        'id_kategori': idKategori,
        'harga': harga,
        'stok': stok,
        'deskripsi': deskripsi,
        if (idToko != null) 'id_toko': idToko,
      });

      final res = await http.post(uri, headers: headers, body: body);
      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {'success': true, 'data': decoded, 'message': decoded?['message'] ?? 'Produk diperbarui'};
      }

      try {
        final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {'success': false, 'message': decoded?['message'] ?? res.body, 'status': res.statusCode};
      } catch (e) {
        return {'success': false, 'message': res.body, 'status': res.statusCode};
      }
    } catch (e) {
      return {'success': false, 'message': 'Exception: $e'};
    }
  }



}
