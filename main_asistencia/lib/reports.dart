part of 'main.dart';

class Reports extends StatefulWidget {
  final Ledger db;
  const Reports(this.db, {super.key});
  @override
  State<Reports> createState() => _ReportsState();
}

class _ReportsState extends State<Reports> {
  String area = '', worker = '';
  DateTime start = DateUtils.dateOnly(DateTime.now()),
      end = DateUtils.dateOnly(DateTime.now());
  List<List<String>> get rows {
    final db = widget.db;
    final result = <List<String>>[];
    for (
      var d = start;
      !d.isAfter(end);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      final date = day(d);
      for (final u in db.staff) {
        if ((worker != '' && u['id'] != worker) ||
            (area != '' && u['area'] != area)) {
          continue;
        }
        final r = db.find(u['id'], date);
        if (r == null &&
            (date.compareTo(u['since']) < 0 || u['active'] == false)) {
          continue;
        }
        result.add([
          date,
          u['name'],
          u['area'],
          u['site'],
          db.status(u, date),
          r?['in'] == null ? '' : clock(r!['in']),
          r?['out'] == null ? '' : clock(r!['out']),
          r == null ? '0' : '${db.late(r)}',
          r?['out'] == null ? '' : '${db.worked(r!)}',
        ]);
      }
    }
    return result;
  }

  Future<void> export() async {
    final book = xl.Excel.createExcel();
    final sheet = book['Asistencia'];
    book.delete('Sheet1');
    for (final row in [
      [
        'Fecha',
        'Personal',
        'Área',
        'Sede',
        'Estado',
        'Entrada',
        'Salida',
        'Tardanza (min)',
        'Tiempo neto (min)',
      ],
      ...rows,
    ]) {
      sheet.appendRow([for (final v in row) xl.TextCellValue(v)]);
    }
    for (int i = 0; i < 9; i++) {
      sheet.setColumnWidth(i, i == 1 ? 27 : 20);
    }
    try {
      final uri = await FilePicker.saveFile(
        fileName: 'MAIN_Asistencia_${day(start)}_${day(end)}.xlsx',
        bytes: Uint8List.fromList(book.encode()!),
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (mounted && uri != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Reporte exportado.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar el Excel.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = widget.db;
    final result = rows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const BannerArt(
          'Control de asistencia',
          'Reportes',
          'Consulta y descarga las marcaciones del equipo.',
        ),
        heading('Filtros'),
        Panel(
          Column(
            children: [
              DropdownButtonFormField(
                initialValue: area,
                decoration: const InputDecoration(labelText: 'Área'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Todas las áreas'),
                  ),
                  for (final a
                      in db.staff.map((u) => u['area'] as String).toSet())
                    DropdownMenuItem(value: a, child: Text(a)),
                ],
                onChanged: (v) => setState(() {
                  area = v!;
                  worker = '';
                }),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField(
                key: ValueKey(area),
                initialValue: worker,
                decoration: const InputDecoration(labelText: 'Trabajador'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Todo el personal'),
                  ),
                  for (final u in db.staff.where(
                    (u) => area == '' || u['area'] == area,
                  ))
                    DropdownMenuItem(
                      value: u['id'] as String,
                      child: Text(u['name']),
                    ),
                ],
                onChanged: (v) => setState(() => worker = v!),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.date_range),
                label: Text('${pretty(day(start))} – ${pretty(day(end))}'),
                onPressed: () async {
                  final r = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                    initialDateRange: DateTimeRange(start: start, end: end),
                  );
                  if (r != null) {
                    setState(() {
                      start = r.start;
                      end = r.end;
                    });
                  }
                },
              ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: result.isEmpty ? null : export,
          icon: const Icon(Icons.download_outlined),
          label: const Text('Descargar Excel'),
        ),
        heading('Resultados (${result.length})'),
        for (final r in result.take(80))
          line(
            r[1],
            '${pretty(r[0])} · ${r[4]}\nEntrada ${r[5].isEmpty ? '—' : r[5]} · Salida ${r[6].isEmpty ? '—' : r[6]}',
          ),
        if (result.isEmpty) const Text('Sin registros para estos filtros.'),
        if (result.length > 80)
          const Text('El Excel incluye todos los resultados.'),
      ],
    );
  }
}
