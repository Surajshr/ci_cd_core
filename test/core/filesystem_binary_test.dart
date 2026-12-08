import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('IoFileSystem reads binary keystore bytes', () {
    final dir = Directory.systemTemp.createTempSync('mobile_deploy_ks_');
    addTearDown(() {
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });

    final path = p.join(dir.path, 'upload-key.jks');
    final bytes =
        Uint8List.fromList([0x00, 0x01, 0xFE, 0xFF, 0x4A, 0x4B, 0x53]);
    File(path).writeAsBytesSync(bytes);

    const fs = IoFileSystem();
    expect(fs.readAsString(path), isNull); // not valid UTF-8 text
    expect(fs.readAsBytes(path), bytes);
    expect(base64Encode(fs.readAsBytes(path)!), isNotEmpty);
  });

  test('MemoryFileSystem stores binary files', () {
    final fs = MemoryFileSystem(directories: {'app'});
    fs.addBinaryFile('app/upload-key.jks', [1, 2, 3, 255]);
    expect(fs.isFile('app/upload-key.jks'), isTrue);
    expect(fs.readAsString('app/upload-key.jks'), isNull);
    expect(fs.readAsBytes('app/upload-key.jks'), [1, 2, 3, 255]);
  });
}
