import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/app_database.dart';

class ReceiptService {
  final AppDatabase db;
  final String userId;
  final SupabaseClient? client;
  ReceiptService(this.db, this.userId, this.client);
  static const maxBytes = 5 * 1024 * 1024;
  static bool isLocal(String value) => value.startsWith('data:image/');
  static Uint8List bytes(String value) => UriData.parse(value).contentAsBytes();
  static String mime(String value) => UriData.parse(value).mimeType;
  static String encode(Uint8List data, String mime) => Uri.dataFromBytes(data, mimeType: mime).toString();

  Future<String?> escolher(ImageSource source) async {
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
    if (file == null) return null;
    if (await file.length() > maxBytes) throw Exception('O comprovante deve ter até 5 MB.');
    final data = await file.readAsBytes();
    final type = _mime(data);
    if (type == null) throw Exception('Selecione uma imagem JPEG, PNG ou WebP.');
    return encode(data, type);
  }
  static String? _mime(Uint8List b) {
    if (b.length >= 3 && b[0] == 255 && b[1] == 216 && b[2] == 255) return 'image/jpeg';
    if (b.length >= 8 && b[0] == 137 && b[1] == 80 && b[2] == 78 && b[3] == 71) return 'image/png';
    if (b.length >= 12 && ascii.decode(b.sublist(0,4), allowInvalid: true) == 'RIFF' && ascii.decode(b.sublist(8,12), allowInvalid: true) == 'WEBP') return 'image/webp';
    return null;
  }
  Future<void> cache(String path, String data) => db.customStatement('INSERT OR REPLACE INTO receipt_cache (user_id, path, data) VALUES (?, ?, ?)', [userId, path, data]);
  Future<Uint8List> carregar(String value) async {
    if (isLocal(value)) return bytes(value);
    if (!value.startsWith('$userId/')) throw Exception('Comprovante não pertence à conta.');
    final row = await db.customSelect('SELECT data FROM receipt_cache WHERE user_id = ? AND path = ?', variables: [Variable<String>(userId), Variable<String>(value)]).getSingleOrNull();
    if (row != null) return bytes(row.read<String>('data'));
    final remote = client;
    if (remote == null) throw Exception('Comprovante ainda não disponível neste dispositivo.');
    final data = await remote.storage.from('comprovantes').download(value);
    final type = _mime(data);
    if (type == null || data.length > maxBytes) throw Exception('Imagem inválida.');
    await cache(value, encode(data, type));
    return data;
  }
}
