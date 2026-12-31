// ignore_for_file: depend_on_referenced_packages
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';

/// Read-only Firestore for widget tests: [collections] maps a collection to its documents by id.
/// Filters and sorting are ignored; every write throws.
class FakeFirestore extends FirebaseFirestorePlatform {
  FakeFirestore(this.collections);

  final Map<String, Map<String, Map<String, dynamic>>> collections;

  @override
  FirebaseFirestorePlatform delegateFor({required FirebaseApp app, required String databaseId}) => this;

  @override
  CollectionReferencePlatform collection(String collectionPath) => _FakeCollection(this, collectionPath);

  @override
  DocumentReferencePlatform doc(String documentPath) => _FakeDocument(this, documentPath);

  DocumentSnapshotPlatform _snapshot(String path) {
    final slash = path.lastIndexOf('/');
    return DocumentSnapshotPlatform(
      this,
      path,
      collections[path.substring(0, slash)]?[path.substring(slash + 1)],
      InternalSnapshotMetadata(hasPendingWrites: false, isFromCache: false),
    );
  }
}

class _FakeCollection extends CollectionReferencePlatform {
  _FakeCollection(this._db, String path) : super(_db, path);

  final FakeFirestore _db;

  @override
  Map<String, dynamic> get parameters => const {'where': <List<dynamic>>[], 'orderBy': <List<dynamic>>[]};

  @override
  QueryPlatform limit(int limit) => this;

  @override
  DocumentReferencePlatform doc([String? path]) => _db.doc('${this.path}/$path');

  @override
  QueryPlatform orderBy(Iterable<List<dynamic>> orders) => this;

  @override
  QueryPlatform where(List<List<dynamic>> conditions) => this;

  @override
  Future<QuerySnapshotPlatform> get([GetOptions options = const GetOptions()]) async => QuerySnapshotPlatform(
        [for (final id in _db.collections[path]?.keys ?? const <String>[]) _db._snapshot('$path/$id')],
        const [],
        SnapshotMetadataPlatform(false, false),
      );
}

class _FakeDocument extends DocumentReferencePlatform {
  _FakeDocument(this._db, String path) : super(_db, path);

  final FakeFirestore _db;

  @override
  Future<DocumentSnapshotPlatform> get([GetOptions options = const GetOptions()]) async => _db._snapshot(path);
}
