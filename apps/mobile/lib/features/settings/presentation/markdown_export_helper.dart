import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/models/note_model.dart';

/// Formats all local [notes] into a clean Markdown document and opens the
/// system share sheet.
Future<void> exportAllNotesAsMarkdown(
  BuildContext context,
  List<NoteModel> notes,
) async {
  if (notes.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No notes available to export yet.')),
      );
    }
    return;
  }

  final buffer = StringBuffer()
    ..writeln('# VyNotes Export')
    ..writeln()
    ..writeln('Exported ${notes.length} note${notes.length == 1 ? '' : 's'}')
    ..writeln();

  for (final note in notes) {
    buffer
      ..writeln('---')
      ..writeln()
      ..writeln('## ${note.title.isNotEmpty ? note.title : 'Untitled Note'}')
      ..writeln(
        '*Date:* ${note.date} • *Category:* ${note.category}'
        '${note.tag.isNotEmpty ? ' • *Tag:* #${note.tag}' : ''}',
      )
      ..writeln()
      ..writeln(note.content.trim())
      ..writeln();
  }

  await Share.share(
    buffer.toString(),
    subject: 'VyNotes Markdown Export (${notes.length} notes)',
  );
}
