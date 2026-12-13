# VyNotes — All-Features Improvement Plan

**Author:** `@researcher`  
**Scope:** All 15 mobile feature modules (`apps/mobile/lib/features/**`) + shared core helpers (`core/widgets/audio_playback_bar.dart`, `core/storage/local_storage_service.dart`, `core/providers/app_state_providers.dart`).  
**Goal:** Resolve real-world user pain points surfaced from industry research (Markdown/notes apps, Otter/Granola/Apple Voice Memos, Todoist/Things 3/TickTick, Notion AI/Obsidian, and subscription/sync trust) in 3 clean, non-breaking implementation batches.

---

## Real-World User Pain Points Driving This Plan

1. **Notes & Markdown:** Accidental text loss on mobile (no undo/redo), no built-in templates, slow/basic search without sorting, and lack of clean `.md` export.
2. **Voice & Meeting Capture:** Missing playback speed (`1.0x–2.0x`) and `±15s` skip controls, no pause/resume on voice capture, hard-to-audit transcripts without clickable timestamped bookmarks or transcript search, and no 1-tap clean minutes export.
3. **Tasks, Reminders & Projects:** "Overdue guilt pile" with no bulk reschedule, missing swipe-to-complete/delete + Undo on tasks, rigid task creation without priority/due-date chips, and no quick-add scoped to a project.
4. **AI Chat & Knowledge Graph:** Hardcoded confidence strings (`97.8% GROUNDED`) that erode trust, no prompt presets or "Save Answer as Note", and knowledge graphs that act as static visualizations without node search or zoom-to-fit.
5. **Sync, Backup, Auth & Paywall Trust:** No visible last-synced timestamp or Markdown bulk export, opaque paywalls without a "Free Forever" reassurance row, and missing password-visibility / local-first clarity on Auth.

---

## Batch 1 (`mobile-capture`): `home`, `notes`, `voice`, `meeting` (+ `audio_playback_bar.dart`)

### 1.1 `home/` (`home_screen.dart`, `quick_capture_bar.dart`, `recent_notes_list.dart`)
- **Daily Note / Template Quick-Launch:** Add a compact `"Today's Note"` or `"Templates"` action in `quick_capture_bar.dart` / quick-capture sheet so users can start a structured note in 1 tap.
- **Sync & Offline Status Clarity:** Display a subtle, non-intrusive status chip in the Home header (`Local-first • Synced` / `Offline mode`) backed by `cloudSyncProvider`.
- **Greeting & Empty-State Polish:** Ensure first-run empty states guide users to their first capture in <0.5s with zero clutter.

### 1.2 `notes/` (`notes_screen.dart`, `note_editor_screen.dart`, `ai_extract_sheet.dart`)
- **Editor Undo / Redo & Word Count (`note_editor_screen.dart`):**
  - Wire Flutter's built-in `UndoHistoryController` on the note body `TextField` with Undo/Redo icon buttons in the editor toolbar.
  - Add a subtle live footer/header pill showing **word count & estimated read time** (using `AppTheme.monoStyle`).
- **Quick Markdown Formatting Bar (`note_editor_screen.dart`):**
  - Add a compact, keyboard-accessory-style formatting strip (`H1`, `Bold`, `Bullet`, `Checklist`, `Code`) that inserts Markdown syntax at the cursor without leaving the keyboard.
- **Built-in Note Templates (`note_editor_screen.dart` / `notes_screen.dart`):**
  - Provide 4 zero-config templates (*Daily Reflection*, *Meeting Minutes*, *Decision Memo*, *Project Brief*) accessible when creating a new note.
- **1-Tap Markdown (`.md`) Export (`note_editor_screen.dart`):**
  - Add `"Export as Markdown (.md)"` using `share_plus` (already in `pubspec.yaml`), formatting title, tags, date, and body cleanly.
- **Notes Search, Sort & Undo Delete (`notes_screen.dart`):**
  - Add a sort toggle (`Newest`, `Pinned First`, `A–Z`) and a `"Pinned"` filter chip.
  - Replace/augment destructive delete with an **Undo SnackBar** (`5s` restore window) so accidental swipes/deletes are recoverable.

### 1.3 `voice/` (`voice_capture_sheet.dart`) & `core/widgets/audio_playback_bar.dart`
- **Playback Speed & `±15s` Skip (`audio_playback_bar.dart`):**
  - Add a cycling speed pill (`1.0×` → `1.25×` → `1.5×` → `2.0×`) calling `AudioPlayer.setPlaybackRate(...)`.
  - Add `-15s` and `+15s` seek buttons alongside play/pause for effortless audio auditing.
- **Pause / Resume & Offline Safety Net (`voice_capture_sheet.dart`):**
  - Support pause/resume during recording (if `AudioService` supports it, or clean segmented state) and show a clear elapsed timer + mic level feedback.
  - Ensure users can **save raw audio + local note immediately** even if offline or if AI transcription fails—never lose a recording.

### 1.4 `meeting/` (`meeting_mode_screen.dart`)
- **Interactive Timestamped Bookmarks:**
  - Store actual timestamp offsets (`Duration`) when bookmarking during a meeting, and render them as tappable chips in the review view so users can jump straight to key moments.
- **Transcript Search & Speaker Filter:**
  - Add a compact search bar / speaker-chip filter in the meeting transcript view to quickly find what a specific speaker said.
- **1-Tap Clean Minutes Export:**
  - Add `"Share Minutes (.md)"` exporting structured Markdown (title, date, participants, summary, action items, and speaker-attributed transcript) via `share_plus`.

---

## Batch 2 (`mobile-organize`): `tasks`, `reminders`, `projects`, `graph`, `briefing`, `ai_assistant`

