import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:test/test.dart';

void main() {
  test('OsSecureCredentialStore maps keys and reports secure', () async {
    final backend = MemorySecureStorageBackend();
    final store = OsSecureCredentialStore(backend: backend);

    expect(store.isSecure, isTrue);
    await store.write(CredentialKeys.gitlabToken, 'glpat-secret');
    expect(backend.read('gitlab_token'), 'glpat-secret');
    expect(await store.read(CredentialKeys.gitlabToken), 'glpat-secret');

    await store.delete(CredentialKeys.gitlabToken);
    expect(await store.read(CredentialKeys.gitlabToken), isNull);
  });

  test('PreferOsSecure writes securely by default', () async {
    final secureBackend = MemorySecureStorageBackend();
    final insecureFs = MemoryFileSystem(directories: {'/tmp'});
    final store = PreferOsSecureCredentialStore(
      secure: OsSecureCredentialStore(backend: secureBackend),
      insecure: InsecureFileCredentialStore(
        fileSystem: insecureFs,
        filePath: '/tmp/credentials.json',
      ),
    );

    expect(store.isSecure, isTrue);
    await store.write(CredentialKeys.gitlabToken, 'glpat-a');
    expect(secureBackend.read('gitlab_token'), 'glpat-a');
    expect(insecureFs.isFile('/tmp/credentials.json'), isFalse);
  });

  test('PreferOsSecure insecure writes require enableInsecureWrites', () async {
    final secureBackend = MemorySecureStorageBackend();
    final insecureFs = MemoryFileSystem(directories: {'/tmp'});
    final store = PreferOsSecureCredentialStore(
      secure: OsSecureCredentialStore(backend: secureBackend),
      insecure: InsecureFileCredentialStore(
        fileSystem: insecureFs,
        filePath: '/tmp/credentials.json',
      ),
    );

    store.enableInsecureWrites();
    expect(store.isSecure, isFalse);
    await store.write(CredentialKeys.gitlabToken, 'glpat-b');
    expect(secureBackend.read('gitlab_token'), isNull);
    expect(await store.read(CredentialKeys.gitlabToken), 'glpat-b');
  });

  test('PreferOsSecure read falls back to insecure file', () async {
    final secureBackend = MemorySecureStorageBackend();
    final insecureFs = MemoryFileSystem(directories: {'/tmp'});
    final insecure = InsecureFileCredentialStore(
      fileSystem: insecureFs,
      filePath: '/tmp/credentials.json',
    );
    await insecure.write(CredentialKeys.gitlabToken, 'glpat-legacy');

    final store = PreferOsSecureCredentialStore(
      secure: OsSecureCredentialStore(backend: secureBackend),
      insecure: insecure,
    );

    expect(await store.read(CredentialKeys.gitlabToken), 'glpat-legacy');
  });

  test('PreferOsSecure delete clears both stores', () async {
    final secureBackend = MemorySecureStorageBackend();
    final insecureFs = MemoryFileSystem(directories: {'/tmp'});
    final insecure = InsecureFileCredentialStore(
      fileSystem: insecureFs,
      filePath: '/tmp/credentials.json',
    );
    final store = PreferOsSecureCredentialStore(
      secure: OsSecureCredentialStore(backend: secureBackend),
      insecure: insecure,
    );

    await store.write(CredentialKeys.gitlabToken, 'glpat-c');
    store.enableInsecureWrites();
    await store.write(CredentialKeys.gitlabBaseUrl, 'https://gitlab.com');

    await store.delete(CredentialKeys.gitlabToken);
    await store.delete(CredentialKeys.gitlabBaseUrl);

    expect(secureBackend.read('gitlab_token'), isNull);
    expect(await insecure.read(CredentialKeys.gitlabToken), isNull);
    expect(await insecure.read(CredentialKeys.gitlabBaseUrl), isNull);
  });
}
