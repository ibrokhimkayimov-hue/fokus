import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../ui/widgets.dart';

Future<void> saveBackup(BuildContext context) => guarded(context, () async {
  final data = AppScope.read(context).data;
  final path = await FilePicker.saveFile(
    fileName: 'fokus-${dayKey(DateTime.now())}.json',
    bytes: Uint8List.fromList(utf8.encode(data.encode())),
  );
  if (path != null && context.mounted) showNote(context, t('backupSaved'));
});

Future<void> loadBackup(BuildContext context) async {
  if (blockedByStrict(context)) return;
  final app = AppScope.read(context);
  if (app.data.onboarded &&
      !await confirm(context, title: t('backupAsk'), body: t('backupAskBody'), yes: t('continue'), danger: true)) {
    return;
  }
  if (!context.mounted) return;
  await guarded(context, () async {
    final file = await FilePicker.pickFile();
    if (file == null) return;
    try {
      final text = utf8.decode(await file.readAsBytes());
      // A planned block may have started while the file was being chosen.
      if (!context.mounted || blockedByStrict(context)) return;
      await app.importBackup(text);
      if (context.mounted) showNote(context, t('backupLoaded'));
    } on FormatException {
      if (context.mounted) showNote(context, t('backupBad'));
    }
  });
}
