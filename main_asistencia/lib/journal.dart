import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import 'design.dart';
import 'store.dart';

class Journal extends StatefulWidget {
  const Journal(this.db, {super.key});
  final Ledger db;
  @override
  State<Journal> createState() => _JournalState();
}

class _JournalState extends State<Journal> {
  final note = TextEditingController();
  Uint8List? photo;
  String? location;
  bool busy = false;
  List<RowData> entries = [];

  @override
  void initState() {
    super.initState();
    unawaited(loadEntries());
  }

  Future<void> loadEntries() => perform(() async {
    entries = await widget.db.journalEntries();
  });
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> perform(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message
                  : 'Operación interrumpida. Puedes volver a intentarlo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const FormatException(
        'Activa la ubicación del dispositivo para adjuntarla.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever ||
        permission == LocationPermission.denied) {
      throw const FormatException(
        'Puedes habilitar la ubicación en los permisos de la app o guardar solo la nota.',
      );
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings:
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(
              forceLocationManager: true,
              accuracy: LocationAccuracy.high,
              timeLimit: const Duration(seconds: 25),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 25),
            ),
    );
    location =
        '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';
  }

  Future<void> capture() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 960,
      maxHeight: 960,
      imageQuality: 68,
    );
    if (file == null) return;
    if (await file.length() > 700000) {
      throw const FormatException(
        'La foto supera el tamaño permitido. Prueba con otra toma.',
      );
    }
    photo = await file.readAsBytes();
  }

  Future<void> save() async {
    final body = note.text.trim();
    if (body.isEmpty) {
      throw const FormatException('Escribe una nota antes de guardar.');
    }
    final now = DateTime.now();
    final item = {
      'body': body,
      'date': now.toIso8601String(),
      'location': location,
      'photo': photo == null ? null : base64Encode(photo!),
    };
    await widget.db.writeJournal(item);
    entries = [item, ...entries];
    if (!mounted) return;
    note.clear();
    photo = null;
    location = null;
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi diario'),
        actions: [
          if (widget.db.connected)
            IconButton(
              onPressed: busy ? null : loadEntries,
              icon: const Icon(Icons.sync),
              tooltip: 'Actualizar diario',
            ),
        ],
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: entries.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BannerArt(
                    widget.db.me['site'],
                    'Diario de campo',
                    widget.db.me['name'],
                  ),
                  heading('Nueva entrada'),
                  Panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: note,
                          enabled: !busy,
                          minLines: 2,
                          maxLines: 5,
                          maxLength: 1200,
                          decoration: const InputDecoration(
                            hintText: '¿Qué ocurrió en tu jornada?',
                          ),
                        ),
                        if (photo != null)
                          Image.memory(
                            photo!,
                            height: 130,
                            fit: BoxFit.contain,
                          ),
                        if (location != null) Text(location!),
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.photo_camera_outlined),
                              label: Text(
                                photo == null ? 'Tomar foto' : 'Quitar foto',
                              ),
                              onPressed: busy
                                  ? null
                                  : () => perform(() async {
                                      if (photo == null) {
                                        await capture();
                                      } else {
                                        photo = null;
                                      }
                                    }),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.location_on_outlined),
                              label: Text(
                                location == null
                                    ? 'Ubicación'
                                    : 'Quitar ubicación',
                              ),
                              onPressed: busy
                                  ? null
                                  : () => perform(() async {
                                      if (location == null) {
                                        await locate();
                                      } else {
                                        location = null;
                                      }
                                    }),
                            ),
                          ],
                        ),
                        FilledButton(
                          onPressed: busy ? null : () => perform(save),
                          child: Text(busy ? 'Procesando…' : 'Guardar entrada'),
                        ),
                      ],
                    ),
                  ),
                  heading('Mis entradas'),
                  if (!busy && entries.isEmpty)
                    const Text('Tus notas aparecerán aquí.'),
                ],
              );
            }
            final item = entries[index - 1];
            final date = DateTime.parse(item['date']);
            return Panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${pretty(day(date))} · ${clock(date.hour * 60 + date.minute)}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(item['body']),
                  if (item['photo'] != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Image.memory(
                        base64Decode(item['photo']),
                        height: 160,
                      ),
                    ),
                  if (item['location'] != null)
                    Text('Ubicación · ${item['location']}'),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
