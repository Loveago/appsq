# VyNotes — Full Rebrand, UI/UX & Motion Specification

**Status:** Approved Architecture Blueprint  
**Brand Name:** **VyNotes** *(retiring legacy "Mindora" references across web, admin, and config)*  
**Design Philosophy:** **Editorial Calm & Tactile Precision** (inspired by Craft, Bear, Things 3, Capacities, Apple Journal, and Linear)

---

## 1. Brand Identity & Anti-AI-Slop Manifesto

### Brand Consolidation
- **Primary Brand:** `VyNotes` (tagline: *"Your calm, connected workspace."*).
- **Retire Legacy Names:** Replace `"Mindora"`, `"Mindora Admin Console"`, and `"mindora_mobile"` in user-facing titles, `web/index.html`, `web/manifest.json`, `apps/admin/src/app/layout.tsx`, and `apps/admin/src/app/page.tsx`. *(Keep internal storage/DB migration keys backward-compatible where needed so existing user data is preserved.)*

### Anti-"AI Slop" Rules (Mandatory Across All Screens)
1. **No Performative AI Chrome:** Ban generic purple-to-pink gradients (`#8B5CF6 → #EC4899`), glowing `RadialGradient` blobs, colored neon `BoxShadow` glows, and `Icons.psychology_rounded` brain icons everywhere.
2. **Human-Centered Copy:**
   - Replace *"neural RAG indexing"* → *"Instant semantic search"*
   - Replace *"neural links"* → *"Connected notes"*
   - Replace *"Unlimited Neural Audio Recordings"* → *"Unlimited voice & meeting notes"*
   - Replace *"RAG Grounded Intelligence"* → *"Grounded answers from your notes"*
   - Replace *"PRO"* neon gradient pills → Crisp matte indigo (`#5E6AD2`) or warm obsidian tonal badges.
3. **Quiet, Summoned AI:** AI tools appear contextually inline or in calm bottom sheets—never shouting with flashing badges.
4. **Adaptive Light & Dark Parity:** Full support for **Warm Editorial Paper** (Light) and **Refined Obsidian** (Dark) via `Theme.of(context)`—never hardcode `AppColors.darkBackground` or `Colors.white` inside feature screens.

---

## 2. App Icon & Brand Mark ("The Folded Folio")

### Visual Concept
- **Canvas:** `1024×1024px` continuous-curvature squircle, deep matte obsidian (`#0A0A0C` → `#14161D`) with a subtle 12 o'clock top-edge specular highlight.
- **Foreground Mark:** A tactile warm-alabaster (`#FAF9F6`) folded folio sheet with a crisp folded top-right corner, three minimal typographic ink-lines, and a restrained Editorial Indigo (`#5E6AD2`) vertical bookmark ribbon accent.
- **Scale Resilience:** Crisp and unmistakable from `1024×1024` App Store artwork down to `29×29` iOS Settings and `16×16` browser favicons.

### Asset Targets
- **iOS (`apps/mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset/`):** Regenerate all required sizes (`20x20` through `1024x1024@1x`) + `LaunchImage.imageset` splash mark.
- **Android (`apps/mobile/android/app/src/main/res/`):** Regenerate `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png`, `ic_launcher_foreground.png`, `ic_launcher_round.png`; update `values/ic_launcher_background.xml` to `#0A0A0C`; enable splash mark in `drawable/launch_background.xml` & `drawable-v21/launch_background.xml`.
- **Web (`apps/mobile/web/`):** Regenerate `favicon.png`, `icons/Icon-192.png`, `icons/Icon-512.png`, `icons/Icon-maskable-192.png`, `icons/Icon-maskable-512.png`.
- **In-App Mark (`apps/mobile/assets/images/`):** Add `vynotes_mark.png` (and/or custom `VyNotesMark` painter/widget) for Auth, Settings, and Splash.
- **Admin (`apps/admin/src/app/`):** Add crisp SVG `icon.svg` / favicon and custom inline `VyNotes` mark.

---

## 3. Design System Tokens

### Color Palette
| Token | Dark (Refined Obsidian) | Light (Warm Editorial Paper) | Usage |
|---|---|---|---|
| `background` | `#0A0A0C` | `#FAF9F6` | Root scaffold canvas |
| `surface` | `#121316` | `#FFFFFF` | Cards, sheets, list containers |
| `surfaceElevated` | `#191B20` | `#F3F2EE` | Nested controls, hover/pressed states, chips |
| `border` | `#FFFFFF` at `8%` | `#18181B` at `8%` | `1px` crisp hairline dividers & card outlines |
| `textPrimary` | `#F3F4F6` | `#18181B` | Headings, note titles, primary body |
| `textSecondary` | `#9CA0AB` | `#52525B` | Subtitles, metadata, timestamps |
| `textMuted` | `#666A75` | `#A1A1AA` | Placeholders, disabled labels |
| `accent` | `#5E6AD2` | `#4F46E5` | Primary CTA, active tab, bookmark accent |
| `success` | `#2E9E6B` | `#16A34A` | Completed tasks, online status |
| `warning` | `#D99B26` | `#D97706` | Reminders, pending states |
| `danger` | `#DC4C4C` | `#DC2626` | Destructive actions, recording indicator |

