import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class MusicTrack {
  final String id;
  final String title;
  final String artistBpm;
  final String? assetPath;
  final String? url;

  const MusicTrack({
    required this.id,
    required this.title,
    required this.artistBpm,
    this.assetPath,
    this.url,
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
      id: 'late-night',
      title: 'Late Night Notes',
      artistBpm: 'Lofi Beats · 84 BPM',
      assetPath: 'assets/audio/lofi_late_night.mp3',
      url: 'https://cdn.pixabay.com/download/audio/2022/05/27/audio_1808fbf07a.mp3',
    ),
    MusicTrack(
      id: 'soft-piano',
      title: 'Quiet Library Piano',
      artistBpm: 'Piano Foco · 68 BPM',
      assetPath: 'assets/audio/piano_quiet.mp3',
      url: 'https://cdn.pixabay.com/download/audio/2022/10/25/audio_946b0939c8.mp3',
    ),
    MusicTrack(
      id: 'deep-synth',
      title: 'Horizon Pulse',
      artistBpm: 'Ambient Synth · 76 BPM',
      assetPath: 'assets/audio/synth_horizon.mp3',
      url: 'https://cdn.pixabay.com/download/audio/2022/08/02/audio_884fe92c21.mp3',
    ),
    MusicTrack(
      id: 'rain-study',
      title: 'Midnight Study Session',
      artistBpm: 'Chillhop · 80 BPM',
      assetPath: 'assets/audio/lofi_midnight.mp3',
      url: 'https://cdn.pixabay.com/download/audio/2022/03/15/audio_c8c8a73467.mp3',
    ),
  ];

  final Map<String, String> _ambientAssets = const {
    'chuva': 'assets/audio/amb_rain.mp3',
    'cafe': 'assets/audio/amb_cafe.mp3',
    'brisa': 'assets/audio/amb_breeze.mp3',
    'vento': 'assets/audio/amb_wind.mp3',
  };

  final Map<String, String> _ambientUrls = const {
    'chuva': 'https://cdn.pixabay.com/download/audio/2022/03/15/audio_c8c8a73467.mp3',
    'cafe': 'https://cdn.pixabay.com/download/audio/2022/03/10/audio_c8c8a73467.mp3',
    'brisa': 'https://cdn.pixabay.com/download/audio/2021/09/06/audio_884fe92c21.mp3',
    'vento': 'https://cdn.pixabay.com/download/audio/2022/02/22/audio_d1718ab41b.mp3',
  };

  int currentTrackIndex = 0;
  bool isMusicPlaying = false;
  String? musicError;

  final Map<String, double> ambientVolumes = {
    'chuva': 0.65,
    'cafe': 0.32,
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
      if (track.assetPath != null) {
        await _musicPlayer.setAsset(track.assetPath!);
      } else if (track.url != null) {
        await _musicPlayer.setUrl(track.url!);
      }
      if (autoPlay) {
        await _musicPlayer.play();
        isMusicPlaying = true;
      }
    } catch (_) {
      if (track.url != null) {
        try {
          await _musicPlayer.setUrl(track.url!);
          if (autoPlay) {
            await _musicPlayer.play();
            isMusicPlaying = true;
          }
          notifyListeners();
          return;
        } catch (_) {}
      }
      isMusicPlaying = false;
      musicError = 'Áudio indisponível no momento';
    }
    notifyListeners();
  }

  Future<void> _prepareAmbientSource(String key, {required bool playIfReady}) async {
    final player = _ambientPlayers[key];
    if (player == null) return;
    ambientErrors[key] = null;

    final assetPath = _ambientAssets[key];
    final fallbackUrl = _ambientUrls[key];

    try {
      if (assetPath != null) {
        await player.setAsset(assetPath);
      } else if (fallbackUrl != null) {
        await player.setUrl(fallbackUrl);
      }
      if (playIfReady) {
        await player.play();
      }
    } catch (_) {
      if (fallbackUrl != null) {
        try {
          await player.setUrl(fallbackUrl);
          if (playIfReady) {
            await player.play();
          }
          return;
        } catch (_) {}
      }
      ambientErrors[key] = 'Sem fonte de áudio';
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