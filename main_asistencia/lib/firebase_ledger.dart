import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:collection/collection.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'store.dart';

class FirebaseLedger extends Ledger {
  FirebaseLedger(super.prefs);
  static const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const emulator = bool.fromEnvironment('FIREBASE_EMULATOR');
  static const enabled = emulator || project != '';

  static Future<FirebaseLedger> connect(SharedPreferences prefs) async {
    if (emulator) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'fake-api-key',
          appId: '1:1234567890:android:0123456789abcdef',
          messagingSenderId: '1234567890',
          projectId: 'demo-main-asistencia',
        ),
      );
      const host = String.fromEnvironment(
        'FIREBASE_EMULATOR_HOST',
        defaultValue: '10.0.2.2',
      );
      await FirebaseAuth.instance.useAuthEmulator(host, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    } else {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          projectId: project,
          apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
          appId: String.fromEnvironment('FIREBASE_APP_ID'),
          messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
          authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN') == ''
              ? null
              : String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
        ),
      );
    }
    final ledger = FirebaseLedger(prefs)
      ..dark = prefs.getBool('main-theme') ?? false;
    final user = await ledger._auth.authStateChanges().first;
    if (user != null) {
      try {
        await ledger._fetch(user.uid);
      } catch (_) {
        await ledger.signOut();
      }
    }
    return ledger;
  }

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  Map<String, RowData> _baseline = {};
  bool _refreshing = false;
  static const _equal = DeepCollectionEquality();
  static const _server = GetOptions(source: Source.server);

  @override
  bool get connected => true;

  @override
  Future<void> signIn(String email, String password) async {
    try {
      final user = (await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      )).user!;
      await _fetch(user.uid);
    } on FirebaseAuthException catch (e) {
      throw FormatException(
        e.code == 'network-request-failed'
            ? 'No hay conexión con Firebase.'
            : 'Revisa tu correo y contraseña.',
      );
    } catch (_) {
      await signOut();
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    session = null;
    users = [];
    orgs = [];
    records = [];
    requests = [];
    notices = [];
    _baseline = {};
  }

  @override
  Future<void> refresh() async {
    final current = session;
    if (current == null || _refreshing) return;
    await _fetch(current);
  }

  Future<void> _fetch(String uid) async {
    _refreshing = true;
    try {
      final profiles = _db.collection('profiles');
      final profile = (await profiles.doc(uid).get(_server)).data();
      if (profile == null || profile['active'] != true) {
        await signOut();
        throw const FormatException(
          'La cuenta necesita un perfil activo en Firestore.',
        );
      }
      final company = profile['org'] as String;
      final isMain = profile['role'] == 'MAIN';
      final isManager = profile['role'] == 'Encargado';
      final isPersonal = profile['role'] == 'Personal';
      if (!isMain && !isManager && !isPersonal) {
        throw const FormatException('El perfil tiene un rol inválido.');
      }
      final companies = _db.collection('companies');
      if (isMain) {
        final results = await Future.wait([
          _rows(companies),
          _rows(profiles.where('role', isEqualTo: 'Encargado')),
        ]);
        orgs = results[0];
        users = [profile, ...results[1]];
      } else {
        final companyRef = companies.doc(company);
        final companyRow = (await companyRef.get(_server)).data();
        if (companyRow == null) {
          throw const FormatException(
            'La empresa de la cuenta no está registrada.',
          );
        }
        Future<List<RowData>> rows(String name) {
          final query = companyRef.collection(name);
          return _rows(isManager ? query : query.where('user', isEqualTo: uid));
        }

        final results = await Future.wait([
          isManager
              ? _rows(profiles.where('org', isEqualTo: company))
              : Future.value([profile]),
          rows('attendance'),
          rows('requests'),
          rows('notices'),
        ]);
        orgs = [companyRow];
        users = results[0];
        records = results[1];
        requests = results[2];
        notices = results[3];
      }
      session = uid;
      _baseline = _documents();
    } finally {
      _refreshing = false;
    }
  }

  Future<List<RowData>> _rows(Query<Map<String, dynamic>> query) async {
    final snapshot = await query.get(_server);
    final ordered = snapshot.docs.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return ordered.map((doc) => doc.data()).toList();
  }

  Map<String, RowData> _documents() {
    final root = 'companies/$org';
    return {
      for (final row in orgs) 'companies/${row['id']}': _copy(row),
      for (final row in users)
        'profiles/${row['id']}': _copy(row)..remove('hash'),
      for (final row in records)
        '$root/attendance/${row['user']}_${row['date']}': _copy(row),
      for (final row in requests) '$root/requests/${row['id']}': _copy(row),
      for (final row in notices) '$root/notices/${row['id']}': _copy(row),
    };
  }

  RowData _copy(RowData row) => jsonDecode(jsonEncode(row)) as RowData;

  @override
  Future<void> save() async {
    await prefs.setBool('main-theme', dark);
    if (session == null) return;
    final current = _documents();
    final changes = current.entries
        .where((e) => !_equal.equals(_baseline[e.key], e.value))
        .toList();
    if (changes.isEmpty) return;
    try {
      await _db.runTransaction((tx) async {
        for (final change in changes) {
          if (_baseline[change.key] == null &&
              (change.key.contains('/requests/') ||
                  change.key.contains('/notices/'))) {
            continue;
          }
          final remote = await tx.get(_db.doc(change.key));
          if (!_equal.equals(remote.data(), _baseline[change.key])) {
            throw const FormatException(
              'El registro cambió en otro dispositivo. Vuelve a intentar.',
            );
          }
        }
        for (final change in changes) {
          tx.set(_db.doc(change.key), change.value);
        }
      });
      _baseline = current;
    } catch (_) {
      List<RowData> restore(String path) => _baseline.entries
          .where(
            (entry) =>
                entry.key.startsWith(path) &&
                !entry.key.substring(path.length).contains('/'),
          )
          .map((entry) => _copy(entry.value))
          .toList();
      final root = 'companies/$org';
      users = restore('profiles/');
      orgs = restore('companies/');
      records = restore('$root/attendance/');
      requests = restore('$root/requests/');
      notices = restore('$root/notices/');
      try {
        await refresh();
      } catch (_) {
        // Keep the last confirmed data when the server cannot be reached.
      }
      rethrow;
    }
  }

  @override
  Future<void> provision(RowData row, String password) async {
    final primary = Firebase.app();
    final provisionerName = 'account-provisioner';
    FirebaseApp? app;
    try {
      app = await Firebase.initializeApp(
        name: provisionerName,
        options: primary.options,
      );
      final auth = FirebaseAuth.instanceFor(app: app);
      if (emulator) {
        const host = String.fromEnvironment(
          'FIREBASE_EMULATOR_HOST',
          defaultValue: '10.0.2.2',
        );
        await auth.useAuthEmulator(host, 9099);
      }
      final user = (await auth.createUserWithEmailAndPassword(
        email: row['email'],
        password: password,
      )).user!;
      row['id'] = user.uid;
      row.remove('hash');
      await auth.signOut();
    } on FirebaseAuthException catch (e) {
      users.remove(row);
      throw FormatException(
        e.code == 'email-already-in-use'
            ? 'Ya existe ese correo en Firebase Authentication.'
            : 'Firebase no pudo crear la cuenta. Revisa el correo y la contraseña.',
      );
    } catch (_) {
      users.remove(row);
      rethrow;
    } finally {
      await app?.delete();
    }
  }

  CollectionReference<RowData> _journal(String company, String user) =>
      _db.collection('companies/$company/profiles/$user/journal');

  @override
  Future<List<RowData>> journalEntries() => _rows(
    _journal(org, session!).orderBy(FieldPath.documentId, descending: true),
  ).then((rows) => rows.reversed.toList());

  @override
  Future<void> writeJournal(RowData entry) =>
      _journal(org, session!).doc(uid()).set(entry);
}
