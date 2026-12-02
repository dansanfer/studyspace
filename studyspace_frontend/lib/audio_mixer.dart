import 'dart:async';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class MusicTrack {
  final String id;
  final String title;
  final String category;
  final String? assetPath;
  final String? filePath;
  final Uint8List? memoryBytes;
  final String? streamUrl;
  final bool isLiveStream;

  const MusicTrack({
    required this.id,
    required this.title,
    required this.category,
    this.assetPath,
    this.filePath,
    this.memoryBytes,
    this.streamUrl,
    this.isLiveStream = false,
  });
}

class _BytesAudioSource extends StreamAudioSource {
  final Uint8List _buffer;
  final String _contentType;

  _BytesAudioSource(this._buffer, [this._contentType = 'audio/mpeg']);

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final s = start ?? 0;
    final e = end ?? _buffer.length;
    return StreamAudioResponse(
      sourceLength: _buffer.length,
      contentLength: e - s,
      offset: s,
      stream: Stream.value(_buffer.sublist(s, e)),
      contentType: _contentType,
    );
  }
}

class AudioMixerProvider extends ChangeNotifier {
  final AudioPlayer _musicPlayer = AudioPlayer();
  final Map<String, AudioPlayer> _ambientPlayers = {
    'chuva': AudioPlayer(),
    'cafe': AudioPlayer(),
    'brisa': AudioPlayer(),
    'vento': AudioPlayer(),
  };

  final List<MusicTrack> _basePlaylist = const [
    MusicTrack(
      id: 'track-lofi-1',
      title: 'Lofi 1',
      category: 'Offline · Faixa 01',
      assetPath: 'assets/audio/lofi_1.mp3',
    ),
    MusicTrack(
      id: 'track-lofi-2',
      title: 'Lofi 2',
      category: 'Offline · Faixa 02',
      assetPath: 'assets/audio/lofi_2.mp3',
    ),
    MusicTrack(
      id: 'track-piano-focus',
      title: 'Piano Focus',
      category: 'Offline · Faixa 03',
      assetPath: 'assets/audio/piano_focus.mp3',
    ),
    MusicTrack(
      id: 'track-ambient-synth',
      title: 'Ambient Synth',
      category: 'Offline · Faixa 04',
      assetPath: 'assets/audio/ambient_synth.mp3',
    ),
  ];

  final List<MusicTrack> _customTracks = [];
  StreamSubscription<PlayerState>? _playerStateSub;

  List<MusicTrack> get playlist => [..._basePlaylist, ..._customTracks];

  final Map<String, String> _ambientAssets = const {
    'chuva': 'assets/audio/rain.mp3',
    'cafe': 'assets/audio/cafe.mp3',
    'brisa': 'assets/audio/forest_breeze.mp3',
    'vento': 'assets/audio/night_wind.mp3',
  };

  int currentTrackIndex = 0;
  bool isMusicPlaying = false;
  bool isYoutubeRadioActive = false;
  String youtubeUrl = '';
  String? youtubeVideoId;
  int _switchToken = 0;
  String? musicError;

  final Map<String, double> ambientVolumes = {
    'chuva': 0.50,
    'cafe': 0.0,
    'brisa': 0.0,
    'vento': 0.0,
  };

  final Map<String, String?> ambientErrors = {
    'chuva': null,
    'cafe': null,
    'brisa': null,
    'vento': null,
  };

  MusicTrack get currentTrack {
    final list = playlist;
    if (list.isEmpty) {
      return const MusicTrack(
        id: 'empty',
        title: 'Lofi 1',
        category: 'Offline',
        assetPath: 'assets/audio/lofi_1.mp3',
      );
    }
    final safeIndex = currentTrackIndex.clamp(0, list.length - 1);
    return list[safeIndex];
  }

  String? get youtubeThumbnailUrl {
    final id = youtubeVideoId;
    if (id == null || id.isEmpty) return null;
    return 'https://img.youtube.com/vi/$id/hqdefault.jpg';
  }

