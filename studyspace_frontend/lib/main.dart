import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_theme.dart';
import 'audio_mixer.dart';
import 'auth_provider.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'splash_space_screen.dart';
import 'study_provider.dart';
import 'youtube_embed.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProxyProvider<AuthProvider, StudyProvider>(
          create: (_) => StudyProvider(),
          update: (_, auth, previous) {
            final provider = previous ?? StudyProvider();
            provider.configureSession(
              api: auth.apiClient,
              userId: auth.isAuthenticated ? auth.currentUserId : null,
              onUnauthorized: () {
                auth.logout();
              },
            );
            return provider;
          },
        ),
        ChangeNotifierProvider(create: (_) => AudioMixerProvider()),
      ],
      child: const StudySpaceApp(),
    ),
  );
}

class StudySpaceApp extends StatelessWidget {
  const StudySpaceApp({super.key});

  Widget _wrapMobileFrame(BuildContext context, Widget child) {
    if (!kIsWeb) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 560;
        if (!isWide) {
          return child;
        }

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF141B18), Color(0xFF212B26)],
            ),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Container(
            width: 412,
            constraints: const BoxConstraints(maxHeight: 900),
            decoration: BoxDecoration(
              color: AppColors.bgPaper,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 36,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StudySpace',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.bgPaper,
        useMaterial3: true,
      ),
      onGenerateRoute: (_) {
        return MaterialPageRoute(
          settings: const RouteSettings(name: '/'),
          builder: (_) => const _EntryWithSplash(),
        );
      },
      builder: (context, child) {
        return _wrapMobileFrame(context, child ?? const SizedBox.shrink());
      },
      home: const _EntryWithSplash(),
    );
  }
}

class _EntryWithSplash extends StatefulWidget {
  const _EntryWithSplash();

  @override
  State<_EntryWithSplash> createState() => _EntryWithSplashState();
}

