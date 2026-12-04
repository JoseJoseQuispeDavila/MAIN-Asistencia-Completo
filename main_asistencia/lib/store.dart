import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef RowData = Map<String, dynamic>;
String day(DateTime t) => t.toIso8601String().substring(0, 10);
String clock(int n) =>
    '${(n ~/ 60).toString().padLeft(2, '0')}:${(n % 60).toString().padLeft(2, '0')}';
String today() => day(DateTime.now());
int minute() => DateTime.now().hour * 60 + DateTime.now().minute;
String uid() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(999999)}';
String digest(String salt, String pass) =>
    sha256.convert(utf8.encode('$salt:$pass')).toString();
String pretty(String d) => d.split('-').reversed.join('/');
const demoPass = 'Main2026!';

class Ledger {
  Ledger(this.prefs);
  final SharedPreferences prefs;
  List<RowData> users = [],
      orgs = [],
      records = [],
      requests = [],
      notices = [];
  String? session;
  bool dark = false;
  bool get connected => false;
  Future<void> signIn(String email, String password) async =>
      login(email, password);
  Future<void> signOut() async => session = null;
  Future<void> provision(RowData row, String password) async {}
  Future<void> refresh() async {}

  String get _journalPrefix => 'journal/$org/$session/';
  Future<List<RowData>> journalEntries() async {
    final keys =
        prefs.getKeys().where((key) => key.startsWith(_journalPrefix)).toList()
          ..sort((a, b) => b.compareTo(a));
    return keys
        .map((key) => jsonDecode(prefs.getString(key)!) as RowData)
        .toList();
  }

  Future<void> writeJournal(RowData entry) async {
    if (!await prefs.setString('$_journalPrefix${uid()}', jsonEncode(entry))) {
      throw StateError('No se pudo guardar la entrada.');
    }
  }

  RowData get me => users.firstWhere((x) => x['id'] == session);
  String get org => me['org'];
  Iterable<RowData> get staff =>
      users.where((x) => x['org'] == org && x['role'] == 'Personal');
  Iterable<RowData> get inbox => requests
      .where(
        (x) =>
            x['org'] == org &&
            (me['role'] == 'Encargado' || x['user'] == session),
      )
      .toList()
      .reversed;
  void load() {
    final raw = prefs.getString('main-v1');
    if (raw == null) {
      seed();
      return;
    }
    final data = jsonDecode(raw);
    List<RowData> rows(String k) => List<RowData>.from(data[k]);
    users = rows('users');
    orgs = rows('orgs');
    records = rows('records');
    requests = rows('requests');
    notices = rows('notices');
    session = data['session'];
    dark = data['dark'];
  }

  Future<void> save() async {
    if (!await prefs.setString(
      'main-v1',
      jsonEncode({
        'users': users,
        'orgs': orgs,
        'records': records,
        'requests': requests,
        'notices': notices,
        'session': session,
        'dark': dark,
      }),
    )) {
      throw StateError('No se pudo guardar.');
    }
  }

  RowData add(
    String name,
    String email,
    String pass,
    String role,
    String company, {
    String area = 'Operaciones',
    String site = 'Cusco',
    int start = 540,
    int end = 1080,
    int tolerance = 10,
    int rest = 60,
    List<int> days = const [1, 2, 3, 4, 5, 6, 7],
  }) {
    email = email.trim().toLowerCase();
    if (users.any((x) => x['email'] == email)) {
      throw const FormatException('Ese correo ya tiene cuenta.');
    }
    final id = uid();
    final u = {
      'id': id,
      'name': name.trim(),
      'email': email,
      'hash': digest(id, pass),
      'role': role,
      'org': company,
      'area': area,
      'site': site,
      'start': start,
      'end': end,
      'tol': tolerance,
      'rest': rest,
      'days': days,
      'since': today(),
      'active': true,
    };
    users.add(u);
    return u;
  }

  void login(String email, String pass) {
    for (final u in users) {
      if (u['email'] == email.trim().toLowerCase() &&
          u['hash'] == digest(u['id'], pass) &&
          u['active'] == true) {
        session = u['id'];
        return;
      }
    }
    throw const FormatException(
      'Revisa tu correo y contraseña o consulta si tu cuenta está activa.',
    );
  }

  RowData? find(String user, String date) =>
      records.where((x) => x['user'] == user && x['date'] == date).firstOrNull;
  RowData row(RowData u, String date) {
    final old = find(u['id'], date);
    if (old != null) return old;
    final r = {
      'user': u['id'],
      'org': u['org'],
      'date': date,
      'start': u['start'],
      'end': u['end'],
      'tol': u['tol'],
      'breaks': <dynamic>[],
    };
    records.add(r);
    return r;
  }

