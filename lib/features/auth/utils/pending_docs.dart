import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class PendingDocs {
  final Uint8List hygieneBytes;
  final Uint8List? halalBytes;

  const PendingDocs(this.hygieneBytes, this.halalBytes);

  static Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/pending_docs');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<void> save({
    required Uint8List hygieneBytes,
    Uint8List? halalBytes,
  }) async {
    try {
      final dir = await _dir();
      await File('${dir.path}/hygiene.pdf')
          .writeAsBytes(hygieneBytes, flush: true);
      final halalFile = File('${dir.path}/halal.pdf');
      if (halalBytes != null) {
        await halalFile.writeAsBytes(halalBytes, flush: true);
      } else if (await halalFile.exists()) {
        await halalFile.delete();
      }
    } catch (_) {}
  }

  static Future<PendingDocs?> load() async {
    try {
      final dir = await _dir();
      final hygieneFile = File('${dir.path}/hygiene.pdf');
      if (!await hygieneFile.exists()) return null;
      final hygiene = await hygieneFile.readAsBytes();
      if (hygiene.isEmpty) return null;
      final halalFile = File('${dir.path}/halal.pdf');
      final halal = await halalFile.exists() ? await halalFile.readAsBytes() : null;
      return PendingDocs(hygiene, halal);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      final dir = await _dir();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }
}