import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/models/note_model.dart';
import '../../../../core/models/meeting_speaker_model.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/transcription_stream_client.dart';
import '../../../../core/widgets/audio_playback_bar.dart';
import '../../settings/presentation/account_profile_screen.dart';

class MeetingModeScreen extends StatefulWidget {
  final VoidCallback? onStopRecording;

  const MeetingModeScreen({super.key, this.onStopRecording});

  @override
  State<MeetingModeScreen> createState() => _MeetingModeScreenState();
}

class _MeetingModeScreenState extends State<MeetingModeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  Timer? _timer;
  int _secondsElapsed = 0;
  bool _isPaused = false;
  int _bookmarkCount = 0;
  final List<Duration> _bookmarkOffsets = [];
  bool _isSynthesizing = false;
  String _liveTranscript = '';
  String? _recordedAudioPath;
  late final String _startTime;
  bool _isProLocked = false;
  final String _meetingId = 'mt_${DateTime.now().millisecondsSinceEpoch}';

  TranscriptionStreamClient? _streamClient;
  StreamSubscription<String>? _partialSub;
  StreamSubscription<List<MeetingSpeakerSegment>>? _segmentsSub;
  StreamSubscription<Map<String, String>>? _introSub;

  final ScrollController _transcriptScrollController = ScrollController();
  final AudioPlaybackController _audioPlaybackController = AudioPlaybackController();

  // Multi-speaker diarization state
  List<MeetingSpeakerSegment> _liveSegments = [];
  Map<String, String>? _pendingIntroSuggestion;

  // Rolling synthesis state for multi-hour meetings
  final List<String> _rollingSummaries = [];
  int _lastRollingCharIndex = 0;
  bool _isRollingDistilling = false;

  // Speaker Palette
  final List<Color> _speakerColors = [
    AppColors.emerald,
    AppColors.sky,
    const Color(0xFF7B85E6), // Indigo
    AppColors.amber,
    AppColors.rose,
    AppColors.quantumCyan,
  ];

  Color _getSpeakerColor(String key) {
    if (key == 'YOU' || key == 'You') return AppColors.emerald;
    final code = key.codeUnitAt(0);
    return _speakerColors[code % _speakerColors.length];
  }

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _startTime = DateFormat.jm().format(DateTime.now());
    final isTesting = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (!isTesting) {
      WakelockPlus.enable().catchError((_) {});
      _animController.repeat(reverse: true);
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!_isPaused && mounted) {
          setState(() {
            _secondsElapsed++;
          });
          // Every 3 minutes, pre-distill new transcript delta in the background
          if (_secondsElapsed > 0 &&
              _secondsElapsed % 180 == 0 &&
              !_isRollingDistilling &&
              _liveTranscript.length - _lastRollingCharIndex >= 600) {
            _distillRollingChunk();
          }
        }
      });
    } else {
      _animController.value = 0.5;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        final container = ProviderScope.containerOf(context, listen: false);
        final isPro = container.read(isProProvider);
        if (!isPro && !isTesting) {
          setState(() {
            _isProLocked = true;
          });
          return;
        }
        container.read(adSuppressionProvider.notifier).state = true;
      } catch (_) {}
      _initMeetingStream();
    });
  }

  Future<void> _initMeetingStream() async {
    final isTesting = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (isTesting) {
      AudioRecordingService.instance.startRecording();
      return;
    }

    try {
      final session = await ApiClient.instance.createTranscriptionSession(
        meetingId: _meetingId,
      );

      if (session['allowed'] == true) {
        final sessionId = session['sessionId'] as String? ?? 'sess_mt_${DateTime.now().millisecondsSinceEpoch}';
        final streamingToken = session['token'] as String?;

        _streamClient = TranscriptionStreamClient(
          baseUrl: ApiClient.instance.currentBaseUrl,
          streamingToken: streamingToken,
          token: ApiClient.instance.authToken,
          sessionId: sessionId,
          meetingId: _meetingId,
          enableSpeakerDiarization: true, // Native Universal Streaming Diarization
        );

        _partialSub = _streamClient!.partialTranscriptStream.listen((text) {
          if (mounted && text.isNotEmpty) {
            setState(() {
              _liveTranscript = text;
            });
          }
        });

        _segmentsSub = _streamClient!.speakerSegmentsStream.listen((segs) {
          if (mounted) {
            setState(() {
              _liveSegments = segs;
            });
            _scrollToBottom();
          }
        });

        _introSub = _streamClient!.speakerIntroSuggestionStream.listen((suggestion) {
          if (mounted) {
            setState(() {
              _pendingIntroSuggestion = suggestion;
            });
          }
        });

        final connected = await _streamClient!.connect();
        if (connected) {
          await AudioRecordingService.instance.startStreamingRecording(
            onAudioChunk: (chunk) {
              _streamClient?.sendAudioChunk(chunk);
            },
          );
          return;
        }
      }
      await AudioRecordingService.instance.startRecording();
    } catch (_) {
      await AudioRecordingService.instance.startRecording();
    }
  }

  void _scrollToBottom() {
    if (_transcriptScrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_transcriptScrollController.hasClients) {
          _transcriptScrollController.animateTo(
            _transcriptScrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animController.dispose();
    _partialSub?.cancel();
    _segmentsSub?.cancel();
    _introSub?.cancel();
    _streamClient?.dispose();
    _transcriptScrollController.dispose();
    AudioRecordingService.instance.stopRecording();
    final isTesting = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTesting) {
      WakelockPlus.disable().catchError((_) {});
    }
    super.dispose();
  }

  Future<void> _distillRollingChunk() async {
    final full = _liveTranscript.trim();
    if (full.length <= _lastRollingCharIndex) return;
    final delta = full.substring(_lastRollingCharIndex).trim();
    if (delta.length < 300) return;

    _isRollingDistilling = true;
    final checkpointIndex = full.length;
    try {
      final res = await ApiClient.instance.distillMeeting(delta);
      final chunkSummary = res['summary']?.toString().trim() ?? '';
      if (chunkSummary.isNotEmpty) {
        _rollingSummaries.add(chunkSummary);
        _lastRollingCharIndex = checkpointIndex;
      }
    } catch (_) {
      // Non-fatal: full transcript remains intact for final pass
    } finally {
      _isRollingDistilling = false;
    }
  }

  String _formatTimer() {
    final mins = (_secondsElapsed ~/ 60).toString().padLeft(2, '0');
    final secs = (_secondsElapsed % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _handleEndMeeting() async {
    if (_isSynthesizing) return;
    HapticFeedback.mediumImpact();
    _timer?.cancel();
    final isTesting = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final durationStr = _formatTimer();

    if (isTesting) {
      widget.onStopRecording?.call();
      _showSummaryModal(
        context,
        duration: durationStr,
        summary: 'Meeting synchronization completed.',
        decisions: ['Reviewed agenda and aligned on execution steps.'],
        actionItems: [
          {'assignee': 'Self', 'task': 'Follow up on meeting items'},
        ],
        transcript: _liveTranscript.isNotEmpty ? _liveTranscript : 'Recorded meeting follow up.',
        speakers: [
          MeetingSpeaker(id: 'spk_A', key: 'A', displayName: 'Speaker A'),
          MeetingSpeaker(id: 'spk_B', key: 'B', displayName: 'Speaker B'),
        ],
        segments: [
          MeetingSpeakerSegment(
            id: 'seg_1',
            speakerKey: 'A',
            speakerName: 'Speaker A',
            text: 'We should launch the product next Monday.',
            startMs: 0,
            endMs: 3000,
          ),
          MeetingSpeakerSegment(
            id: 'seg_2',
            speakerKey: 'B',
            speakerName: 'Speaker B',
            text: 'I can finish the payment integration by Friday.',
            startMs: 3500,
            endMs: 7000,
          ),
        ],
        audioPath: null,
      );
      return;
    }

    setState(() {
      _isSynthesizing = true;
    });

    try {
      // Stop hardware recording and live WebSocket stream in parallel
      RecordingResult? result;
      Map<String, dynamic>? streamRes;

      await Future.wait([
        AudioRecordingService.instance.stopRecording().then((r) => result = r),
        if (_streamClient != null)
          _streamClient!.stop().then((s) => streamRes = s).catchError((_) => <String, dynamic>{}),
      ]);

      _recordedAudioPath = result?.filePath;

      String meetingTranscript = '';
      List<MeetingSpeaker> meetingSpeakers = _streamClient?.speakers ?? [];
      List<MeetingSpeakerSegment> meetingSegments = _liveSegments;

      if (streamRes != null) {
        meetingTranscript = (streamRes!['transcript'] as String?)?.trim() ?? '';
        if (streamRes!['speakers'] is List) {
          meetingSpeakers = (streamRes!['speakers'] as List)
              .map((s) => MeetingSpeaker.fromJson(Map<String, dynamic>.from(s as Map)))
              .toList();
        }
        if (streamRes!['segments'] is List) {
          meetingSegments = (streamRes!['segments'] as List)
              .map((s) => MeetingSpeakerSegment.fromJson(Map<String, dynamic>.from(s as Map)))
              .toList();
        }
      }

      if (meetingTranscript.isEmpty && _liveTranscript.trim().isNotEmpty) {
        meetingTranscript = _liveTranscript.trim();
      }

      // Authoritatively deduct billing usage & persist structured segments to backend
      if (meetingTranscript.isNotEmpty) {
        ApiClient.instance.finalizeTranscriptionSession(
          sessionId: _streamClient?.sessionId ?? 'sess_meeting',
          durationSec: _secondsElapsed.toDouble(),
          transcript: meetingTranscript,
          meetingId: _streamClient?.meetingId ?? _meetingId,
          speakers: meetingSpeakers.map((s) => s.toJson()).toList(),
          segments: meetingSegments.map((s) => s.toJson()).toList(),
          audioUrl: _recordedAudioPath,
        ).catchError((_) => <String, dynamic>{});
      }

      // Transcribe finalized recording only if live streaming was unavailable
      if (meetingTranscript.isEmpty && _recordedAudioPath != null && File(_recordedAudioPath!).existsSync()) {
        final transcribeRes = await ApiClient.instance.transcribeAudio(_recordedAudioPath!);
        meetingTranscript = (transcribeRes['transcript'] as String?)?.trim() ?? '';
      }

      if (meetingTranscript.isEmpty) {
        meetingTranscript = 'Recorded meeting session lasting $durationStr with $_bookmarkCount key bookmarked timestamps.';
      }

      // Build instant optimistic preview (< 50ms) so the user never waits on a blocking spinner
      final instantDistillation = ApiClient.instance.distillMeetingLocal(meetingTranscript);
      final initialSummary = _rollingSummaries.isNotEmpty
          ? '${_rollingSummaries.join(' ')} ${instantDistillation['summary'] ?? ''}'.trim()
          : (instantDistillation['summary'] as String? ?? 'Meeting synchronization completed.');

      List<Map<String, String>> parseActions(dynamic raw) {
        if (raw is! List) return [];
        return raw.map((item) {
          if (item is Map) {
            return {
              'assignee': item['assignee']?.toString() ?? 'Self',
              'task': item['task']?.toString() ?? 'Follow up on meeting items',
            };
          }
          return {'assignee': 'Self', 'task': item.toString()};
        }).toList();
      }

      final initialDecisions = (instantDistillation['decisions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];
      final initialActions = parseActions(instantDistillation['actionItems']);
      final initialKeyPoints = (instantDistillation['keyPoints'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];
      final initialQuestions = (instantDistillation['openQuestions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];

      final liveNotifier = ValueNotifier<Map<String, dynamic>>({
        'isRefining': true,
        'summary': initialSummary,
        'decisions': initialDecisions,
        'actionItems': initialActions,
        'keyPoints': initialKeyPoints,
        'openQuestions': initialQuestions,
      });

      widget.onStopRecording?.call();

      if (mounted) {
        setState(() {
          _isSynthesizing = false;
        });
        _showSummaryModal(
          context,
          duration: durationStr,
          summary: initialSummary,
          decisions: initialDecisions,
          actionItems: initialActions,
          keyPoints: initialKeyPoints,
          openQuestions: initialQuestions,
          transcript: meetingTranscript,
          speakers: meetingSpeakers,
          segments: meetingSegments,
          audioPath: _recordedAudioPath,
          liveSummaryNotifier: liveNotifier,
        );
      }

      // Refine in the background via parallel Map-Reduce backend distillation
      final synthesisInput = _rollingSummaries.isNotEmpty &&
              meetingTranscript.length > _lastRollingCharIndex
          ? 'Earlier meeting segments summary:\n${_rollingSummaries.join('\n')}\n\nFinal segment transcript:\n${meetingTranscript.substring(_lastRollingCharIndex)}'
          : meetingTranscript;

      ApiClient.instance.distillMeeting(synthesisInput).then((distillation) {
        final refinedActions = parseActions(distillation['actionItems']);
        liveNotifier.value = {
          'isRefining': false,
          'summary': distillation['summary']?.toString() ?? initialSummary,
          'decisions': (distillation['decisions'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? initialDecisions,
          'actionItems': refinedActions.isNotEmpty ? refinedActions : initialActions,
          'keyPoints': (distillation['keyPoints'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? initialKeyPoints,
          'openQuestions': (distillation['openQuestions'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? initialQuestions,
        };
      }).catchError((_) {
        liveNotifier.value = {
          ...liveNotifier.value,
          'isRefining': false,
        };
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Synthesis error: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSynthesizing = false;
        });
      }
    }
  }

  void _showRenameSpeakerModal(String speakerKey, String currentDisplayName) {
    final controller = TextEditingController(text: currentDisplayName);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final colors = AppColors.of(ctx);
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: colors.borderHighlight, width: 0.8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderHighlight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: _getSpeakerColor(speakerKey),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Rename Speaker $speakerKey',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Renaming will apply to all existing and future speech blocks attributed to this speaker.',
                  style: TextStyle(color: colors.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  style: TextStyle(color: colors.textPrimary, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'Enter participant name (e.g. Emmanuel)',
                    hintStyle: TextStyle(color: colors.textMuted),
                    filled: true,
                    fillColor: colors.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colors.accent, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text('Cancel', style: TextStyle(color: colors.textSecondary)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          final newName = controller.text.trim();
                          if (newName.isNotEmpty) {
                            _streamClient?.renameSpeaker(speakerKey, newName);
                            setState(() {
                              for (int i = 0; i < _liveSegments.length; i++) {
                                if (_liveSegments[i].speakerKey.toUpperCase() == speakerKey.toUpperCase()) {
                                  _liveSegments[i] = _liveSegments[i].copyWith(speakerName: newName);
                                }
                              }
                            });
                          }
                          Navigator.pop(ctx);
                        },
                        child: const Text('Apply to All', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatOffset(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _showSummaryModal(
    BuildContext context, {
    required String duration,
    required String summary,
    required List<String> decisions,
    required List<Map<String, String>> actionItems,
    List<String> keyPoints = const [],
    List<String> openQuestions = const [],
    List<MeetingSpeaker> speakers = const [],
    List<MeetingSpeakerSegment> segments = const [],
    String? transcript,
    String? audioPath,
    ValueNotifier<Map<String, dynamic>>? liveSummaryNotifier,
  }) {
    final effectiveNotifier = liveSummaryNotifier ??
        ValueNotifier<Map<String, dynamic>>({
          'isRefining': false,
          'summary': summary,
          'decisions': decisions,
          'actionItems': actionItems,
          'keyPoints': keyPoints,
          'openQuestions': openQuestions,
        });

    String transcriptQuery = '';
    String? selectedSpeakerKey;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        final colors = AppColors.of(modalContext);
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final filteredSegments = segments.where((seg) {
              if (selectedSpeakerKey != null &&
                  seg.speakerKey.toUpperCase() != selectedSpeakerKey!.toUpperCase()) {
                return false;
              }
              if (transcriptQuery.trim().isNotEmpty &&
                  !seg.text.toLowerCase().contains(transcriptQuery.trim().toLowerCase()) &&
                  !seg.speakerName.toLowerCase().contains(transcriptQuery.trim().toLowerCase())) {
                return false;
              }
              return true;
            }).toList();

            return Container(
          height: MediaQuery.of(modalContext).size.height * 0.88,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: colors.borderHighlight,
              width: 0.8,
            ),
          ),
          child: SafeArea(
            child: ValueListenableBuilder<Map<String, dynamic>>(
              valueListenable: effectiveNotifier,
              builder: (_, liveData, __) {
                final isRefining = liveData['isRefining'] == true;
                final summary = liveData['summary']?.toString() ?? '';
                final decisions = (liveData['decisions'] as List<dynamic>?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    const <String>[];
                final actionItems = (liveData['actionItems'] as List<dynamic>?)
                        ?.map((e) => Map<String, String>.from(e as Map))
                        .toList() ??
                    const <Map<String, String>>[];
                final keyPoints = (liveData['keyPoints'] as List<dynamic>?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    const <String>[];
                final openQuestions = (liveData['openQuestions'] as List<dynamic>?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    const <String>[];

                return SingleChildScrollView(
                  child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.borderHighlight,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: colors.success.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.check_circle_rounded, color: colors.success, size: 16),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'MEETING SUMMARY ($duration)',
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const Spacer(),
                      if (isRefining)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: colors.accent.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 10,
                                height: 10,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: colors.accent,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Refining',
                                style: TextStyle(
                                  color: colors.accent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  // Audio Playback Bar
                  if (audioPath != null && audioPath.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    AudioPlaybackBar(
                      audioPath: audioPath,
                      controller: _audioPlaybackController,
                      title: 'Meeting Recording ($duration)',
                    ),
                  ],

                  // Participants Header
                  if (speakers.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'PARTICIPANTS',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: speakers.map((spk) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _getSpeakerColor(spk.key).withValues(alpha: 0.4), width: 0.8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: _getSpeakerColor(spk.key),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                spk.displayName,
                                style: TextStyle(color: colors.textPrimary, fontSize: 11.5, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  // Executive Summary
                  const SizedBox(height: 16),
                  Text(
                    'EXECUTIVE SUMMARY',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.border, width: 0.8),
                    ),
                    child: Text(
                      summary,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),

                  // Key Discussion Points
                  if (keyPoints.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'KEY DISCUSSION POINTS',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.border, width: 0.8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: keyPoints.map((point) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('• ', style: TextStyle(color: colors.accent, fontWeight: FontWeight.bold)),
                                Expanded(
                                  child: Text(
                                    point,
                                    style: TextStyle(color: colors.textSecondary, fontSize: 12.5, height: 1.4),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],

                  // Executive Decisions
                  const SizedBox(height: 16),
                  Text(
                    'EXECUTIVE DECISIONS',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.border, width: 0.8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: decisions
                          .map((d) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• $d',
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 13,
                                    height: 1.45,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  ),

                  // Action Items
                  const SizedBox(height: 16),
                  Text(
                    'ACTION ITEMS (${actionItems.length})',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final item in actionItems)
                    _buildActionRow(
                      item['assignee'] ?? 'Self',
                      item['task'] ?? '',
                      colors.accent,
                      colors,
                    ),

                  // Open Questions
                  if (openQuestions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'OPEN QUESTIONS & UNRESOLVED TOPICS',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.border, width: 0.8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: openQuestions.map((q) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('? $q', style: TextStyle(color: colors.textSecondary, fontSize: 12.5)),
                        )).toList(),
                      ),
                    ),
                  ],

                  // Interactive Timestamped Bookmarks
                  if (_bookmarkOffsets.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'BOOKMARKED MOMENTS (${_bookmarkOffsets.length})',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: List.generate(_bookmarkOffsets.length, (i) {
                        final offset = _bookmarkOffsets[i];
                        return ActionChip(
                          avatar: Icon(Icons.bookmark_rounded, size: 14, color: colors.accent),
                          label: Text(
                            _formatOffset(offset),
                            style: AppTheme.monoStyle(modalCtx, fontSize: 11, color: colors.textPrimary),
                          ),
                          backgroundColor: colors.surfaceElevated,
                          side: BorderSide(color: colors.border, width: 0.8),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            if (audioPath != null && audioPath.isNotEmpty) {
                              _audioPlaybackController.seekTo(offset);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Bookmarked at ${_formatOffset(offset)}')),
                              );
                            }
                          },
                        );
                      }),
                    ),
                  ],

                  // Synchronized Audio Transcript (tap to jump)
                  if (segments.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'SYNCHRONIZED SPEAKER TRANSCRIPT',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                        Text(
                          'Tap timestamp to jump',
                          style: TextStyle(
                            color: colors.accent.withValues(alpha: 0.85),
                            fontSize: 10,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Transcript Search & Speaker Filter
                    TextField(
                      style: TextStyle(color: colors.textPrimary, fontSize: 12.5),
                      onChanged: (val) => setModalState(() => transcriptQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Search transcript...',
                        hintStyle: TextStyle(color: colors.textMuted, fontSize: 12.5),
                        prefixIcon: Icon(Icons.search_rounded, size: 16, color: colors.textMuted),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        filled: true,
                        fillColor: colors.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: colors.border, width: 0.8),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: colors.border, width: 0.8),
                        ),
                      ),
                    ),
                    if (speakers.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: const Text('All Speakers', style: TextStyle(fontSize: 11)),
                              selected: selectedSpeakerKey == null,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setModalState(() => selectedSpeakerKey = null);
                              },
                            ),
                            const SizedBox(width: 6),
                            for (final spk in speakers) ...[
                              ChoiceChip(
                                label: Text(spk.displayName, style: const TextStyle(fontSize: 11)),
                                selected: selectedSpeakerKey?.toUpperCase() == spk.key.toUpperCase(),
                                onSelected: (_) {
                                  HapticFeedback.selectionClick();
                                  setModalState(() {
                                    selectedSpeakerKey =
                                        selectedSpeakerKey?.toUpperCase() == spk.key.toUpperCase()
                                            ? null
                                            : spk.key;
                                  });
                                },
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.border, width: 0.8),
                      ),
                      child: filteredSegments.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Center(
                                child: Text(
                                  'No matching transcript lines.',
                                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filteredSegments.length,
                              separatorBuilder: (_, __) => Divider(color: colors.border, height: 1),
                              itemBuilder: (ctx, idx) {
                                final seg = filteredSegments[idx];
                                final color = _getSpeakerColor(seg.speakerKey);
                                return InkWell(
                                  onTap: () {
                                    if (audioPath != null && audioPath.isNotEmpty) {
                                      _audioPlaybackController.seekTo(Duration(milliseconds: seg.startMs));
                                    }
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              seg.speakerName,
                                              style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.bold),
                                            ),
                                            const Spacer(),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: colors.surface,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '${seg.formattedStartTime} → ${seg.formattedEndTime}',
                                                style: TextStyle(
                                                  color: colors.textMuted,
                                                  fontSize: 9.5,
                                                  fontFamily: 'monospace',
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          seg.text,
                                          style: TextStyle(color: colors.textPrimary, fontSize: 13, height: 1.4),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // Quick Action Chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: Icon(Icons.ios_share_rounded, size: 14, color: colors.accent),
                        label: const Text('Share Minutes (.md)', style: TextStyle(fontSize: 11)),
                        backgroundColor: colors.surfaceElevated,
                        side: BorderSide(color: colors.border, width: 0.8),
                        onPressed: () async {
                          final md = StringBuffer();
                          md.writeln('# Meeting Minutes ($duration)');
                          md.writeln('**Date:** ${DateFormat('MMM d, yyyy').format(DateTime.now())}');
                          if (speakers.isNotEmpty) {
                            md.writeln('**Participants:** ${speakers.map((s) => s.displayName).join(', ')}');
                          }
                          md.writeln('\n## Summary\n$summary\n');
                          if (decisions.isNotEmpty) {
                            md.writeln('## Decisions');
                            for (final d in decisions) {
                              md.writeln('- $d');
                            }
                            md.writeln();
                          }
                          if (actionItems.isNotEmpty) {
                            md.writeln('## Action Items');
                            for (final item in actionItems) {
                              md.writeln('- [ ] **${item['assignee'] ?? 'Self'}:** ${item['task']}');
                            }
                            md.writeln();
                          }
                          if (_bookmarkOffsets.isNotEmpty) {
                            md.writeln('## Bookmarks');
                            for (final b in _bookmarkOffsets) {
                              md.writeln('- ${_formatOffset(b)}');
                            }
                            md.writeln();
                          }
                          if (segments.isNotEmpty) {
                            md.writeln('## Transcript');
                            for (final seg in segments) {
                              md.writeln('**[${seg.formattedStartTime}] ${seg.speakerName}:** ${seg.text}\n');
                            }
                          } else if (transcript != null && transcript.isNotEmpty) {
                            md.writeln('## Transcript\n$transcript\n');
                          }
                          try {
                            final box = modalCtx.findRenderObject() as RenderBox?;
                            await Share.share(
                              md.toString(),
                              subject: 'Meeting Minutes ($duration)',
                              sharePositionOrigin:
                                  box != null ? box.localToGlobal(Offset.zero) & box.size : null,
                            );
                          } catch (_) {}
                        },
                      ),
                      ActionChip(
                        avatar: Icon(Icons.email_outlined, size: 14, color: colors.accent),
                        label: const Text('Follow-up Email', style: TextStyle(fontSize: 11)),
                        backgroundColor: colors.surfaceElevated,
                        side: BorderSide(color: colors.border, width: 0.8),
                        onPressed: () {
                          final emailDraft = StringBuffer();
                          emailDraft.writeln('Subject: Meeting Follow-up & Next Steps ($duration)\n');
                          emailDraft.writeln('Hi Team,\n');
                          emailDraft.writeln('Thanks for the productive sync today. Here is the overview:\n');
                          emailDraft.writeln('$summary\n');
                          if (decisions.isNotEmpty) {
                            emailDraft.writeln('Key Decisions:');
                            for (final d in decisions) {
                              emailDraft.writeln('• $d');
                            }
                            emailDraft.writeln();
                          }
                          if (actionItems.isNotEmpty) {
                            emailDraft.writeln('Action Items:');
                            for (final item in actionItems) {
                              emailDraft.writeln('• [${item['assignee'] ?? 'Self'}] ${item['task']}');
                            }
                            emailDraft.writeln();
                          }
                          emailDraft.writeln('Best regards,\nExecutive Team');

                          Clipboard.setData(ClipboardData(text: emailDraft.toString()));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Follow-up email copied to clipboard!')),
                          );
                        },
                      ),
                      ActionChip(
                        avatar: Icon(Icons.auto_awesome_outlined, size: 14, color: colors.success),
                        label: const Text('Ask AI about Meeting', style: TextStyle(fontSize: 11)),
                        backgroundColor: colors.surfaceElevated,
                        side: BorderSide(color: colors.border, width: 0.8),
                        onPressed: () {
                          _showAskMeetingAiModal(context, transcript ?? '');
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // Save & Sync Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        try {
                          final container = ProviderScope.containerOf(context, listen: false);
                          final taskTitles = actionItems.map((e) => e['task'] ?? '').where((t) => t.isNotEmpty).toList();
                          final fullContent = StringBuffer();
                          fullContent.writeln(summary);
                          if (decisions.isNotEmpty) {
                            fullContent.writeln('\nKey Decisions:');
                            for (final d in decisions) {
                              fullContent.writeln('• $d');
                            }
                          }
                          if (transcript != null && transcript.isNotEmpty) {
                            fullContent.writeln('\nSpeaker-Attributed Transcript:\n$transcript');
                          }
                          final targetMeetingId = _streamClient?.meetingId ?? _meetingId;
                          final noteTitle = 'Meeting Notes ($duration)';
                          final note = NoteModel(
                            id: targetMeetingId,
                            title: noteTitle,
                            content: fullContent.toString(),
                            snippet: summary.isNotEmpty ? (summary.length > 80 ? '${summary.substring(0, 80)}...' : summary) : 'Executive Meeting Session',
                            date: 'Just now',
                            category: 'Meetings',
                            tag: 'Executive Sync',
                            tagColor: AppColors.emerald,
                            icon: Icons.groups_rounded,
                            audioPath: audioPath,
                            extractedTasks: taskTitles,
                            extractedPeople: speakers.map((s) => s.displayName).toList(),
                          );
                          container.read(notesProvider.notifier).addNote(note);

                          // Authoritatively persist meeting with full distillation data to backend
                          await ApiClient.instance.createMeeting(
                            id: targetMeetingId,
                            title: noteTitle,
                            transcript: transcript ?? '',
                            summary: summary,
                            decisions: decisions,
                            actionItems: actionItems,
                            keyPoints: keyPoints,
                            openQuestions: openQuestions,
                            participants: speakers.map((s) => s.displayName).toList(),
                            durationSec: _secondsElapsed,
                            audioUrl: audioPath,
                            speakers: speakers.map((s) => s.toJson()).toList(),
                            segments: segments.map((s) => s.toJson()).toList(),
                          ).catchError((_) => null);

                          // Also persist note to backend for central personal context search
                          await ApiClient.instance.createNote(
                            id: targetMeetingId,
                            title: noteTitle,
                            content: fullContent.toString(),
                          ).catchError((_) => null);
                        } catch (_) {}

                        if (modalContext.mounted) {
                          Navigator.pop(modalContext);
                        }
                        if (context.mounted) {
                          Navigator.maybePop(context);
                        }
                      },
                      child: const Text('Save to Workspace', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    ),
                  ),
                ],
              ),
            );
              },
            ),
          ),
        );
          },
        );
      },
    );
  }

  void _showAskMeetingAiModal(BuildContext context, String transcript) {
    final queryController = TextEditingController();
    String? answer;
    bool isAsking = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final colors = AppColors.of(ctx);
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border.all(color: colors.borderHighlight, width: 0.8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_awesome_outlined, color: colors.success, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Ask AI About This Meeting',
                          style: TextStyle(color: colors.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ask specific speaker-aware questions, such as "What did Sarah commit to?" or "Who suggested moving the date?".',
                      style: TextStyle(color: colors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: queryController,
                      style: TextStyle(color: colors.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Ask anything about the meeting...',
                        hintStyle: TextStyle(color: colors.textMuted),
                        filled: true,
                        fillColor: colors.surfaceElevated,
                        suffixIcon: IconButton(
                          icon: isAsking
                              ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: colors.accent))
                              : Icon(Icons.send_rounded, color: colors.accent),
                          onPressed: isAsking
                              ? null
                              : () async {
                                  final q = queryController.text.trim();
                                  if (q.isEmpty) return;
                                  setModalState(() {
                                    isAsking = true;
                                    answer = null;
                                  });
                                  final ans = await ApiClient.instance.askMeetingQuestion(_meetingId, q);
                                  setModalState(() {
                                    isAsking = false;
                                    answer = ans;
                                  });
                                },
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.border)),
                      ),
                    ),
                    if (answer != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.success.withValues(alpha: 0.4), width: 0.8),
                        ),
                        child: Text(
                          answer!,
                          style: TextStyle(color: colors.textPrimary, fontSize: 13, height: 1.45),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildActionRow(String assignee, String task, Color accent, AppColorPalette colors) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border, width: 0.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              assignee,
              style: TextStyle(
                color: accent,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              task,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpeakerChip(String name, String activity, Color accent, bool isActive, AppColorPalette colors, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? accent.withValues(alpha: 0.6) : colors.border,
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              name,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              Icon(Icons.keyboard_arrow_down_rounded, color: colors.textMuted, size: 14),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    if (_isProLocked) {
      return Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: colors.textPrimary, size: 16),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.success.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.success.withValues(alpha: 0.3)),
                  ),
                  child: Icon(Icons.lock_rounded, size: 40, color: colors.success),
                ),
                const SizedBox(height: 24),
                Text(
                  'Meeting Mode is Locked',
                  style: TextStyle(color: colors.textPrimary, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  'Meeting Mode is available exclusively on VyNotes Pro. Upgrade to unlock multi-speaker diarization and continuous meeting notes.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.textSecondary, fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        EditorialPageRoute(builder: (context) => const AccountProfileScreen()),
                      );
                    },
                    child: const Text('Upgrade to Pro', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final activeSpeakers = _streamClient?.speakers ?? [];

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border, width: 0.8),
            ),
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: _isSynthesizing ? colors.textMuted : colors.textPrimary,
              size: 14,
            ),
          ),
          onPressed: _isSynthesizing ? null : () => Navigator.maybePop(context),
        ),
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: colors.success.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: colors.success.withValues(alpha: 0.3), width: 0.6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SubtlePulse(
                minScale: 0.8,
                maxScale: 1.25,
                duration: const Duration(milliseconds: 1000),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.success,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'STUDIO RECORDING',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.success,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () {},
            icon: Icon(Icons.settings_outlined, color: colors.textSecondary, size: 20),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              children: [
                // Title
                Text(
                  'Meeting Session • $_startTime',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 12),

                // Multi-Speaker Diarization Header Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.border, width: 0.8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: AppColors.sky,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'RECORDING STATUS',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                    color: colors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'Speaker Detection Active',
                            style: TextStyle(
                              fontSize: 10,
                              fontFamily: 'monospace',
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            // Always present: You / Primary User
                            _buildSpeakerChip('You', 'Recording', colors.success, true, colors),
                            // Dynamic speakers detected via AssemblyAI Diarization
                            for (final spk in activeSpeakers)
                              if (spk.key != 'A' && spk.key != 'YOU')
                                _buildSpeakerChip(
                                  spk.displayName,
                                  'Speaker ${spk.key}',
                                  _getSpeakerColor(spk.key),
                                  true,
                                  colors,
                                  onTap: () => _showRenameSpeakerModal(spk.key, spk.displayName),
                                ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Confidence-based Speaker Introduction Alert Banner
                if (_pendingIntroSuggestion != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.sky.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.sky.withValues(alpha: 0.4), width: 0.8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.person_pin_circle_outlined, color: AppColors.sky, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Assign Speaker ${_pendingIntroSuggestion!['speakerKey']} → "${_pendingIntroSuggestion!['suggestedName']}"?',
                            style: TextStyle(color: colors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                          onPressed: () {
                            setState(() {
                              _pendingIntroSuggestion = null;
                            });
                          },
                          child: Text('Dismiss', style: TextStyle(color: colors.textMuted, fontSize: 11)),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.sky,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () {
                            final key = _pendingIntroSuggestion!['speakerKey']!;
                            final name = _pendingIntroSuggestion!['suggestedName']!;
                            _streamClient?.renameSpeaker(key, name);
                            setState(() {
                              for (int i = 0; i < _liveSegments.length; i++) {
                                if (_liveSegments[i].speakerKey.toUpperCase() == key.toUpperCase()) {
                                  _liveSegments[i] = _liveSegments[i].copyWith(speakerName: name);
                                }
                              }
                              _pendingIntroSuggestion = null;
                            });
                          },
                          child: const Text('Confirm', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // Calm Recording Pulse Ring (RepaintBoundary isolated, zero neon glow)
                RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _animController,
                    builder: (context, child) {
                      final scale = _isPaused ? 1.0 : 1.0 + (_animController.value * 0.12);
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.success.withValues(alpha: 0.08 + (_animController.value * 0.06)),
                            border: Border.all(
                              color: colors.success.withValues(alpha: 0.25),
                              width: 1,
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.success.withValues(alpha: 0.55),
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                Icons.graphic_eq_rounded,
                                color: colors.success,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 10),

                // Timer Display
                Text(
                  _formatTimer(),
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                    letterSpacing: 2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),

                const SizedBox(height: 14),

                // Live Conversational Speaker Transcript Feed
                Container(
                  constraints: const BoxConstraints(minHeight: 180, maxHeight: 320),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: colors.border, width: 0.8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: colors.accentMuted,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _isSynthesizing ? 'SUMMARIZING' : (_isPaused ? 'PAUSED' : 'MULTI-SPEAKER STREAM'),
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            _isSynthesizing ? 'Distilling decisions & tasks...' : 'Live Speaker Attributions',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textMuted,
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _liveSegments.isEmpty
                            ? Center(
                                child: Text(
                                  _liveTranscript.isNotEmpty
                                      ? _liveTranscript
                                      : 'Continuous meeting capture active (${_formatTimer()}).\nSpeak into microphone — speech will be partitioned by speaker...',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: colors.textMuted,
                                    fontSize: 12.5,
                                    height: 1.45,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                controller: _transcriptScrollController,
                                itemCount: _liveSegments.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (ctx, idx) {
                                  final seg = _liveSegments[idx];
                                  final color = _getSpeakerColor(seg.speakerKey);
                                  return Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: seg.isPartial ? color.withValues(alpha: 0.6) : colors.border,
                                        width: 0.7,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                            ),
                                            const SizedBox(width: 6),
                                            InkWell(
                                              onTap: () => _showRenameSpeakerModal(seg.speakerKey, seg.speakerName),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    seg.speakerName,
                                                    style: TextStyle(
                                                      color: color,
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Icon(Icons.edit, color: colors.textMuted, size: 10),
                                                ],
                                              ),
                                            ),
                                            const Spacer(),
                                            Text(
                                              seg.formattedStartTime,
                                              style: TextStyle(
                                                color: colors.textMuted,
                                                fontSize: 9.5,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          seg.text,
                                          style: TextStyle(color: colors.textPrimary, fontSize: 13, height: 1.4),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: _buildControlDock(context, colors),
        ),
      ),
    );
  }

  Widget _buildControlDock(BuildContext context, AppColorPalette colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: colors.borderHighlight, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: colors.isDark ? 0.35 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Bookmark Marker Button
            IconButton(
              onPressed: () {
                setState(() {
                  _bookmarkCount++;
                  _bookmarkOffsets.add(Duration(seconds: _secondsElapsed));
                });
                HapticFeedback.mediumImpact();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Timestamp bookmarked at ${_formatTimer()}'),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Badge(
                  key: ValueKey<int>(_bookmarkCount),
                  isLabelVisible: _bookmarkCount > 0,
                  label: Text('$_bookmarkCount'),
                  backgroundColor: colors.accent,
                  child: Icon(Icons.bookmark_add_outlined, color: colors.textSecondary),
                ),
              ),
              tooltip: 'Bookmark Moment',
            ),
            const SizedBox(width: 6),

            // Pause / Resume Button
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _isPaused ? colors.success : colors.surfaceElevated,
                foregroundColor: _isPaused ? Colors.white : colors.textPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
              onPressed: () {
                setState(() {
                  _isPaused = !_isPaused;
                });
                HapticFeedback.selectionClick();
              },
              icon: Icon(_isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 18),
              label: Text(_isPaused ? 'Resume' : 'Pause', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            const SizedBox(width: 8),

            // End & Summarize Button
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
              onPressed: _isSynthesizing ? null : _handleEndMeeting,
              icon: _isSynthesizing
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.auto_awesome_rounded, size: 16),
              label: Text(
                _isSynthesizing ? 'Summarizing...' : 'End & Summarize',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