class _EntryWithSplashState extends State<_EntryWithSplash> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const AuthGate(),
        AnimatedOpacity(
          opacity: _done ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut,
          child: _done
              ? const SizedBox.shrink()
              : StudySpaceSplashScreen(
                  onFinished: () {
                    if (mounted) setState(() => _done = true);
                  },
                ),
        ),
      ],
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.bgPaper,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.cardPetroleum),
        ),
      );
    }

    if (!auth.isAuthenticated) {
      return const LoginScreen();
    }

    return const MainNavigationScreen();
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _abaAtual = 0;

  final List<Widget> _telas = const [
    FocoScreen(),
    AmbienteSonoroScreen(),
    MateriasEntregasScreen(),
    MetricasConfigScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final study = context.watch<StudyProvider>();
    if (!auth.isAuthenticated) {
      return const LoginScreen();
    }

    return Scaffold(
      backgroundColor: AppColors.bgPaper,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _abaAtual,
          children: _telas,
        ),
      ),
      bottomNavigationBar: study.modoUltraFoco
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.navBarDark,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildNavItem(0, Icons.timer_outlined, 'Foco'),
                      _buildNavItem(1, Icons.headphones_outlined, 'Rádio'),
                      _buildNavItem(2, Icons.menu_book_outlined, 'Matérias'),
                      _buildNavItem(3, Icons.bar_chart_rounded, 'Métricas'),
                      _buildNavItem(4, Icons.person_outline_rounded, 'Perfil'),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final ativo = _abaAtual == index;
    final cor = ativo
        ? AppColors.terracotta
        : AppColors.textMutedLight.withValues(alpha: 0.6);

    return GestureDetector(
      onTap: () => setState(() => _abaAtual = index),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: cor, size: 21),
          const SizedBox(height: 3),
          Text(
            label,
            style: AppTypography.body(
              size: 10,
              weight: ativo ? FontWeight.w700 : FontWeight.w500,
              color: cor,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TELA 01: ESPAÇO DE FOCO (TIMER + MODO ULTRA FOCO + ENTREGAS ABAIXO)
// ============================================================================
class FocoScreen extends StatelessWidget {
  const FocoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyProvider>();
    final audio = context.read<AudioMixerProvider>();
    final materiaAtual = study.materiaAtual;
    final pendentes = study.tarefas
        .where((t) => !((t['completed'] as bool?) ?? false))
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('HORA DE SE CONCENTRAR', style: AppTypography.eyebrow()),
                  const SizedBox(height: 4),
                  Text('Seu espaço de foco.', style: AppTypography.serifTitle()),
                ],
              ),
              GestureDetector(
                onTap: () async {
                  final ativar = !study.modoUltraFoco;
                  study.alternarModoUltraFoco(ativar);
                  if (ativar) {
                    await audio.stopAll();
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ativar
                              ? 'Modo Ultra Foco ativo: barra oculta e sons pausados.'
                              : 'Modo Ultra Foco desativado.',
                        ),
                      ),
                    );
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: study.modoUltraFoco
                        ? AppColors.terracotta
                        : AppColors.cardCream,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.black.withValues(alpha: 0.08)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        study.modoUltraFoco
                            ? Icons.do_not_disturb_on_rounded
                            : Icons.do_not_disturb_alt_rounded,
                        color: study.modoUltraFoco
                            ? AppColors.cardPetroleum
                            : AppColors.textDark,
                        size: 16,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        study.modoUltraFoco ? 'Sair DND' : 'Não Perturbe',
                        style: AppTypography.body(
                          size: 11,
                          weight: FontWeight.w700,
                          color: study.modoUltraFoco
                              ? AppColors.cardPetroleum
                              : AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1F352E), Color(0xFF14231E)],
              ),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: AppColors.cardPetroleum.withValues(alpha: 0.28),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildModePill(
                        titulo: 'Foco',
                        ativo: !study.modoPausa,
                        onTap: () => study.alternarModoFocoOuPausa(false),
                      ),
                      _buildModePill(
                        titulo: 'Pausa',
                        ativo: study.modoPausa,
                        onTap: () => study.alternarModoFocoOuPausa(true),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: () => _abrirSeletorDisciplina(context, study),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE59B66),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          materiaAtual != null
                              ? '${materiaAtual['name']} (${materiaAtual['focus_minutes'] ?? 25}m) ⌄'
                              : 'Adicionar matéria ⌄',
                          style: AppTypography.body(
                            size: 12,
                            weight: FontWeight.w600,
                            color: AppColors.textLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: 216,
                  height: 216,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 216,
                        height: 216,
                        child: CircularProgressIndicator(
                          value: study.progressoCircular,
                          strokeWidth: 4.5,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.terracotta),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            study.modoUltraFoco
                                ? 'ULTRA FOCO · DND'
                                : (study.modoPausa
                                    ? 'RESPIRE E DESCANSE'
                                    : 'AGORA, CONCENTRE-SE'),
                            style: AppTypography.eyebrow(
                                    color: AppColors.textMutedLight)
                                .copyWith(fontSize: 9),
                          ),
                          const SizedBox(height: 6),
                          Text(study.tempoFormatado,
                              style: AppTypography.timerDigits()),
                          const SizedBox(height: 6),
                          Text(
                            'Sessão ${study.ciclosConcluidosHoje + 1}',
                            style: AppTypography.body(
                              size: 11,
                              color: AppColors.textMutedLight
                                  .withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildControlSecondary(
                      icon: Icons.refresh_rounded,
                      onTap: study.resetarTimer,
                    ),
                    const SizedBox(width: 20),
                    GestureDetector(
                      onTap: () {
                        final vaiIniciar = !study.emExecucao;
                        study.iniciarOuPausarTimer();
                        if (vaiIniciar && !study.modoPausa) {
                          context
                              .read<AudioMixerProvider>()
                              .playMusicIfNeeded();
                        }
                      },
                      child: Container(
                        width: 66,
                        height: 66,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE3A06C),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          study.emExecucao
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: AppColors.cardPetroleum,
                          size: 32,
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    _buildControlSecondary(
                      icon: Icons.skip_next_rounded,
                      onTap: () =>
                          study.alternarModoFocoOuPausa(!study.modoPausa),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Entregas & Matérias',
                  style: AppTypography.serifTitle(size: 18)),
              Text(
                '${pendentes.length} pendentes · ${study.disciplinas.length} matérias',
                style: AppTypography.body(
                    size: 11, color: AppColors.textEyebrow),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (pendentes.isEmpty && study.disciplinas.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardCream,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'Cadastre matérias ou entregas na aba Matérias para acompanhar por aqui.',
                style:
                    AppTypography.body(size: 12, color: AppColors.textEyebrow),
              ),
            )
          else ...[
            ...pendentes.take(3).map(
                  (t) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.cardCream,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () =>
                              study.marcarTarefa(t['id'] as int, true),
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                  color: AppColors.textEyebrow, width: 1.5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t['title'],
                                style: AppTypography.body(
                                    size: 12, weight: FontWeight.w700),
                              ),
                              Text(
                                '${t['subject_name']} · ${t['due_label']}',
                                style: AppTypography.body(
                                    size: 10, color: AppColors.textEyebrow),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _buildModePill({
    required String titulo,
    required bool ativo,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: ativo ? AppColors.pillBeige : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Text(
          titulo,
          style: AppTypography.body(
            size: 12,
            weight: FontWeight.w700,
            color: ativo ? const Color(0xFF20312B) : AppColors.textMutedLight,
          ),
        ),
      ),
    );
  }

  Widget _buildControlSecondary({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: AppColors.textLight, size: 20),
      ),
    );
  }

  void _abrirSeletorDisciplina(BuildContext context, StudyProvider study) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardCream,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Selecionar disciplina',
                style: AppTypography.serifTitle(size: 18)),
            const SizedBox(height: 12),
            if (study.disciplinas.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Nenhuma matéria cadastrada ainda. Vá na aba Matérias para criar a primeira.',
                  style:
                      AppTypography.body(size: 12, color: AppColors.textEyebrow),
                ),
              ),
            ...study.disciplinas.map(
              (d) => ListTile(
                title: Text(
                  '${d['name']} · ${d['focus_minutes'] ?? 25}m foco / ${d['break_minutes'] ?? 5}m pausa',
                  style: AppTypography.body(weight: FontWeight.w700),
                ),
                trailing: study.disciplinaSelecionadaId == d['id']
                    ? const Icon(Icons.check_circle, color: AppColors.sageGreen)
                    : null,
                onTap: () {
                  study.selecionarDisciplina(d['id'] as int);
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TELA 02: RÁDIO DE FOCO (PLAYLIST OFFLINE + RÁDIO YOUTUBE SEPARADA + MIX)
// ============================================================================
class AmbienteSonoroScreen extends StatelessWidget {
  const AmbienteSonoroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioMixerProvider>();
    final track = audio.currentTrack;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('RÁDIO DE FOCO', style: AppTypography.eyebrow()),
          const SizedBox(height: 4),
          Text('Seu ambiente sonoro.', style: AppTypography.serifTitle()),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.cardCream,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF281E38), Color(0xFF141824)],
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.music_note_rounded,
                              color: AppColors.terracotta, size: 18),
                          const SizedBox(height: 2),
                          Text(
                            'OFFLINE',
                            style: AppTypography.eyebrow(
                                    color: AppColors.textLight)
                                .copyWith(fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            audio.musicError ??
                                (audio.isMusicPlaying
                                    ? 'TOCANDO AGORA'
                                    : (audio.isYoutubeRadioActive
                                        ? 'PAUSADA (YOUTUBE ATIVO)'
                                        : 'SELECIONADA')),
                            style: AppTypography.eyebrow(
                                    color: audio.musicError != null
                                        ? AppColors.dangerRed
                                        : AppColors.terracottaDeep)
                                .copyWith(fontSize: 9),
                          ),
                          const SizedBox(height: 2),
                          Text(track.title,
                              style: AppTypography.serifTitle(size: 16)),
                          const SizedBox(height: 2),
                          Text(
                            track.category,
                            style: AppTypography.body(
                                size: 11, color: AppColors.textEyebrow),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: audio.previousTrack,
                      icon: const Icon(Icons.skip_previous_rounded,
                          color: AppColors.textDark),
                    ),
                    GestureDetector(
                      onTap: audio.toggleMusic,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          color: Color(0xFF273A33),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          audio.isMusicPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: audio.nextTrack,
                      icon: const Icon(Icons.skip_next_rounded,
                          color: AppColors.textDark),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Músicas armazenadas',
                      style: AppTypography.body(
                          size: 11,
                          weight: FontWeight.w600,
                          color: AppColors.textEyebrow),
                    ),
                    GestureDetector(
                      onTap: audio.importarMusicaDoAparelho,
                      child: Text(
                        '+ Importar do celular',
                        style: AppTypography.body(
                          size: 11,
                          weight: FontWeight.w700,
                          color: AppColors.terracottaDeep,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(audio.playlist.length, (idx) {
                    final item = audio.playlist[idx];
                    final selected = !audio.isYoutubeRadioActive &&
                        idx == audio.currentTrackIndex;
                    return GestureDetector(
                      onTap: () => audio.selectTrack(idx),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.cardPetroleum
                              : AppColors.bgPaper,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          item.title,
                          style: AppTypography.body(
                            size: 11,
                            weight: FontWeight.w700,
                            color: selected
                                ? AppColors.textLight
                                : AppColors.textDark,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.cardCream,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: audio.isYoutubeRadioActive
                    ? AppColors.terracotta
                    : Colors.black.withValues(alpha: 0.06),
                width: audio.isYoutubeRadioActive ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.smart_display_rounded,
                            color: Color(0xFFFF0033), size: 20),
                        const SizedBox(width: 8),
                        Text('Rádio YouTube ao Vivo',
                            style: AppTypography.serifTitle(size: 17)),
                      ],
                    ),
                    if (audio.isYoutubeRadioActive)
                      TextButton(
                        onPressed: audio.desativarRadioYoutube,
                        child: Text(
                          'Desativar',
                          style: AppTypography.body(
                            size: 11,
                            weight: FontWeight.w700,
                            color: AppColors.dangerRed,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (audio.isYoutubeRadioActive &&
                    audio.youtubeVideoId != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: YoutubeEmbedPlayer(videoId: audio.youtubeVideoId!),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Rádio YouTube ativa — músicas offline pausadas automaticamente.',
                    style: AppTypography.body(
                      size: 11,
                      weight: FontWeight.w600,
                      color: AppColors.terracottaDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                ] else if (audio.youtubeThumbnailUrl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      alignment: Alignment.bottomLeft,
                      children: [
                        Image.network(
                          audio.youtubeThumbnailUrl!,
                          height: 140,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            height: 110,
                            color: AppColors.bgPaper,
                            alignment: Alignment.center,
                            child: const Text('Thumbnail indisponível'),
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          color: Colors.black.withValues(alpha: 0.65),
                          child: Text(
                            'Thumbnail carregada · Toque em "Ativar" para ouvir',
                            style: AppTypography.body(
                              size: 11,
                              weight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _modalConfigurarYoutube(context, audio),
                        icon: const Icon(Icons.link_rounded, size: 17),
                        label: Text(
                          audio.youtubeUrl.isEmpty
                              ? 'Colar link da live / vídeo'
                              : 'Trocar link do YouTube',
                          style: AppTypography.body(
                              size: 12, weight: FontWeight.w700),
                        ),
                      ),
                    ),
                    if (audio.youtubeUrl.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: audio.isYoutubeRadioActive
                              ? AppColors.dangerRed
                              : AppColors.cardPetroleum,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          if (audio.isYoutubeRadioActive) {
                            audio.desativarRadioYoutube();
                          } else {
                            audio.ativarRadioYoutube(audio.youtubeUrl);
                          }
                        },
                        child: Text(
                            audio.isYoutubeRadioActive ? 'Parar' : 'Ativar'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMusicServiceBadge(
                  context: context,
                  titulo: 'Spotify',
                  subtitulo: 'Abrir Spotify',
                  icone: Icons.graphic_eq_rounded,
                  corDestaque: const Color(0xFF1DB954),
                  webUri: Uri.parse('https://open.spotify.com'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMusicServiceBadge(
                  context: context,
                  titulo: 'Apple Music',
                  subtitulo: 'Abrir Apple Music',
                  icone: Icons.library_music_rounded,
                  corDestaque: const Color(0xFFFA243C),
                  webUri: Uri.parse('https://music.apple.com'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Mix de ambiente',
                  style: AppTypography.serifTitle(size: 18)),
              Text('Ajuste ao seu espaço',
                  style:
                      AppTypography.body(size: 11, color: AppColors.textEyebrow)),
            ],
          ),
          const SizedBox(height: 12),
          _buildSliderAmbiente(
            icone: Icons.water_drop_rounded,
            titulo: 'Chuva suave',
            erro: audio.ambientErrors['chuva'],
            valor: audio.ambientVolumes['chuva'] ?? 0.0,
            onChanged: (v) => audio.setAmbientVolume('chuva', v),
          ),
          const SizedBox(height: 10),
          _buildSliderAmbiente(
            icone: Icons.coffee_rounded,
            titulo: 'Café distante',
            erro: audio.ambientErrors['cafe'],
            valor: audio.ambientVolumes['cafe'] ?? 0.0,
            onChanged: (v) => audio.setAmbientVolume('cafe', v),
          ),
          const SizedBox(height: 10),
          _buildSliderAmbiente(
            icone: Icons.air_rounded,
            titulo: 'Brisa nas folhas',
            erro: audio.ambientErrors['brisa'],
            valor: audio.ambientVolumes['brisa'] ?? 0.0,
            onChanged: (v) => audio.setAmbientVolume('brisa', v),
          ),
          const SizedBox(height: 10),
          _buildSliderAmbiente(
            icone: Icons.nights_stay_rounded,
            titulo: 'Vento & noite',
            erro: audio.ambientErrors['vento'],
            valor: audio.ambientVolumes['vento'] ?? 0.0,
            onChanged: (v) => audio.setAmbientVolume('vento', v),
          ),
        ],
      ),
    );
  }

  void _modalConfigurarYoutube(
      BuildContext context, AudioMixerProvider audio) {
    final urlCtrl = TextEditingController(text: audio.youtubeUrl);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardCream,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Link da Live / Vídeo do YouTube',
                style: AppTypography.serifTitle(size: 19)),
            const SizedBox(height: 12),
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Cole o URL do YouTube (ex: youtube.com/watch?v=...)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.cardPetroleum,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (urlCtrl.text.trim().isEmpty) return;
                  await audio.ativarRadioYoutube(urlCtrl.text);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Salvar e Ativar Rádio YouTube'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _abrirServicoExterno(
    BuildContext context, {
    required String nomeServico,
    required Uri webUri,
  }) async {
    try {
      final abriu = await launchUrl(
        webUri,
        mode: LaunchMode.externalApplication,
      );
      if (abriu) return;
    } catch (_) {}

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível abrir o $nomeServico.'),
        ),
      );
    }
  }

  Widget _buildMusicServiceBadge({
    required BuildContext context,
    required String titulo,
    required String subtitulo,
    required IconData icone,
    required Color corDestaque,
    required Uri webUri,
  }) {
    return GestureDetector(
      onTap: () => _abrirServicoExterno(
        context,
        nomeServico: titulo,
        webUri: webUri,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardCream,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Icon(icone, color: corDestaque, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      style: AppTypography.body(
                          size: 12, weight: FontWeight.w700)),
                  Text(subtitulo,
                      style: AppTypography.body(
                          size: 10, color: AppColors.textEyebrow)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliderAmbiente({
    required IconData icone,
    required String titulo,
    required String? erro,
    required double valor,
    required ValueChanged<double> onChanged,
  }) {
    final ativo = valor > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardCream,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ativo ? AppColors.terracotta : AppColors.bgPaper,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icone,
              size: 19,
              color: ativo ? AppColors.cardPetroleum : AppColors.textEyebrow,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(titulo,
                        style: AppTypography.body(
                            size: 13, weight: FontWeight.w700)),
                    Text(
                      erro ?? '${(valor * 100).round()}%',
                      style: AppTypography.eyebrow(
                        color: erro != null
                            ? AppColors.dangerRed
                            : AppColors.textDark,
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 4,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 7),
                    overlayShape: SliderComponentShape.noOverlay,
                    activeTrackColor: AppColors.terracotta,
                    inactiveTrackColor: AppColors.bgPaper,
                    thumbColor: AppColors.textDark,
                  ),
                  child: Slider(value: valor, onChanged: onChanged),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TELA 03: SUAS MATÉRIAS & ENTREGAS (DESCRIÇÃO, EDITAR E EXCLUIR)
// ============================================================================
class MateriasEntregasScreen extends StatelessWidget {
  const MateriasEntregasScreen({super.key});

  Color _parseCor(String? hex) {
    if (hex == 'sage') return AppColors.sageGreen;
    if (hex == 'lilac') return AppColors.softLilac;
    return AppColors.terracotta;
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyProvider>();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ORGANIZAÇÃO ACADÊMICA', style: AppTypography.eyebrow()),
                  const SizedBox(height: 4),
                  Text('Suas matérias.', style: AppTypography.serifTitle()),
                ],
              ),
              IconButton(
                onPressed: () => _modalDisciplina(context, study, null),
                style: IconButton.styleFrom(
                    backgroundColor: AppColors.cardPetroleum),
                icon: const Icon(Icons.add,
                    color: AppColors.textLight, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.cardCream,
              borderRadius: BorderRadius.circular(20),
            ),
            child: study.disciplinas.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Toque no "+" acima para cadastrar suas disciplinas do semestre.',
                        textAlign: TextAlign.center,
                        style: AppTypography.body(
                            size: 12, color: AppColors.textEyebrow),
                      ),
                    ),
                  )
                : Column(
                    children: study.disciplinas.map((d) {
                      final totalSeg = study.segundosTotaisDisciplina(d);
                      final metaSeg = ((d['goal_minutes'] as int?) ?? 1200) * 60;
                      final progresso = metaSeg > 0
                          ? (totalSeg / metaSeg).clamp(0.0, 1.0)
                          : 0.0;
                      final horas = totalSeg ~/ 3600;
                      final mins = (totalSeg % 3600) ~/ 60;
                      final segs = totalSeg % 60;
                      final cor = _parseCor(d['color'] as String?);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                      color: cor, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${d['name']} · ${d['focus_minutes'] ?? 25}/${d['break_minutes'] ?? 5}m',
                                    style: AppTypography.body(
                                        size: 13, weight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  '${horas}h ${mins.toString().padLeft(2, '0')}m ${segs.toString().padLeft(2, '0')}s',
                                  style: AppTypography.eyebrow(
                                      color: AppColors.textDark),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      _modalDisciplina(context, study, d),
                                  icon: const Icon(Icons.tune_rounded,
                                      size: 18, color: AppColors.textEyebrow),
                                  tooltip: 'Configurar matéria',
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: progresso,
                                minHeight: 6,
                                backgroundColor: AppColors.bgPaper,
                                valueColor: AlwaysStoppedAnimation<Color>(cor),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 26),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Próximas entregas',
                  style: AppTypography.serifTitle(size: 19)),
              GestureDetector(
                onTap: () => _modalTarefa(context, study, null),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: AppColors.cardCream,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add,
                      size: 18, color: AppColors.textDark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (study.tarefas.isEmpty)
            Text(
              'Nenhuma entrega pendente. Clique em "+" para adicionar.',
              style: AppTypography.body(size: 12, color: AppColors.textEyebrow),
            ),
          ...study.tarefas.map((t) {
            final concluida = (t['completed'] as bool?) ?? false;
            final desc = (t['description'] as String?) ?? '';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.cardCream,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: GestureDetector(
                      onTap: () =>
                          study.marcarTarefa(t['id'] as int, !concluida),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: concluida
                              ? const Color(0xFF6D9482)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: concluida
                                ? const Color(0xFF6D9482)
                                : AppColors.textEyebrow,
                            width: 1.5,
                          ),
                        ),
                        child: concluida
                            ? const Icon(Icons.check,
                                size: 14, color: Colors.white)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t['title'],
                          style: AppTypography.body(
                            size: 13,
                            weight: FontWeight.w700,
                            color: concluida
                                ? AppColors.textEyebrow
                                : AppColors.textDark,
                          ).copyWith(
                              decoration: concluida
                                  ? TextDecoration.lineThrough
                                  : null),
                        ),
                        if (desc.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            desc,
                            style: AppTypography.body(
                                size: 11, color: AppColors.textDark),
                          ),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          t['subject_name'],
                          style: AppTypography.body(
                              size: 11, color: AppColors.textEyebrow),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFE8A171).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          t['due_label'],
                          style: AppTypography.body(
                            size: 10,
                            weight: FontWeight.w700,
                            color: AppColors.terracottaDeep,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () => _modalTarefa(context, study, t),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.edit_outlined,
                                  size: 16, color: AppColors.textEyebrow),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => study.excluirTarefa(t['id'] as int),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.delete_outline_rounded,
                                  size: 16, color: AppColors.dangerRed),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  void _modalDisciplina(
    BuildContext context,
    StudyProvider study,
    Map<String, dynamic>? existente,
  ) {
    final isEdit = existente != null;
    final nomeCtrl = TextEditingController(text: existente?['name'] ?? '');
    final metaHorasInicial =
        (((existente?['goal_minutes'] as int?) ?? 1200) ~/ 60).toString();
    final focoInicial = ((existente?['focus_minutes'] as int?) ?? 25).toString();
    final pausaInicial = ((existente?['break_minutes'] as int?) ?? 5).toString();

    final metaCtrl = TextEditingController(text: metaHorasInicial);
    final focoCtrl = TextEditingController(text: focoInicial);
    final pausaCtrl = TextEditingController(text: pausaInicial);

    String corSelecionada = (existente?['color'] as String?) ?? 'terracotta';
    bool arquivada = (existente?['archived'] as bool?) ?? false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardCream,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEdit ? 'Configurar Disciplina' : 'Nova Disciplina',
                style: AppTypography.serifTitle(size: 20),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(
                    labelText: 'Nome da matéria (ex: Cálculo II)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: metaCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Meta (horas)',
                          border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: focoCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Foco (min)',
                          border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: pausaCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Pausa (min)',
                          border: OutlineInputBorder()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('Cor: ',
                      style: AppTypography.body(weight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  _chipCor('terracotta', AppColors.terracotta, corSelecionada,
                      (c) => setModalState(() => corSelecionada = c)),
                  const SizedBox(width: 8),
                  _chipCor('sage', AppColors.sageGreen, corSelecionada,
                      (c) => setModalState(() => corSelecionada = c)),
                  const SizedBox(width: 8),
                  _chipCor('lilac', AppColors.softLilac, corSelecionada,
                      (c) => setModalState(() => corSelecionada = c)),
                ],
              ),
              if (isEdit) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Arquivar matéria',
                      style:
                          AppTypography.body(size: 12, weight: FontWeight.w700)),
                  value: arquivada,
                  onChanged: (v) => setModalState(() => arquivada = v),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (isEdit) ...[
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.dangerRed,
                        side: const BorderSide(color: AppColors.dangerRed),
                      ),
                      onPressed: () async {
                        await study.excluirDisciplina(existente['id'] as int);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Excluir'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.cardPetroleum,
                          foregroundColor: Colors.white),
                      onPressed: () async {
                        final nome = nomeCtrl.text.trim();
                        if (nome.isEmpty) return;
                        final metaH = int.tryParse(metaCtrl.text) ?? 20;
                        final focoM = int.tryParse(focoCtrl.text) ?? 25;
                        final pausaM = int.tryParse(pausaCtrl.text) ?? 5;

                        if (isEdit) {
                          await study.editarDisciplina(
                            id: existente['id'] as int,
                            nome: nome,
                            cor: corSelecionada,
                            metaHoras: metaH,
                            focoMinutos: focoM,
                            pausaMinutos: pausaM,
                            arquivada: arquivada,
                          );
                        } else {
                          await study.adicionarDisciplina(
                            nome: nome,
                            cor: corSelecionada,
                            metaHoras: metaH,
                            focoMinutos: focoM,
                            pausaMinutos: pausaM,
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child:
                          Text(isEdit ? 'Salvar Configurações' : 'Salvar Matéria'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipCor(
      String id, Color cor, String atual, ValueChanged<String> onSelect) {
    return GestureDetector(
      onTap: () => onSelect(id),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: cor,
          shape: BoxShape.circle,
          border: atual == id
              ? Border.all(color: AppColors.textDark, width: 2.5)
              : null,
        ),
      ),
    );
  }

  void _modalTarefa(
    BuildContext context,
    StudyProvider study,
    Map<String, dynamic>? existente,
  ) {
    final isEdit = existente != null;
    final tituloCtrl = TextEditingController(text: existente?['title'] ?? '');
    final descCtrl =
        TextEditingController(text: existente?['description'] ?? '');
    final prazoCtrl =
        TextEditingController(text: existente?['due_label'] ?? 'Hoje, 18:00');
    int? subjectId = existente?['subject_id'] as int? ??
        (study.disciplinas.isNotEmpty
            ? (study.disciplinas.first['id'] as int)
            : null);
    String matSelecionada = existente?['subject_name'] as String? ??
        (study.disciplinas.isNotEmpty
            ? (study.disciplinas.first['name'] as String)
            : 'Geral');
    bool completed = (existente?['completed'] as bool?) ?? false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardCream,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isEdit ? 'Editar Entrega' : 'Nova Entrega',
                  style: AppTypography.serifTitle(size: 20)),
              const SizedBox(height: 14),
              TextField(
                controller: tituloCtrl,
                decoration: const InputDecoration(
                    labelText: 'Título da entrega',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'Descrição (opcional)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              if (study.disciplinas.isNotEmpty) ...[
                DropdownButtonFormField<int>(
                  initialValue: subjectId,
                  decoration: const InputDecoration(
                    labelText: 'Disciplina',
                    border: OutlineInputBorder(),
                  ),
                  items: study.disciplinas
                      .map(
                        (d) => DropdownMenuItem<int>(
                          value: d['id'] as int,
                          child: Text(d['name'] as String),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id != null) {
                      final achada = study.disciplinas
                          .firstWhere((item) => item['id'] == id);
                      setModalState(() {
                        subjectId = id;
                        matSelecionada = achada['name'] as String;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: prazoCtrl,
                decoration: const InputDecoration(
                    labelText: 'Prazo (ex: Hoje, 18:00)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (isEdit) ...[
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.dangerRed,
                        side: const BorderSide(color: AppColors.dangerRed),
                      ),
                      onPressed: () async {
                        await study.excluirTarefa(existente['id'] as int);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Excluir'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.cardPetroleum,
                          foregroundColor: Colors.white),
                      onPressed: () async {
                        if (tituloCtrl.text.trim().isEmpty) return;
                        if (isEdit) {
                          await study.editarTarefa(
                            id: existente['id'] as int,
                            titulo: tituloCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            subjectId: subjectId,
                            disciplinaNome: matSelecionada,
                            prazo: prazoCtrl.text.trim(),
                            completed: completed,
                          );
                        } else {
                          await study.adicionarTarefa(
                            titulo: tituloCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            subjectId: subjectId,
                            disciplinaNome: matSelecionada,
                            prazo: prazoCtrl.text.trim(),
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(
                          isEdit ? 'Salvar Alterações' : 'Adicionar Entrega'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// TELA 04: MÉTRICAS & PRIVACIDADE
// ============================================================================
class MetricasConfigScreen extends StatelessWidget {
  const MetricasConfigScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyProvider>();
    final totalSeg = study.totalSegundosFocadosAoVivo;
    final horas = totalSeg ~/ 3600;
    final mins = (totalSeg % 3600) ~/ 60;
    final segs = totalSeg % 60;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DESEMPENHO & CONTA', style: AppTypography.eyebrow()),
          const SizedBox(height: 4),
          Text('Suas métricas.', style: AppTypography.serifTitle()),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1F352E), Color(0xFF14231E)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TEMPO TOTAL FOCADO',
                    style:
                        AppTypography.eyebrow(color: AppColors.textMutedLight)),
                const SizedBox(height: 6),
                Text(
                  '${horas}h ${mins.toString().padLeft(2, '0')}m ${segs.toString().padLeft(2, '0')}s',
                  style: AppTypography.timerDigits().copyWith(fontSize: 30),
                ),
                const SizedBox(height: 6),
                Text(
                  '${study.ciclosConcluidosHoje} sessões concluídas hoje',
                  style: AppTypography.body(
                      size: 12, color: AppColors.terracotta),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text('Privacidade & Dados', style: AppTypography.serifTitle(size: 18)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardCream,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Seus dados são salvos na sua conta no servidor e isolados por usuário.',
                  style: AppTypography.body(size: 12),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.dangerRed,
                      side: BorderSide(color: Colors.red.shade300),
                    ),
                    onPressed: () async {
                      final confirmar = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Confirmar exclusão'),
                          content: const Text(
                              'Tem certeza de que deseja excluir todas as matérias, entregas e sessões desta conta?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancelar'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Excluir tudo'),
                            ),
                          ],
                        ),
                      );
                      if (confirmar == true) {
                        await study.resetarDadosUsuario();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Dados da conta removidos.')),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.delete_forever_rounded, size: 18),
                    label: const Text('Excluir Dados da Conta'),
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