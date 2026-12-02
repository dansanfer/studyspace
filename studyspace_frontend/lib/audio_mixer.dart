import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class MusicTrack {
  final String id;
  final String title;
  final String artistBpm;
  final String assetPath;

  const MusicTrack({
    required this.id,
    required this.title,
    required this.artistBpm,
    required this.assetPath,
  });
}

class AudioMixerProvider extends ChangeNotifier {
  final AudioPlayer _musicPlayer = AudioPlayer();
  final Map<String, AudioPlayer> _ambientPlayers = {
    'chuva': AudioPlayer(),
    'cafe': AudioPlayer(),
    'brisa': AudioPlayer(),
    'vento': AudioPlayer(),
  };

  final List<MusicTrack> playlist = const [
    MusicTrack(
      id: 'lofi-1',
      title: 'Late Night Notes',
      artistBpm: 'Lofi Beats · 84 BPM',
      assetPath: 'assets/audio/lofi_1.mp3',
    ),
    MusicTrack(
      id: 'lofi-2',
      title: 'Midnight Study Session',
      artistBpm: 'Chillhop · 80 BPM',
      assetPath: 'assets/audio/lofi_2.mp3',
    ),
    MusicTrack(
      id: 'piano-focus',
      title: 'Quiet Library Piano',
      artistBpm: 'Piano Foco · 68 BPM',
      assetPath: 'assets/audio/piano_focus.mp3',
    ),
    MusicTrack(
      id: 'ambient-synth',
      title: 'Horizon Pulse',
      artistBpm: 'Ambient Synth · 76 BPM',
      assetPath: 'assets/audio/ambient_synth.mp3',
    ),
  ];

  final Map<String, String> _ambientAssets = const {
    'chuva': 'assets/audio/rain.mp3',
    'cafe': 'assets/audio/cafe.mp3',
    'brisa': 'assets/audio/forest_breeze.mp3',
    'vento': 'assets/audio/night_wind.mp3',
  };

  int currentTrackIndex = 0;
  bool isMusicPlaying = false;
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

  MusicTrack get currentTrack => playlist[currentTrackIndex];

  AudioMixerProvider() {
    _initAudio();
  }

  Future<void> _initAudio() async {
    await _musicPlayer.setLoopMode(LoopMode.one);
    await _loadTrackSource(currentTrackIndex, autoPlay: false);

    for (final entry in _ambientPlayers.entries) {
      final key = entry.key;
      final player = entry.value;
      await player.setLoopMode(LoopMode.one);
      final vol = ambientVolumes[key] ?? 0.0;
      await player.setVolume(vol);
      if (vol > 0) {
        await _prepareAmbientSource(key, playIfReady: false);
      }
    }
  }

  Future<void> _loadTrackSource(int index, {required bool autoPlay}) async {
    currentTrackIndex = index;
    musicError = null;
    notifyListeners();

    final track = playlist[currentTrackIndex];
    try {
      await _musicPlayer.setAsset(track.assetPath);
      if (autoPlay) {
        await _musicPlayer.play();
        isMusicPlaying = true;
      }
    } catch (_) {
      isMusicPlaying = false;
      musicError = 'Arquivo não encontrado em ${track.assetPath}';
    }
    notifyListeners();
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
      await player.setAsset(assetPath);
      if (playIfReady) {
        await player.play();
      }
    } catch (_) {
      ambientErrors[key] = 'Arquivo não encontrado em $assetPath';
    }
  }

  Future<void> toggleMusic() async {
    if (isMusicPlaying) {
      await _musicPlayer.pause();
      isMusicPlaying = false;
      notifyListeners();
      return;
    }

    if (_musicPlayer.audioSource == null) {
      await _loadTrackSource(currentTrackIndex, autoPlay: true);
      return;
    }

    try {
      await _musicPlayer.play();
      isMusicPlaying = true;
      musicError = null;
    } catch (_) {
      await _loadTrackSource(currentTrackIndex, autoPlay: true);
    }
    notifyListeners();
  }

  Future<void> selectTrack(int index) async {
    if (index < 0 || index >= playlist.length) return;
    await _loadTrackSource(index, autoPlay: isMusicPlaying);
  }

  Future<void> nextTrack() async {
    final next = (currentTrackIndex + 1) % playlist.length;
    await selectTrack(next);
  }

  Future<void> previousTrack() async {
    final prev = (currentTrackIndex - 1 + playlist.length) % playlist.length;
    await selectTrack(prev);
  }

  Future<void> setAmbientVolume(String key, double value) async {
    final clamped = value.clamp(0.0, 1.0);
    ambientVolumes[key] = clamped;
    notifyListeners();

    final player = _ambientPlayers[key];
    if (player == null) return;

    await player.setVolume(clamped);

    if (clamped <= 0) {
      if (player.playing) {
        await player.pause();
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
    isMusicPlaying = false;
    await _musicPlayer.stop();
    for (final player in _ambientPlayers.values) {
      await player.stop();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _musicPlayer.dispose();
    for (final player in _ambientPlayers.values) {
      player.dispose();
    }
    super.dispose();
  }
}