  static String? extractYoutubeId(String rawUrl) {
    final url = rawUrl.trim();
    if (url.isEmpty) return null;
    final patterns = [
      RegExp(r'(?:youtube\.com/watch\?v=|youtube\.com/live/|youtube\.com/embed/)([A-Za-z0-9_-]{6,})'),
      RegExp(r'youtu\.be/([A-Za-z0-9_-]{6,})'),
    ];
    for (final regex in patterns) {
      final match = regex.firstMatch(url);
      if (match != null && match.groupCount >= 1) {
        return match.group(1);
      }
    }
    return null;
  }

  AudioMixerProvider() {
    _initAudio();
  }

  Future<void> _initAudio() async {
    try {
      await _musicPlayer.setLoopMode(LoopMode.off);
    } catch (_) {}

    _playerStateSub = _musicPlayer.playerStateStream.listen((state) async {
      if (state.processingState == ProcessingState.completed && !isYoutubeRadioActive) {
        await nextTrack();
      }
    });

    await _loadTrackSource(0, autoPlay: false, forceReload: true);

    for (final entry in _ambientPlayers.entries) {
      final key = entry.key;
      final player = entry.value;
      try {
        await player.setLoopMode(LoopMode.one);
        final vol = ambientVolumes[key] ?? 0.0;
        await player.setVolume(vol);
        if (vol > 0) {
          await _prepareAmbientSource(key, playIfReady: false);
        }
      } catch (_) {}
    }
  }

  Future<void> importarMusicaDoAparelho() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        withData: kIsWeb,
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      final nomeLimpo = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');

      final track = MusicTrack(
        id: 'local-${DateTime.now().microsecondsSinceEpoch}',
        title: nomeLimpo,
        category: 'Arquivo do Aparelho',
        filePath: kIsWeb ? null : file.path,
        memoryBytes: file.bytes,
      );

