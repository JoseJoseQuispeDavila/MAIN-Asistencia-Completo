import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:main_asistencia/main.dart';
import 'package:main_asistencia/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Ledger db;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = Ledger(await SharedPreferences.getInstance())..load();
  });
  test('Alta, marcaciones, corrección, auditoría y persistencia', () async {
    db.login('admin@main.demo', demoPass);
    final u = db.add(
      'Elena',
      'elena@test.demo',
      'Prueba123',
      'Personal',
      db.org,
    );
    db.login(u['email'], 'Prueba123');
    db.mark('Marcar entrada');
    db.mark('Iniciar descanso');
    db.mark('Fin del descanso');
    db.request('Corrección', today(), 'out', minute(), 'Olvidé marcar.');
    db.login('admin@main.demo', demoPass);
    final q = db.inbox.single;
    db.resolve(q, true, 'Validado con la trabajadora.');
    expect(q['reviewer'], 'Valeria Rojas');
    db.dark = true;
    await db.save();
    final copy = Ledger(db.prefs)..load();
    copy.login(u['email'], 'Prueba123');
    expect(copy.find(u['id'], today())!['out'], isA<int>());
    expect(copy.dark, true);
    expect(copy.notices.last['user'], u['id']);
  });
  test('Aislamiento, rechazo y validación cronológica', () {
    db.login('ana@main.demo', demoPass);
    final date = day(DateTime.now().subtract(const Duration(days: 1)));
    db.request('Corrección', date, 'out', 400, 'Hora incorrecta');
    db.login('admin@main.demo', demoPass);
    final q = db.inbox.single;
    expect(() => db.resolve(q, true, 'Revisión'), throwsFormatException);
    expect(q['status'], 'Pendiente');
    db.resolve(q, false, 'La salida precede a la entrada.');
    expect(db.find(q['user'], date)!['out'], isNull);
    db.add('Otro', 'otro@main.demo', demoPass, 'Encargado', 'otra');
    db.login('otro@main.demo', demoPass);
    expect(db.staff, isEmpty);
    expect(db.inbox, isEmpty);
  });
  testWidgets('Accesos, paneles, tema y marcación desde el celular', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MainApp(db));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Modo oscuro'));
    await tester.pumpAndSettle();
    expect(db.dark, true);
    await tester.ensureVisible(find.text('Accesos de demo'));
    await tester.tap(find.text('Accesos de demo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Personal'));
    await tester.tap(find.text('Personal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar entrada'));
    await tester.pumpAndSettle();
    expect(find.text('Marcar salida'), findsOneWidget);
    for (final page in ['Historial', 'Solicitudes', 'Avisos']) {
      await tester.tap(find.text(page).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Accesos de demo'));
    await tester.tap(find.text('Accesos de demo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Encargado'));
    await tester.tap(find.text('Encargado'));
    await tester.pumpAndSettle();
    for (final page in ['Personal', 'Solicitudes', 'Reportes']) {
      await tester.tap(find.text(page).last);
      await tester.pumpAndSettle();
    }
    expect(find.text('Descargar Excel'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Accesos de demo'));
    await tester.tap(find.text('Accesos de demo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ActionChip, 'MAIN'));
    await tester.tap(find.widgetWithText(ActionChip, 'MAIN'));
    await tester.pumpAndSettle();
    expect(find.text('Crear empresa y encargado'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'El encargado filtra asistencia y busca por nombre, área o sede',
    (tester) async {
      db.login('admin@main.demo', demoPass);
      await tester.pumpWidget(MainApp(db));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tardanzas (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Lucía Ramos'), findsOneWidget);
      expect(find.text('Mateo Cruz'), findsNothing);
      await tester.tap(find.text('Personal').last);
      await tester.pumpAndSettle();
      final search = find.byType(TextField);
      await tester.enterText(search, 'lucia cusco');
      await tester.pumpAndSettle();
      expect(find.text('Lucía Ramos'), findsOneWidget);
      expect(find.text('Ana Flores'), findsNothing);
      await tester.enterText(search, 'Diseño');
      await tester.pumpAndSettle();
      expect(find.text('Ana Flores'), findsOneWidget);
      await tester.tap(find.byTooltip('Limpiar búsqueda'));
      await tester.pumpAndSettle();
      expect(find.text('Mateo Cruz'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
