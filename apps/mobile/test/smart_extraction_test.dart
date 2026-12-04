import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindora_mobile/core/models/note_model.dart';
import 'package:mindora_mobile/core/network/api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Smart Task & Document Extraction', () {
    test('extracts tasks, deadlines, priorities, and people from prose', () async {
      const note =
          'Need to email Sarah tomorrow about the Q4 budget urgent, buy coffee beans, and schedule a Friday review with Alex.\n- [x] Already finished item';
      final res = await ApiClient.instance.extractContext(note);

      final tasks = (res['tasks'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(tasks.length, 3);
      expect(tasks.any((t) => t['title'].toString().contains('Email Sarah')), isTrue);
      expect(tasks.any((t) => t['taskType'] == 'PURCHASE'), isTrue);
      expect(tasks.first['priority'], 'HIGH');
      expect((res['deadlines'] as List).isNotEmpty, isTrue);
      expect((res['people'] as List), containsAll(['Sarah', 'Alex']));
    });

    test('extractSmartDocument parses recipe ingredients and prep/cook steps', () async {
      const recipe = '''
Classic Pancakes
2 cups flour
1 tbsp sugar
1. Mix the dry ingredients in a bowl.
2. Cook on a hot griddle for 3 minutes.
''';
      final res = await ApiClient.instance.extractSmartDocument(recipe);
      expect(res['isRecipe'], isTrue);
      expect((res['ingredients'] as List).length, 2);
      expect((res['prepTasks'] as List).isNotEmpty, isTrue);
      expect((res['cookingTasks'] as List).isNotEmpty, isTrue);
    });

    test('askNotes ranks title matches higher than body-only matches', () async {
      const notes = [
        NoteModel(
          id: '1',
          title: 'Random thoughts',
          content: 'Mentioned budget once in passing.',
          snippet: '',
          date: 'Today',
          category: 'General',
          tag: 'NOTE',
          tagColor: Colors.indigo,
          icon: Icons.description_outlined,
        ),
        NoteModel(
          id: '2',
          title: 'Q4 Budget Plan',
          content: 'Detailed Q4 budget breakdown and approval targets.',
          snippet: '',
          date: 'Today',
          category: 'Work',
          tag: 'NOTE',
          tagColor: Colors.indigo,
          icon: Icons.description_outlined,
        ),
      ];

      final res = await ApiClient.instance.askNotes('Q4 budget', notes);
      final cited = (res['citedNoteIds'] as List).cast<String>();
      expect(cited.first, '2');
    });
  });
}
