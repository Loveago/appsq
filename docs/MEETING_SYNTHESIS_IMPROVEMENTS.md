# Meeting Mode & Post-Meeting Audio Synthesis — Performance & Architecture Guide

**Status:** Implemented (Phase 1 Quick-Win & Scalable Architecture)  
**Target:** `apps/mobile` (`MeetingModeScreen`, `AudioRecordingService`, `ApiClient`) & `apps/backend` (`AiService.distillMeeting`)

---

## 1. Why Post-Meeting Synthesis Was Slow

| Bottleneck | What Happened Previously | Impact on 1-Min vs. 2-Hour Meeting |
|---|---|---|
| **Sequential Stop Waterfall** | `stopRecording()` → `await _streamClient.stop()` (up to 5s) → `await transcribeAudio()` → `await distillMeeting()` ran one after another. | Adds 5–15s+ dead wait time even on short meetings. |
| **Blocking UI Spinner** | `_showSummaryModal` did not open until the entire cloud LLM call finished. | User stares at a spinner instead of immediately seeing their transcript, speakers, and bookmarks. |
| **Unbounded Single-Prompt LLM** | `AiService.distillMeeting()` sent the entire `transcript` in one prompt (`max_tokens: 1200`). | Multi-hour transcripts (20k–35k words) hit LLM latency spikes or serverless timeouts. |
| **No Incremental / Rolling Synthesis** | Zero summarization happened while the meeting was running. | All synthesis work was deferred to the moment the user tapped Stop. |
| **Large Uncompressed WAV Fallback** | Streaming mode wrote 16kHz PCM WAV (`~1.92 MB/min` = `~230 MB` for 2 hours). | Uploading raw WAV over mobile data/HTTP stalls or hits payload limits if live streaming dropped. |

---

## 2. How to Make Meeting Mode & Synthesis Instant (Even for Multi-Hour Meetings)

### A. Parallelized Shutdown (`Future.wait`)
Run `AudioRecordingService.instance.stopRecording()` and `_streamClient?.stop()` **concurrently** instead of sequentially, saving 2–5 seconds immediately on every meeting.

### B. Optimistic Instant Summary (< 200ms) + Live Background Refinement
1. As soon as recording stops, compute an **instant local structured preview** (executive summary, decisions, action items, key points, speaker stats) from `_liveTranscript` and `_liveSegments`.
2. Open the **Meeting Summary Modal immediately**—never trap the user behind a blocking spinner if live transcript text is already available.
3. Run `ApiClient.instance.distillMeeting(...)` **in the background** and smoothly update the open modal's `summary`, `decisions`, `actionItems`, `keyPoints`, and `openQuestions` in-place via `ValueNotifier` as soon as the cloud AI finishes!

### C. Rolling Window Synthesis During Long Meetings
For meetings longer than 3 minutes, maintain a **rolling checkpoint** every ~3 minutes (or ~400 new words) in `MeetingModeScreen`:
- Distill only the *new* delta chunk in the background while the meeting is still happening.
- Store rolling bullet summaries in memory (`_rollingSummaries`).
- When the meeting ends, only the final ~1–2 minutes need synthesis—turning a 2-hour meeting's post-processing into a near-instant merge!

### D. Backend Parallel Map-Reduce Distillation (`AiService.distillMeeting`)
- For short transcripts (`≤ 6,000` chars): single fast LLM call (`temperature: 0.2`, `max_tokens: 900`).
- For long transcripts (`> 6,000` chars — e.g. 1–3 hour meetings):
  1. Split at speaker/sentence boundaries into ~4,500-char chunks.
  2. Distill all chunks **in parallel** (`Promise.all`, capped concurrency) extracting per-chunk key points, decisions, and speaker-attributed action items.
  3. Merge & deduplicate into one clean `MeetingDistillationResult` (with a fast reduce pass only if there are > 4 chunks).

### E. Future / Phase 2 Audio & Storage Optimizations
- **Speech-Optimized Recording Bitrate**: Record fallback/archive audio as AAC-LC mono at `32–48 kbps` (`~0.24–0.36 MB/min`, **5–8× smaller** than 16kHz WAV) and use chunked direct-to-object-storage presigned uploads for multi-hour audio files.
- **Persistent Draft Recovery**: Periodically flush `_liveSegments` and `_rollingSummaries` to `LocalStorageService` every 30s so a battery death or OS kill never loses a 2-hour meeting.