  void seed() {
    orgs.add({'id': 'sur', 'name': 'Andes Estudio'});
    add('Equipo MAIN', 'main@main.demo', demoPass, 'MAIN', '');
    add('Valeria Rojas', 'admin@main.demo', demoPass, 'Encargado', 'sur');
    final ana = add(
      'Ana Flores',
      'ana@main.demo',
      demoPass,
      'Personal',
      'sur',
      area: 'Diseño',
    );
    final yesterday = day(DateTime.now().subtract(const Duration(days: 1)));
    ana['since'] = yesterday;
    row(ana, yesterday)['in'] = 540;
    for (final (name, email, time) in [
      ('Mateo Cruz', 'mateo', 535),
      ('Lucía Ramos', 'lucia', 558),
    ]) {
      final u = add(name, '$email@main.demo', demoPass, 'Personal', 'sur');
      row(u, today())['in'] = time;
    }
  }

  String status(RowData u, String date) {
    final r = find(u['id'], date);
    if (r?['in'] == null) {
      if (requests.any(
        (q) =>
            q['user'] == u['id'] &&
            q['date'] == date &&
            q['type'] != 'Corrección' &&
            q['status'] == 'Aprobada',
      )) {
        return 'Justificada';
      }
      if (date.compareTo(u['since']) < 0 ||
          !u['days'].contains(DateTime.parse(date).weekday)) {
        return 'Sin turno';
      }
      return date.compareTo(today()) < 0 ? 'Ausencia' : 'Sin marcar';
    }
    if (r!['out'] != null) return 'Completada';
    if (date != today() || minute() >= r['end']) return 'Falta salida';
    if ((r['breaks'] as List).isNotEmpty && r['breaks'].last['end'] == null) {
      return 'En descanso';
    }
    return late(r) > 0 ? 'Tardanza' : 'Presente';
  }

  int late(RowData r) => r['in'] == null || r['in'] <= r['start'] + r['tol']
      ? 0
      : (r['in'] - r['start']) as int;
  int worked(RowData r) {
    if (r['in'] == null) return 0;
    final end = r['out'] ?? (r['date'] == today() ? minute() : r['in']);
    int n = end - r['in'];
    for (final b in r['breaks']) {
      n -= ((b['end'] ?? end) - b['start']) as int;
    }
    return max(0, n);
  }

  void mark(String action) {
    final r = row(me, today());
    final t = minute();
    final List breaks = r['breaks'];
    final paused = breaks.isNotEmpty && breaks.last['end'] == null;
    if (action == 'Marcar entrada' && r['in'] == null) {
      r['in'] = t;
      return;
    }
    if (r['in'] == null || r['out'] != null || t < r['in']) {
      throw const FormatException('Revisa el estado de la jornada.');
    }
    if (action == 'Iniciar descanso' && !paused) {
      breaks.add({'start': t});
    } else if (action == 'Fin del descanso' && paused) {
      breaks.last['end'] = t;
    } else if (action == 'Marcar salida' && !paused) {
      r['out'] = t;
    } else {
      throw const FormatException('Acción no disponible.');
    }
  }

  void request(
    String type,
    String date,
    String field,
    int time,
    String reason,
  ) {
    if (type == 'Corrección') {
      if (date.compareTo(today()) > 0 || (date == today() && time > minute())) {
        throw const FormatException('La marcación debe estar en el pasado.');
      }
    }
    if (requests.any(
      (q) =>
          q['user'] == session &&
          q['date'] == date &&
          q['type'] == type &&
          q['status'] == 'Pendiente' &&
          (type != 'Corrección' || q['field'] == field),
    )) {
      throw const FormatException(
        'Ya hay una solicitud pendiente para esa fecha.',
      );
    }
    requests.add({
      'id': uid(),
      'org': org,
      'user': session,
      'type': type,
      'date': date,
      'field': field,
      'time': time,
      'reason': reason,
      'status': 'Pendiente',
      'created': DateTime.now().toIso8601String(),
    });
  }

  void resolve(RowData q, bool yes, String reason) {
    if (me['role'] != 'Encargado' ||
        q['org'] != org ||
        q['status'] != 'Pendiente') {
      throw const FormatException('Solicitud no disponible.');
    }
    if (yes && q['type'] == 'Corrección') {
      final u = users.firstWhere((u) => u['id'] == q['user']);
      final prev = find(u['id'], q['date']);
      final entry = q['field'] == 'in' ? q['time'] : prev?['in'];
      final end = q['field'] == 'out' ? q['time'] : prev?['out'];
      if (entry == null || (end != null && end < entry)) {
        throw const FormatException('La salida requiere una entrada anterior.');
      }
      for (final b in prev?['breaks'] ?? []) {
        if (b['start'] < entry ||
            (end != null && (b['end'] == null || b['end'] > end))) {
          throw const FormatException(
            'La hora entra en conflicto con un descanso.',
          );
        }
      }
      q['before'] = prev?[q['field']];
      row(u, q['date'])[q['field']] = q['time'];
    }
    q.addAll({
      'status': yes ? 'Aprobada' : 'Rechazada',
      'reviewer': me['name'],
      'reviewed': DateTime.now().toIso8601String(),
      'decision': reason,
    });
    notify(q['user'], "${q['type']} · ${q['status']}", reason);
  }

  void notify(String id, String title, String body) => notices.add({
    'id': uid(),
    'user': id,
    'title': title,
    'body': body,
    'date': today(),
  });
}