*Retire/rename legacy cyberpunk token names (`phosphorCyan`, `matrixEmerald`, `laserViolet`, `amberFilament`, `neuralHeroGradient`, `cyberHoloGradient`, `darkTextTerminal`) cleanly.*

### Typography (`Inter` + `JetBrains Mono`)
- **Display / Screen Title:** `28px`, `w700`, `-0.8` letter-spacing, `1.15` line-height.
- **Section Header:** `13px`, `w600`, `+0.6` letter-spacing, uppercase muted label.
- **Card Title:** `16px`, `w600`, `-0.2` letter-spacing.
- **Body / Note Prose:** `15px`, `w400`, `1.55` line-height.
- **Metadata / Timestamps / Counters:** `12px`, `JetBrains Mono` / tabular figures.

---

## 4. Motion & Animation Choreography (Flutter)

1. **GPU-Composited Micro-Interactions (`80ms–160ms`, `Curves.easeOutCubic`):**
   - `PressableScale` (`0.975` scale on press + subtle opacity shift) on all interactive cards and primary buttons.
   - `AnimatedSwitcher` + `AnimatedContainer` for filter chips, completion checkboxes, and pin toggles.
2. **Spring Physics (`SpringSimulation`):**
   - `SpringSheet` / custom modal bottom sheet and voice capture expansion with natural spring settle (`mass: 1, stiffness: 380, damping: 28`).
3. **Spatial Continuity (`Hero` + Custom Page Transitions):**
   - `Hero` transitions (with `flightShuttleBuilder` to avoid text reflow) from Home & Notes cards → `NoteEditorScreen`, and Project cards → `ProjectDetailScreen`.
   - Custom `EditorialPageRoute` (smooth fade + `4%` vertical/horizontal slide, `240ms`, `Curves.easeOutCubic`) replacing abrupt `MaterialPageRoute` transitions.
4. **Skeleton Shimmers (`SkeletonBox` / `ShimmerBlock`):**
   - Replace blocking `CircularProgressIndicator` loaders with layout-accurate, theme-aware skeleton placeholders in Notes, Home, Ask Notes, Reminders, Notifications, and Settings sub-screens.
5. **Tactile Haptics (`HapticFeedback`):**
   - `selectionClick()` on tab switches & filter chips.
   - `lightImpact()` on task/reminder completion & pinning.
   - `mediumImpact()` on voice recording start/stop & destructive confirmations.
6. **Performance & Accessibility:**
   - Wrap live waveforms, `SubtlePulse`, and graph canvas in `RepaintBoundary`.
   - Respect `MediaQuery.disableAnimationsOf(context)` across `FadeSlideIn`, `PressableScale`, `ShimmerBlock`, and page transitions.

---

## 5. Implementation Workstreams

1. **Workstream A (`icon-brand`):** Generate the "Folded Folio" icon set across iOS, Android (including `#0A0A0C` adaptive background & splash), Web, Flutter assets, and Admin SVG/favicon; unify `Mindora` → `VyNotes` metadata.
2. **Workstream B (`motion-core`):** Rebuild `AppColors`, `AppTheme` (light + dark), `FadeSlideIn`, `PressableScale`, `SkeletonBox`, `EditorialBadge`, `EditorialPageRoute`, and `main.dart` theme mode support.
3. **Workstream C (`mobile-capture`):** Redesign `home/`, `notes/`, `voice/`, and `meeting/` with Hero transitions, spring sheets, skeleton loaders, haptics, and anti-AI-slop copy.
4. **Workstream D (`mobile-organize`):** Redesign `tasks/`, `reminders/`, `projects/`, `graph/`, `briefing/`, and `ai_assistant/` with adaptive theming, quiet AI UI, spring interactions, and decomposed widgets.
5. **Workstream E (`mobile-account`):** Redesign `auth/`, `paywall/`, `settings/` (+ sub-screens), `notifications/`, and `ads/` with adaptive light/dark parity, calm typography, and skeleton states.
6. **Workstream F (`admin-polish`):** Complete the `apps/admin` rebrand (`VyNotes Console`, custom SVG mark, polish remaining tabs).
7. **Workstream G (`verifier`):** Run `flutter analyze`, `flutter test`, `apps/admin` build/lint, and live browser verification with screenshots.
