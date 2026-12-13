import 'package:intl/intl.dart';

class NoteTemplate {
  final String id;
  final String title;
  final String subtitle;
  final String tag;
  final String category;
  final String defaultTitle;
  final String body;

  const NoteTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.category,
    required this.defaultTitle,
    required this.body,
  });
}

List<NoteTemplate> getBuiltInNoteTemplates() {
  final today = DateFormat('MMM d, yyyy').format(DateTime.now());
  return [
    NoteTemplate(
      id: 'daily_reflection',
      title: 'Daily Reflection',
      subtitle: 'Priorities, wins, and end-of-day clarity',
      tag: 'DAILY',
      category: 'Ideas',
      defaultTitle: 'Daily Note — $today',
      body: '''# Daily Reflection ($today)

## Top 3 Priorities
- [ ] 
- [ ] 
- [ ] 

## Notes & Observations


## Wins & Gratitude
- 
''',
    ),
    NoteTemplate(
      id: 'meeting_minutes',
      title: 'Meeting Minutes',
      subtitle: 'Agenda, attendees, decisions, and next steps',
      tag: 'MEETING',
      category: 'Meetings',
      defaultTitle: 'Meeting Notes — $today',
      body: '''# Meeting Minutes ($today)

**Attendees:** 

## Agenda
- 

## Key Decisions
- 

## Action Items
- [ ] [Owner] 
''',
    ),
    NoteTemplate(
      id: 'decision_memo',
      title: 'Decision Memo',
      subtitle: 'Context, options considered, and final call',
      tag: 'DECISION',
      category: 'Architecture',
      defaultTitle: 'Decision Memo — $today',
      body: '''# Decision Memo

## Context & Problem


## Options Considered
1. **Option A:** 
2. **Option B:** 

## Decision & Rationale


## Follow-up
- [ ] 
''',
    ),
    NoteTemplate(
      id: 'project_brief',
      title: 'Project Brief',
      subtitle: 'Goal, scope, milestones, and risks',
      tag: 'PROJECT',
      category: 'Architecture',
      defaultTitle: 'Project Brief — $today',
      body: '''# Project Brief

## Objective


## Scope & Deliverables
- 

## Milestones
- [ ] Phase 1: 
- [ ] Phase 2: 

## Open Questions
- 
''',
    ),
  ];
}
