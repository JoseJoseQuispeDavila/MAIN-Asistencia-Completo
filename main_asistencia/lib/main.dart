import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';

import 'store.dart';
import 'design.dart';
import 'journal.dart';
import 'firebase_ledger.dart';
part 'forms.dart';
part 'reports.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  if (FirebaseLedger.enabled) {
    try {
      runApp(MainApp(await FirebaseLedger.connect(prefs)));
    } catch (error) {
      debugPrint('Error iniciando Firebase: $error');
      runApp(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Text(
                'No se pudo iniciar Firebase. Revisa la configuración del proyecto.',
              ),
            ),
          ),
        ),
      );
    }
    return;
  }
  final ledger = Ledger(prefs)..load();
  await ledger.save();
  runApp(MainApp(ledger));
}

class MainApp extends StatefulWidget {
  final Ledger db;
  const MainApp(this.db, {super.key});
  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'MAIN Asistencia',
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: skin(false),
    darkTheme: skin(true),
    themeMode: widget.db.dark ? ThemeMode.dark : ThemeMode.light,
    home: Home(widget.db, () => setState(() {})),
  );
}

class Home extends StatefulWidget {
  final Ledger db;
  final VoidCallback theme;
  const Home(this.db, this.theme, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Ledger get db => widget.db;
  int tab = 0;
  String attendanceGroup = 'Todos';
  final staffSearch = TextEditingController();
  final mail = TextEditingController(), pass = TextEditingController();
  bool hidden = true;
  Timer? timer;
  bool working = false;
  bool editing = false;

  Future<void> sync({bool showError = false}) async {
    if (working ||
        editing ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    working = true;
    try {
      await db.refresh();
    } catch (_) {
      if (mounted && showError) {
        msg('No se pudieron actualizar los datos de Firebase.');
      }
    } finally {
      working = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 30), (_) => sync());
  }

  @override
  void dispose() {
    timer?.cancel();
    staffSearch.dispose();
    mail.dispose();
    pass.dispose();
    super.dispose();
  }

  void msg(String s) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> change(
    FutureOr<void> Function() action, [
    String? success,
  ]) async {
    if (working || editing) return;
    working = true;
    try {
      await action();
      await db.save();
      if (!mounted) return;
      setState(() {});
      if (success != null) msg(success);
    } on FormatException catch (e) {
      if (mounted) msg(e.message);
    } catch (e) {
      if (mounted) msg('No se pudo guardar el cambio.');
    } finally {
      working = false;
      if (mounted) setState(() {});
    }
  }

  void login() => change(() async {
    await db.signIn(mail.text, pass.text);
    pass.clear();
    tab = 0;
  });
  bool get manager => db.me['role'] == 'Encargado';
  bool get owner => db.me['role'] == 'MAIN';
  String person(String id) => db.users.firstWhere((x) => x['id'] == id)['name'];
  String get company => db.orgs.firstWhere((x) => x['id'] == db.org)['name'];
  @override
  Widget build(BuildContext context) {
    final signed = db.session != null;
    final names = !signed || owner
        ? <String>[]
        : manager
        ? ['Hoy', 'Personal', 'Solicitudes', 'Reportes']
        : ['Mi jornada', 'Historial', 'Solicitudes', 'Avisos'];
    final icons = managerSafe
        ? [
            Icons.dashboard_outlined,
            Icons.people_outline,
            Icons.inbox_outlined,
            Icons.bar_chart_rounded,
          ]
        : [
            Icons.schedule,
            Icons.history,
            Icons.inbox_outlined,
            Icons.notifications_outlined,
          ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        title: const FittedBox(fit: BoxFit.scaleDown, child: Brand()),
        actions: [
          if (signed && db.connected)
            IconButton(
              tooltip: 'Actualizar datos',
              onPressed: () => sync(showError: true),
              icon: const Icon(Icons.sync),
            ),
          IconButton(
            tooltip: db.dark ? 'Modo claro' : 'Modo oscuro',
            icon: Icon(
              db.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: () => change(() {
              db.dark = !db.dark;
              widget.theme();
            }),
          ),
          if (signed)
            IconButton(
              tooltip: 'Cerrar sesión',
              icon: const Icon(Icons.logout),
              onPressed: () => change(() async {
                await db.signOut();
                attendanceGroup = 'Todos';
                staffSearch.clear();
                tab = 0;
                mail.clear();
                pass.clear();
              }),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: signed ? 780 : 530),
            child: ListView(
              key: ValueKey('${db.session}-$tab'),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
              children: !signed
                  ? loginView()
                  : owner
                  ? companies()
                  : tab == 0
                  ? dashboard()
                  : tab == 1
                  ? (manager ? team() : history())
                  : tab == 2
                  ? tickets()
                  : manager
                  ? [Reports(db)]
                  : alerts(),
            ),
          ),
        ),
      ),
      bottomNavigationBar: names.isEmpty
          ? null
          : NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (v) => setState(() => tab = v),
              destinations: [
                for (int i = 0; i < names.length; i++)
                  NavigationDestination(icon: Icon(icons[i]), label: names[i]),
              ],
            ),
    );
  }

  bool get managerSafe => db.session != null && manager;
  List<Widget> loginView() => [
    const BannerArt(
      'Control de asistencia',
      'Espacio de trabajo',
      'Asistencia y diario de campo',
    ),
    heading('Iniciar sesión'),
    Panel(
      Column(
        children: [
          TextField(
            controller: mail,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Correo',
              prefixIcon: Icon(Icons.alternate_email),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pass,
            obscureText: hidden,
            onSubmitted: (_) => login(),
            decoration: InputDecoration(
              labelText: 'Contraseña',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: 'Mostrar u ocultar contraseña',
                onPressed: () => setState(() => hidden = !hidden),
                icon: Icon(
                  hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: login,
              child: const Text('Ingresar'),
            ),
          ),
        ],
      ),
    ),
    if (!db.connected)
      ExpansionTile(
        title: const Text('Accesos de demo'),
        leading: const Icon(Icons.badge_outlined),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final (role, email) in [
                ('Encargado', 'admin'),
                ('Personal', 'ana'),
                ('MAIN', 'main'),
              ])
                ActionChip(
                  label: Text(role),
                  avatar: const Icon(Icons.person_outline, size: 17),
                  onPressed: () {
                    mail.text = '$email@main.demo';
                    pass.text = demoPass;
                    login();
                  },
                ),
            ],
          ),
        ],
      ),
  ];
  List<Widget> companies() => [
    const BannerArt(
      'Administración MAIN',
      'Empresas cliente',
      'Gestiona los espacios y sus encargados.',
    ),
    heading('Espacios de trabajo'),
    for (final o in db.orgs)
      line(
        o['name'],
        db.users
            .where((u) => u['org'] == o['id'] && u['role'] == 'Encargado')
            .map((u) => u['email'])
            .join(', '),
        icon: Icons.domain_outlined,
      ),
    FilledButton.icon(
      onPressed: () => account(company: true),
      icon: const Icon(Icons.add),
      label: const Text('Crear empresa y encargado'),
    ),
  ];
  List<Widget> dashboard() {
    final current = today();
    final label = MaterialLocalizations.of(context)
        .formatFullDate(DateTime.now());
    if (manager) {
      final team = db.staff.where((u) => u['active'] == true).toList();
      final groups = <String, List<RowData>>{
        'Todos': team,
        'Entradas': team
            .where((u) => db.find(u['id'], current)?['in'] != null)
            .toList(),
        'Tardanzas': team.where((u) {
          final record = db.find(u['id'], current);
          return record != null && db.late(record) > 0;
        }).toList(),
        for (final status in ['Sin marcar', 'Falta salida'])
          status: team.where((u) => db.status(u, current) == status).toList(),
      };
      final visible = groups[attendanceGroup]!;
      return [
        BannerArt(company, 'Asistencia del día', label),
        heading('Resumen de hoy'),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final group in groups.entries)
              ChoiceChip(
                label: Text('${group.key} (${group.value.length})'),
                selected: attendanceGroup == group.key,
                onSelected: (_) => setState(() => attendanceGroup = group.key),
              ),
          ],
        ),
        heading(
          attendanceGroup == 'Todos' ? 'Detalle del personal' : attendanceGroup,
        ),
        if (visible.isEmpty && team.isNotEmpty)
          const Text('Nadie en este grupo por ahora.'),
        for (final u in visible)
          line(
            u['name'],
            '${u['area']} · ${db.status(u, current)}\n${times(db.find(u['id'], current))}',
            icon: Icons.person_outline,
          ),
        if (team.isEmpty)
          const Text('Agrega a tu primera persona desde Personal.'),
      ];
    }
    final u = db.me, r = db.find(db.session!, current);
    final started = r?['in'] != null, ended = r?['out'] != null;
    final List breaks = r?['breaks'] ?? [];
    final paused = breaks.isNotEmpty && breaks.last['end'] == null;
    return [
      BannerArt(company, 'Hola, ${u['name'].split(' ').first}', label),
      heading('Mi jornada de hoy'),
      Panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              db.status(u, current),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
            ),
            const SizedBox(height: 6),
            Text(times(r)),
            const SizedBox(height: 14),
            if (!ended)
              for (final a
                  in !started
                      ? ['Marcar entrada']
                      : paused
                      ? ['Fin del descanso']
                      : ['Marcar salida', 'Iniciar descanso'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: a == 'Iniciar descanso'
                      ? OutlinedButton(
                          onPressed: () =>
                              change(() => db.mark(a), 'Descanso registrado.'),
                          child: Text(a),
                        )
                      : FilledButton(
                          onPressed: () =>
                              change(() => db.mark(a), 'Marcación guardada.'),
                          child: Text(a),
                        ),
                ),
          ],
        ),
      ),
      line(
        'Mi diario',
        'Notas, fotos y ubicaciones de campo',
        icon: Icons.auto_stories_outlined,
        trailing: const Icon(Icons.chevron_right),
        tap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => Journal(db))),
      ),
      heading('Próximos turnos'),
      for (int i = 0; i < 7; i++)
        schedule(u, DateTime.now().add(Duration(days: i))),
    ];
  }

  Widget schedule(RowData u, DateTime d) => line(
    MaterialLocalizations.of(context).formatMediumDate(d),
    u['days'].contains(d.weekday)
        ? '${clock(u['start'])} – ${clock(u['end'])} · Descanso ${u['rest']} min'
        : 'Día libre',
    icon: Icons.calendar_today_outlined,
  );
  String times(RowData? r) =>
      'Entrada ${r?['in'] == null ? '—' : clock(r!['in'])}   ·   Salida ${r?['out'] == null ? '—' : clock(r!['out'])}';
  String searchable(String value) {
    const accents = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
    };
    return value.toLowerCase().replaceAllMapped(
      RegExp('[áéíóúü]'),
      (m) => accents[m[0]]!,
    );
  }

  List<Widget> team() {
    final words = searchable(staffSearch.text.trim()).split(RegExp(r'\s+'));
    final matches = db.staff.where((u) {
      final text = searchable("${u['name']} ${u['area']} ${u['site']}");
      return words.every(text.contains);
    }).toList();
    return [
      BannerArt(company, 'Personal', 'Cuentas, sedes y turnos del equipo.'),
      heading('Equipo de trabajo'),
      FilledButton.icon(
        onPressed: () => account(),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Registrar personal'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: staffSearch,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: 'Buscar por nombre, área o sede',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: staffSearch.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpiar búsqueda',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(staffSearch.clear),
                ),
        ),
      ),
      const SizedBox(height: 12),
      if (matches.isEmpty)
        Text(
          db.staff.isEmpty
              ? 'Aún no hay personal registrado.'
              : 'No hay coincidencias. Prueba con otro nombre, área o sede.',
        ),
      for (final u in matches)
        line(
          u['name'],
          '${u['area']} · ${u['site']}\n${clock(u['start'])} – ${clock(u['end'])} · ${u['active'] ? 'Activa' : 'Inactiva'}',
          icon: Icons.person_outline,
          trailing: const Icon(Icons.edit_outlined),
          tap: () => account(existing: u),
        ),
    ];
  }

  List<Widget> history() {
    final rows = db.records.where((r) => r['user'] == db.session).toList()
      ..sort((a, b) => b['date'].compareTo(a['date']));
    return [
      BannerArt(company, 'Mi historial', 'Marcaciones y tiempo registrado.'),
      heading('Mis marcaciones'),
      if (rows.isEmpty) const Text('Tu primera entrada aparecerá aquí.'),
      for (final r in rows)
        line(
          pretty(r['date']),
          '${times(r)}\n${r['out'] == null ? 'Jornada abierta' : 'Tiempo neto: ${clock(db.worked(r))}'}${(r['breaks'] as List).map((b) => '\nDescanso: ${clock(b['start'])} – ${b['end'] == null ? '…' : clock(b['end'])}').join()}',
        ),
      heading('Solicitudes pendientes'),
      ...db.inbox.where((q) => q['status'] == 'Pendiente').map(ticket),
      if (!db.inbox.any((q) => q['status'] == 'Pendiente'))
        const Text('Sin solicitudes pendientes.'),
    ];
  }

  Widget ticket(RowData q) => line(
    '${q['type']} · ${q['status']}',
    '${manager ? "${person(q['user'])} · " : ''}${pretty(q['date'])}${q['type'] == 'Corrección' ? ' · ${q['field'] == 'in' ? 'Entrada' : 'Salida'} ${clock(q['time'])}' : ''}\n${q['reason']}${q['reviewer'] == null ? '' : '\n${q['reviewer']}: ${q['decision']}'}',
    icon: Icons.assignment_outlined,
    trailing: manager && q['status'] == 'Pendiente'
        ? const Icon(Icons.chevron_right)
        : null,
    tap: manager && q['status'] == 'Pendiente' ? () => review(q) : null,
  );
  List<Widget> tickets() => [
    BannerArt(
      company,
      manager ? 'Revisar solicitudes' : 'Mis solicitudes',
      manager
          ? 'Consulta el motivo y registra tu decisión.'
          : 'Permisos, justificaciones y correcciones.',
    ),
    const SizedBox(height: 16),
    if (!manager)
      FilledButton.icon(
        onPressed: newRequest,
        icon: const Icon(Icons.add),
        label: const Text('Nueva solicitud'),
      ),
    heading('Solicitudes registradas'),
    if (db.inbox.isEmpty) const Text('Todavía no hay solicitudes.'),
    ...db.inbox.map(ticket),
  ];
  List<Widget> alerts() {
    final missing = db.records.where(
      (r) =>
          r['user'] == db.session &&
          r['out'] == null &&
          db.status(db.me, r['date']) == 'Falta salida',
    );
    final notes = db.notices
        .where((n) => n['user'] == db.session)
        .toList()
        .reversed;
    return [
      BannerArt(
        company,
        'Mis avisos',
        'Novedades de asistencia y cambios de turno.',
      ),
      heading('Actividad'),
      if (db.status(db.me, today()) == 'Sin marcar' &&
          minute() > db.me['start'])
        line('Entrada pendiente', 'Hoy aún no registraste tu entrada.'),
      for (final r in missing)
        line(
          'Salida pendiente',
          '${pretty(r['date'])} · Puedes solicitar una corrección.',
        ),
      for (final n in notes)
        line(n['title'], '${pretty(n['date'])} · ${n['body']}'),
      if (missing.isEmpty &&
          notes.isEmpty &&
          db.status(db.me, today()) != 'Sin marcar')
        const Text('Estás al día.'),
    ];
  }
}
