import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';

/// What [AudioAttachmentPlayer] needs from a player. Tests pass a fake, so no
/// platform channel is touched; the app uses [AudioPlayersPlayback].
abstract class AudioPlayback {
  Stream<Duration> get positionChanges;
  Stream<Duration> get durationChanges;
  Stream<bool> get playingChanges;
  Stream<void> get completions;

  /// Starts [source]: an https URL, or a local file path when [isFile].
  Future<void> play(String source, {bool isFile = false});
  Future<void> pause();
  Future<void> resume();
  Future<void> seek(Duration position);
  Future<void> dispose();
}

typedef AudioPlaybackFactory = AudioPlayback Function();

/// Default player, backed by `audioplayers`.
class AudioPlayersPlayback implements AudioPlayback {
  final AudioPlayer _player = AudioPlayer();

  @override
  Stream<Duration> get positionChanges => _player.onPositionChanged;
  @override
  Stream<Duration> get durationChanges => _player.onDurationChanged;
  @override
  Stream<bool> get playingChanges =>
      _player.onPlayerStateChanged.map((state) => state == PlayerState.playing);
  @override
  Stream<void> get completions => _player.onPlayerComplete;

  @override
  Future<void> play(String source, {bool isFile = false}) =>
      _player.play(isFile ? DeviceFileSource(source) : UrlSource(source));
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> resume() => _player.resume();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> dispose() => _player.dispose();
}

/// Players are created on first tap, so lists of announcements never open a
/// platform player until someone presses play.
AudioPlaybackFactory defaultAudioPlaybackFactory = AudioPlayersPlayback.new;

/// Cloudinary can transcode audio on delivery. Formats iOS cannot play
/// (OGG/Opus/WebM) are requested as MP3 instead.
String playableAudioUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.host != 'res.cloudinary.com' ||
      !uri.path.contains('/video/upload/')) {
    return url;
  }
  final match = RegExp(
    r'\.(ogg|oga|opus|webm|weba)$',
    caseSensitive: false,
  ).firstMatch(uri.path);
  if (match == null) return url;
  return uri
      .replace(path: '${uri.path.substring(0, match.start)}.mp3')
      .toString();
}

String formatAudioDuration(Duration value) {
  final total = value.inSeconds;
  final minutes = total ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// Inline play/pause, progress and duration for an MP3, M4A or voice note.
class AudioAttachmentPlayer extends StatefulWidget {
  /// An https URL, or a local file path when [isFile] (recording preview).
  final String source;
  final bool isFile;
  final String title;

  /// Known length (from the server or the recorder) shown before playback.
  final int? durationSec;
  final AudioPlaybackFactory? createPlayback;

  const AudioAttachmentPlayer({
    super.key,
    required this.source,
    this.isFile = false,
    this.title = 'Audio',
    this.durationSec,
    this.createPlayback,
  });

  @override
  State<AudioAttachmentPlayer> createState() => _AudioAttachmentPlayerState();
}

class _AudioAttachmentPlayerState extends State<AudioAttachmentPlayer> {
  AudioPlayback? _playback;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _playing = false, _started = false, _loading = false, _failed = false;
  Duration _position = Duration.zero;
  Duration? _duration;

  @override
  void initState() {
    super.initState();
    final known = widget.durationSec;
    if (known != null && known > 0) _duration = Duration(seconds: known);
  }

  @override
  void didUpdateWidget(covariant AudioAttachmentPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) _release();
  }

  void _release() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _playback?.dispose();
    _playback = null;
    _started = _playing = false;
    _position = Duration.zero;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  AudioPlayback _ensurePlayback() {
    final existing = _playback;
    if (existing != null) return existing;
    final playback = (widget.createPlayback ?? defaultAudioPlaybackFactory)();
    _subscriptions
      ..add(
        playback.positionChanges.listen((value) {
          if (mounted) setState(() => _position = value);
        }),
      )
      ..add(
        playback.durationChanges.listen((value) {
          if (mounted && value > Duration.zero) {
            setState(() => _duration = value);
          }
        }),
      )
      ..add(
        playback.playingChanges.listen((value) {
          if (mounted) setState(() => _playing = value);
        }),
      )
      ..add(
        playback.completions.listen((_) {
          if (mounted) {
            setState(() {
              _playing = false;
              _started = false;
              _position = Duration.zero;
            });
          }
        }),
      );
    return _playback = playback;
  }

  Future<void> _toggle() async {
    final playback = _ensurePlayback();
    setState(() => _failed = false);
    try {
      if (_playing) {
        setState(() => _playing = false);
        await playback.pause();
      } else if (_started) {
        setState(() => _playing = true);
        await playback.resume();
      } else {
        setState(() {
          _loading = true;
          _playing = true;
          _started = true;
        });
        await playback.play(
          widget.isFile ? widget.source : playableAudioUrl(widget.source),
          isFile: widget.isFile,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _playing = false;
          _started = false;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _duration;
    final max = (total?.inMilliseconds ?? 0).toDouble();
    final value = max <= 0
        ? 0.0
        : _position.inMilliseconds.clamp(0, max.toInt()).toDouble();
    return Container(
      key: const Key('audio-attachment-player'),
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3EEFA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          IconButton(
            key: const Key('audio-play-toggle'),
            tooltip: _playing ? 'Pause' : 'Play',
            onPressed: _loading ? null : _toggle,
            icon: Icon(
              _playing
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_fill_rounded,
              size: 36,
              color: AppColors.primaryMid,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(
                  height: 24,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      overlayShape: SliderComponentShape.noOverlay,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 6,
                      ),
                    ),
                    child: Slider(
                      key: const Key('audio-progress'),
                      value: value,
                      max: max <= 0 ? 1 : max,
                      onChanged: max <= 0 || !_started
                          ? null
                          : (next) {
                              final position = Duration(
                                milliseconds: next.round(),
                              );
                              setState(() => _position = position);
                              _playback?.seek(position);
                            },
                    ),
                  ),
                ),
                Text(
                  _failed
                      ? 'Could not play this audio.'
                      : '${formatAudioDuration(_position)} / '
                            '${total == null ? '--:--' : formatAudioDuration(total)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: _failed ? Colors.red : Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
