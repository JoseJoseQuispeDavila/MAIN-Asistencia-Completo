part of 'main.dart';

typedef FormBody = List<Widget> Function(BuildContext, StateSetter);

extension _Forms on _HomeState {
  Future<void> editor(
    String title,
    String submit,
    FormBody fields,
    FutureOr<void> Function() commit,
  ) async {
    if (working || editing) return;
    editing = true;
    final key = GlobalKey<FormState>();
    String error = '';
    bool busy = false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Form(
                key: key,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final w in fields(ctx, refresh))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: w,
                      ),
                    if (error.isNotEmpty)
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (!key.currentState!.validate()) return;
                      try {
                        refresh(() => busy = true);
                        await commit();
                        await db.save();
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on FormatException catch (e) {
                        refresh(() {
                          busy = false;
                          error = e.message;
                        });
                      } catch (_) {
                        refresh(() {
                          busy = false;
                          error = 'No se pudo guardar.';
                        });
                      }
                    },
              child: Text(submit),
            ),
          ],
        ),
      ),
    );
    editing = false;
    if (ok == true && mounted) {
      await change(() {}, 'Cambios guardados.');
    }
  }

  Widget field(
    String title,
    String initial,
    ValueChanged<String> set, {
    bool secret = false,
    bool email = false,
    bool numeric = false,
    int? limit,
    int lines = 1,
  }) => TextFormField(
    initialValue: initial,
    onChanged: set,
    obscureText: secret,
    maxLines: lines,
    keyboardType: numeric
        ? TextInputType.number
        : email
        ? TextInputType.emailAddress
        : TextInputType.text,
    decoration: InputDecoration(labelText: title),
    validator: (v) {
      v = v?.trim() ?? '';
      if (v.isEmpty) return 'Completa este campo.';
      if (email && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v)) {
        return 'Ingresa un correo válido.';
      }
      if (secret && v.length < 6) return 'Usa al menos 6 caracteres.';
      if (numeric &&
          (int.tryParse(v) == null ||
              int.parse(v) < 0 ||
              int.parse(v) > (limit ?? 999))) {
        return 'Usa un número de 0 a $limit.';
      }
      return null;
    },
  );
  Widget hour(
    BuildContext ctx,
    String label,
    int value,
    ValueChanged<int> set,
  ) => OutlinedButton.icon(
    icon: const Icon(Icons.schedule),
    label: Text('$label · ${clock(value)}'),
    onPressed: () async {
      final t = await showTimePicker(
        context: ctx,
        initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
      );
      if (t != null && ctx.mounted) set(t.hour * 60 + t.minute);
    },
  );
  Future<void> account({RowData? existing, bool company = false}) async {
    String name = existing?['name'] ?? '',
        email = existing?['email'] ?? '',
        password = '',
        orgName = '',
        area = existing?['area'] ?? 'Operaciones',
        site = existing?['site'] ?? 'Cusco',
        tol = '${existing?['tol'] ?? 10}',
        rest = '${existing?['rest'] ?? 60}';
    int start = existing?['start'] ?? 540, end = existing?['end'] ?? 1080;
    bool active = existing?['active'] ?? true;
    final days = List<int>.from(existing?['days'] ?? [1, 2, 3, 4, 5]);
    const labels = ['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sá', 'Do'];
    await editor(
      company
          ? 'Crear empresa'
          : existing == null
          ? 'Registrar personal'
          : 'Editar cuenta y turno',
      'Guardar',
      (ctx, s) => [
        if (company) field('Nombre de la empresa', orgName, (v) => orgName = v),
        field(
          company ? 'Nombre del encargado' : 'Nombre completo',
          name,
          (v) => name = v,
        ),
        if (existing == null) ...[
          field('Correo de acceso', email, (v) => email = v, email: true),
          field(
            'Contraseña inicial',
            password,
            (v) => password = v,
            secret: true,
          ),
        ] else
          Text(email),
        if (!company) ...[
          field('Área', area, (v) => area = v),
          field('Sede', site, (v) => site = v),
          hour(ctx, 'Inicio del turno', start, (v) => s(() => start = v)),
          hour(ctx, 'Fin del turno', end, (v) => s(() => end = v)),
          field(
            'Tolerancia (min)',
            tol,
            (v) => tol = v,
            numeric: true,
            limit: 180,
          ),
          field(
            'Descanso (min)',
            rest,
            (v) => rest = v,
            numeric: true,
            limit: 360,
          ),
          const Text('Días del turno'),
          Wrap(
            spacing: 4,
            children: [
              for (int i = 1; i <= 7; i++)
                FilterChip(
                  label: Text(labels[i - 1]),
                  selected: days.contains(i),
                  onSelected: (v) => s(() {
                    if (v) {
                      days.add(i);
                    } else {
                      days.remove(i);
                    }
                  }),
                ),
            ],
          ),
          if (existing != null)
            SwitchListTile(
              title: const Text('Cuenta activa'),
              value: active,
              onChanged: (v) => s(() => active = v),
            ),
        ],
      ],
      () async {
        if (company) {
          final id = uid();
          final row = db.add(name, email, password, 'Encargado', id);
          await db.provision(row, password);
          db.orgs.add({'id': id, 'name': orgName.trim()});
          return;
        }
        if (end <= start || int.parse(rest) >= end - start || days.isEmpty) {
          throw const FormatException(
            'Revisa el turno, su descanso y los días seleccionados.',
          );
        }
        if (existing == null) {
          final row = db.add(
            name,
            email,
            password,
            'Personal',
            db.org,
            area: area.trim(),
            site: site.trim(),
            start: start,
            end: end,
            tolerance: int.parse(tol),
            rest: int.parse(rest),
            days: days,
          );
          await db.provision(row, password);
        } else {
          existing.addAll({
            'name': name.trim(),
            'area': area.trim(),
            'site': site.trim(),
            'start': start,
            'end': end,
            'days': days,
            'tol': int.parse(tol),
            'rest': int.parse(rest),
            'active': active,
          });
          db.notify(
            existing['id'],
            'Cuenta y turno actualizados',
            'Turno de ${clock(start)} a ${clock(end)}. Revisa tus próximos días.',
          );
        }
      },
    );
  }

  Future<void> newRequest() async {
    String type = 'Corrección', which = 'out', reason = '';
    DateTime date = DateTime.now();
    int time = minute();
    await editor(
      'Nueva solicitud',
      'Enviar',
      (ctx, s) => [
        DropdownButtonFormField(
          initialValue: type,
          decoration: const InputDecoration(labelText: 'Tipo de solicitud'),
          items: [
            for (final t in ['Corrección', 'Permiso', 'Justificación'])
              DropdownMenuItem(value: t, child: Text(t)),
          ],
          onChanged: (v) => s(() => type = v!),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(pretty(day(date))),
          onPressed: () async {
            final d = await showDatePicker(
              context: ctx,
              initialDate: date,
              firstDate: DateTime(2020),
              lastDate: DateTime(DateTime.now().year + 2),
            );
            if (d != null && ctx.mounted) s(() => date = d);
          },
        ),
        if (type == 'Corrección') ...[
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'in', label: Text('Entrada')),
              ButtonSegment(value: 'out', label: Text('Salida')),
            ],
            selected: {which},
            onSelectionChanged: (v) => s(() => which = v.first),
          ),
          hour(ctx, 'Hora propuesta', time, (v) => s(() => time = v)),
        ],
        field('Motivo', reason, (v) => reason = v, lines: 2),
      ],
      () => db.request(type, day(date), which, time, reason.trim()),
    );
  }

  Future<void> review(RowData q) async {
    bool yes = true;
    String reason = '';
    await editor(
      'Resolver solicitud',
      'Confirmar',
      (ctx, s) => [
        Text('${person(q['user'])} · ${pretty(q['date'])}'),
        Text(q['reason']),
        if (q['type'] == 'Corrección')
          Text(
            '${q['field'] == 'out' ? 'Salida' : 'Entrada'} propuesta: ${clock(q['time'])}',
          ),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Aprobar')),
            ButtonSegment(value: false, label: Text('Rechazar')),
          ],
          selected: {yes},
          onSelectionChanged: (v) => s(() => yes = v.first),
        ),
        field('Motivo de la decisión', reason, (v) => reason = v, lines: 2),
      ],
      () => db.resolve(q, yes, reason.trim()),
    );
  }
}
