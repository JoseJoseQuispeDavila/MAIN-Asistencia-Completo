import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:main_asistencia/journal.dart';
import 'package:main_asistencia/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('La nota persiste y solo se muestra a su autor', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ledger = Ledger(prefs)..load();
    ledger.login('ana@main.demo', demoPass);
    await ledger.save();
    await tester.pumpWidget(MaterialApp(home: Journal(ledger)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Inventario revisado');
    final save = find.text('Guardar entrada');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    final restored = Ledger(prefs)..load();
    await tester.pumpWidget(MaterialApp(home: Journal(restored)));
    await tester.pumpAndSettle();
    expect(find.text('Inventario revisado'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    restored.login('mateo@main.demo', demoPass);
    await tester.pumpWidget(MaterialApp(home: Journal(restored)));
    await tester.pumpAndSettle();
    expect(find.text('Inventario revisado'), findsNothing);
  });
}