      _customTracks.add(track);
      final novoIndex = playlist.length - 1;
      notifyListeners();
      await selectTrack(novoIndex, autoPlayWhenSelected: true);
    } catch (_) {
      musicError = 'Não foi possível importar o arquivo de áudio.';
      notifyListeners();
    }
  }

  Future<void> ativarRadioYoutube(String url) async {
    final limpa = url.trim();
    if (limpa.isEmpty) return;

    youtubeUrl = limpa;
    youtubeVideoId = extractYoutubeId(limpa);
    musicError = null;

    if (isMusicPlaying) {
      _switchToken++;
      isMusicPlaying = false;
      try {
        await _musicPlayer.pause().timeout(const Duration(seconds: 3));
      } catch (_) {}
    }

    isYoutubeRadioActive = true;
    notifyListeners();
  }

  Future<void> desativarRadioYoutube() async {
    isYoutubeRadioActive = false;
    notifyListeners();
  }

  Future<void> _loadTrackSource(
    int index, {
    required bool autoPlay,
    bool forceReload = false,
  }) async {
    final list = playlist;
    if (index < 0 || index >= list.length) return;

    if (autoPlay && isYoutubeRadioActive) {
      isYoutubeRadioActive = false;
    }

    final token = ++_switchToken;
    currentTrackIndex = index;
    musicError = null;
    notifyListeners();

    final track = list[currentTrackIndex];

    try {
      if (forceReload || _musicPlayer.audioSource == null) {
        try {
          await _musicPlayer.stop().timeout(const Duration(seconds: 3));
        } catch (_) {}

        if (token != _switchToken) return;

        if (track.assetPath != null) {
          await _musicPlayer
              .setAudioSource(
                AudioSource.asset(
                  track.assetPath!,
                  tag: '${track.id}-$token',
                ),
                preload: false,
              )
              .timeout(const Duration(seconds: 6));
        } else if (track.filePath != null) {
          await _musicPlayer
              .setAudioSource(
                AudioSource.file(
                  track.filePath!,
                  tag: '${track.id}-$token',
                ),
                preload: false,
              )
              .timeout(const Duration(seconds: 6));
        } else if (track.memoryBytes != null) {
          await _musicPlayer
              .setAudioSource(
                _BytesAudioSource(track.memoryBytes!),
                preload: false,
              )
              .timeout(const Duration(seconds: 6));
        }
      }

      if (token != _switchToken) return;

      if (autoPlay) {
        isMusicPlaying = true;
        notifyListeners();
        await _musicPlayer.play();
      } else {
        isMusicPlaying = false;
      }
    } catch (_) {
      if (token != _switchToken) return;
      isMusicPlaying = false;
      musicError = 'Erro ao carregar ${track.title}';
    } finally {
      if (token == _switchToken) {
        notifyListeners();
      }
    }
  }

  Future<void> _prepareAmbientSource(
    String key, {
    required bool playIfReady,
  }) async {
    final player = _ambientPlayers[key];
    if (player == null) return;
    ambientErrors[key] = null;

    final assetPath = _ambientAssets[key];
    if (assetPath == null) {
      ambientErrors[key] = 'Sem fonte de áudio';
      return;
    }

    try {
      try {
        await player.stop().timeout(const Duration(seconds: 3));
      } catch (_) {}

      await player
          .setAudioSource(
            AudioSource.asset(
              assetPath,
              tag: 'amb-$key-${DateTime.now().microsecondsSinceEpoch}',
            ),
            preload: false,
          )
          .timeout(const Duration(seconds: 6));

      if (playIfReady) {
        await player.play();
      }
    } catch (_) {
      ambientErrors[key] = 'Arquivo não encontrado em $assetPath';
    }
  }

  Future<void> toggleMusic() async {
    _switchToken++;

    if (isMusicPlaying) {
      isMusicPlaying = false;
      notifyListeners();
      try {
        await _musicPlayer.pause().timeout(const Duration(seconds: 3));
      } catch (_) {}
      return;
    }

    if (isYoutubeRadioActive) {
      isYoutubeRadioActive = false;
    }

    isMusicPlaying = true;
    musicError = null;
    notifyListeners();

    try {
      if (_musicPlayer.audioSource == null) {
        await _loadTrackSource(
          currentTrackIndex,
          autoPlay: true,
          forceReload: true,
        );
      } else {
        await _musicPlayer.play();
      }
    } catch (_) {
      await _loadTrackSource(
        currentTrackIndex,
        autoPlay: true,
        forceReload: true,
      );
    }
  }

  Future<void> playMusicIfNeeded() async {
    if (isMusicPlaying || isYoutubeRadioActive) return;
    await toggleMusic();
  }

  Future<void> selectTrack(int index, {bool autoPlayWhenSelected = true}) async {
    if (index < 0 || index >= playlist.length) return;
    final shouldPlay = autoPlayWhenSelected ? true : isMusicPlaying;
    await _loadTrackSource(index, autoPlay: shouldPlay, forceReload: true);
  }

  Future<void> nextTrack() async {
    final len = playlist.length;
    if (len == 0) return;
    await selectTrack((currentTrackIndex + 1) % len, autoPlayWhenSelected: true);
  }

  Future<void> previousTrack() async {
    final len = playlist.length;
    if (len == 0) return;
    await selectTrack(
      (currentTrackIndex - 1 + len) % len,
      autoPlayWhenSelected: true,
    );
  }

  Future<void> setAmbientVolume(String key, double value) async {
    final clamped = value.clamp(0.0, 1.0);
    ambientVolumes[key] = clamped;
    notifyListeners();

    final player = _ambientPlayers[key];
    if (player == null) return;

    try {
      await player.setVolume(clamped);
    } catch (_) {}

    if (clamped <= 0) {
      if (player.playing) {
        try {
          await player.pause();
        } catch (_) {}
      }
      return;
    }

    if (player.audioSource == null) {
      await _prepareAmbientSource(key, playIfReady: true);
    } else if (!player.playing) {
      try {
        await player.play();
      } catch (_) {
        await _prepareAmbientSource(key, playIfReady: true);
      }
    }
    notifyListeners();
  }

  Future<void> stopAll() async {
    _switchToken++;
    isMusicPlaying = false;
    isYoutubeRadioActive = false;
    notifyListeners();
    try {
      await _musicPlayer.stop().timeout(const Duration(seconds: 3));
    } catch (_) {}
    for (final player in _ambientPlayers.values) {
      try {
        await player.stop().timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _playerStateSub?.cancel();
    _musicPlayer.dispose();
    for (final player in _ambientPlayers.values) {
      player.dispose();
    }
    super.dispose();
  }
}