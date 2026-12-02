import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class MusicTrack {
  final String id;
  final String title;
  final String category;
  final String? assetPath;
  final String? streamUrl;
  final bool isLiveStream;

  const MusicTrack({
    required this.id,
    required this.title,
    required this.category,
    this.assetPath,
    this.streamUrl,
    this.isLiveStream = false,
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

  List<MusicTrack> get playlist => [..._basePlaylist, ..._customTracks];

  final Map<String, String> _ambientAssets = const {
    'chuva': 'assets/audio/rain.mp3',
    'cafe': 'assets/audio/cafe.mp3',
    'brisa': 'assets/audio/forest_breeze.mp3',
    'vento': 'assets/audio/night_wind.mp3',
  };

  int currentTrackIndex = 0;
  bool isMusicPlaying = false;
  bool isSwitchingTrack = false;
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

  AudioMixerProvider() {
    _initAudio();
  }

  Future<void> _initAudio() async {
    await _musicPlayer.setLoopMode(LoopMode.one);
    await _loadTrackSource(0, autoPlay: false, forceReload: true);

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

  Future<void> adicionarFaixaOuStream({
    required String titulo,
    required String fonte,
    bool aoVivo = false,
  }) async {
    final limpo = fonte.trim();
    if (limpo.isEmpty) return;

    final track = MusicTrack(
      id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
      title: titulo.trim().isEmpty ? 'Áudio Personalizado' : titulo.trim(),
      category: aoVivo ? 'Rádio Lo-Fi ao Vivo' : 'Áudio Personalizado',
      streamUrl: limpo,
      isLiveStream: aoVivo,
    );

    _customTracks.add(track);
    final novoIndex = playlist.length - 1;
    notifyListeners();
    await selectTrack(novoIndex, autoPlayWhenSelected: true);
  }

  Future<void> _loadTrackSource(
    int index, {
    required bool autoPlay,
    bool forceReload = false,
  }) async {
    if (isSwitchingTrack) return;
    final list = playlist;
    if (index < 0 || index >= list.length) return;

    isSwitchingTrack = true;
    final previousIndex = currentTrackIndex;
    currentTrackIndex = index;
    musicError = null;
    notifyListeners();

    final track = list[currentTrackIndex];

    try {
      if (forceReload || previousIndex != index || _musicPlayer.audioSource == null) {
        await _musicPlayer.stop();
        if (track.assetPath != null) {
          await _musicPlayer.setAudioSource(
            AudioSource.asset(
              track.assetPath!,
              tag: '${track.id}-${DateTime.now().microsecondsSinceEpoch}',
            ),
            preload: true,
          );
        } else if (track.streamUrl != null) {
          await _musicPlayer.setAudioSource(
            AudioSource.uri(
              Uri.parse(track.streamUrl!),
              tag: '${track.id}-${DateTime.now().microsecondsSinceEpoch}',
            ),
            preload: !track.isLiveStream,
          );
        }
      }

      if (autoPlay) {
        await _musicPlayer.play();
        isMusicPlaying = true;
      } else {
        isMusicPlaying = false;
      }
    } catch (_) {
      isMusicPlaying = false;
      musicError = track.isLiveStream
          ? 'Stream indisponível ou bloqueada na rede'
          : 'Não foi possível carregar o áudio';
    } finally {
      isSwitchingTrack = false;
      notifyListeners();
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
      await player.stop();
      await player.setAudioSource(
        AudioSource.asset(
          assetPath,
          tag: 'amb-$key-${DateTime.now().microsecondsSinceEpoch}',
        ),
        preload: true,
      );
      if (playIfReady) {
        await player.play();
      }
    } catch (_) {
      ambientErrors[key] = 'Arquivo não encontrado em $assetPath';
    }
  }

  Future<void> toggleMusic() async {
    if (isSwitchingTrack) return;

    if (isMusicPlaying) {
      await _musicPlayer.pause();
      isMusicPlaying = false;
      notifyListeners();
      return;
    }

    try {
      if (_musicPlayer.audioSource == null) {
        await _loadTrackSource(
          currentTrackIndex,
          autoPlay: true,
          forceReload: true,
        );
      } else {
        await _musicPlayer.play();
        isMusicPlaying = true;
        musicError = null;
        notifyListeners();
      }
    } catch (_) {
      await _loadTrackSource(
        currentTrackIndex,
        autoPlay: true,
        forceReload: true,
      );
    }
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