### 2.1 `tasks/` (`tasks_screen.dart`, `smart_lists_view.dart`)
- **Swipe-to-Complete & Swipe-to-Delete with Undo (`tasks_screen.dart`):**
  - Wrap task rows in `Dismissible` (right-swipe = complete with `HapticFeedback.lightImpact()`, left-swipe = delete with `Undo` SnackBar).
- **Task Search & Inline Priority / Due-Date Picker (`tasks_screen.dart`):**
  - Add a compact search bar in `TasksScreen` and priority (`Low` / `Medium` / `High`) + quick due-date chips (`Today`, `Tomorrow`, `This Week`) in the add-task sheet instead of hardcoding `medium` / `Today`.
- **Smart List Presets (`smart_lists_view.dart`):**
  - Add 1-tap preset chips (*High Priority*, *Due Today*, *AI Extracted*) above the custom Smart List prompt so users don't face a blank input.

### 2.2 `reminders/` (`reminders_screen.dart`)
- **Bulk "Reschedule Overdue to Today" (`reminders_screen.dart`):**
  - In the `Overdue` tab, add a clean banner/button (`"Move all to Today"`) to cure the "Overdue Guilt Pile" in 1 tap.
- **Quick-Tap Time Chips (`reminders_screen.dart`):**
  - Add quick-pick chips (`In 30m`, `Tonight 6 PM`, `Tomorrow 9 AM`, `Next Monday`) in the create-reminder modal alongside the date/time pickers.

### 2.3 `projects/` (`project_detail_screen.dart`)
- **Project Progress & Scoped Quick-Add:**
  - Show a clean completion progress bar (`X of Y tasks done`) and add 1-tap `"New Note in Project"` / `"New Task in Project"` actions right inside `ProjectDetailScreen`.

### 2.4 `graph/` (`knowledge_graph_screen.dart`)
- **Node Search & Zoom-to-Fit:**
  - Add a compact search field to highlight/focus matching nodes (solving the "unreadable hairball" problem) and a `"Reset View"` (`InteractiveViewer` / transform reset) icon button.
- **Actionable Node Sheet:**
  - When a node is selected, show its connected neighbors as tappable chips + an `"Open Note"` button to navigate directly.

### 2.5 `briefing/` (`daily_briefing_dialog.dart`)
- **Interactive Briefing & Share:**
  - Allow tapping pending tasks inside the Daily Briefing to mark them complete on the spot, and add a `"Copy Brief"` button.
  - When no notes exist yet, show a warm 1-tap `"Start Morning Note"` CTA.

### 2.6 `ai_assistant/` (`ask_notes_screen.dart`)
- **Honest Grounding Labels (Remove Hardcoded `97.8%`):**
  - Replace hardcoded `'97.8% GROUNDED'` with honest, verifiable badges: `'Grounded in ${sources.length} note(s)'` when sources exist, or `'General response (no matching notes)'` when empty.
- **Prompt Presets & "Save as Note":**
  - Add horizontal prompt preset chips (*"Summarize my week"*, *"Open action items"*, *"Recent decisions"*) in the empty/start state.
  - Add a `"Save to Notes"` icon button on every assistant response to turn any synthesis into a permanent `NoteModel` in 1 tap.

---

## Batch 3 (`mobile-account`): `auth`, `paywall`, `settings`, `notifications`, `ads`

### 3.1 `auth/` (`auth_screen.dart`)
- **Password Visibility Toggle & Inline Validation:**
  - Add show/hide password eye icon on password fields and clear inline validation messages.
- **Local-First Trust Reassurance:**
  - Add a subtle, honest footer note on Guest / Sign-In: *"Your notes stay stored locally on your device. Sign in only when you want cloud sync."*

### 3.2 `paywall/` (`paywall_screen.dart`)
- **Transparent "Free Forever" Comparison:**
  - Add a concise `"Included Free Forever"` card/row (Local notes, Markdown export, Tasks & Reminders, Offline access) alongside Pro benefits to eliminate subscription-fatigue distrust.
- **Clear Trial & Cancel Disclosure:**
  - Keep the trial disclosure prominent and readable above the primary CTA.

### 3.3 `settings/` (`settings_screen.dart`, `cloud_sync_screen.dart`, `account_profile_screen.dart`, `devices_screen.dart`)
- **Bulk Markdown Export (`settings_screen.dart` & `cloud_sync_screen.dart`):**
  - Add `"Export All Notes (.md)"` alongside JSON backup so users have true plain-text portability without lock-in.
- **Last-Synced Timestamp & Sync Transparency (`cloud_sync_screen.dart`):**
  - Display the last successful sync timestamp and pending queue count clearly, with a plain-English note on how local edits are preserved.

### 3.4 `notifications/` (`notifications_screen.dart`)
- **Swipe-to-Dismiss & Clear Read:**
  - Wrap notification items in `Dismissible` and add a `"Clear Read"` action in the header when read notifications exist.

### 3.5 `ads/` (`ad_banner_widget.dart`, `native_ad_card.dart`)
- **Zero Layout Shift & Clean Suppression:**
  - Ensure ad containers reserve a fixed height when loading/active, collapse cleanly to `SizedBox.shrink()` when `adSuppressionProvider` is `true` or `isPro` is `true`, and keep `"Remove Ads"` CTA restrained using `EditorialBadge` / `PressableScale`.

---

## Verification Guardrails (All Batches)
- Preserve all existing widget/unit tests (`54/54` passing) — do not remove existing icon/text hooks that tests depend on without coordinating with `@verifier`.
- Keep all new copy aligned with the **VyNotes Editorial Calm** voice (no neon glows, no cyberpunk tokens, no AI jargon).
- Run `flutter analyze` and relevant `flutter test` targets after each batch.
