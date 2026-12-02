import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_theme.dart';
import 'audio_mixer.dart';
import 'auth_provider.dart';
import 'study_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passFormKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _courseCtrl;
  late TextEditingController _goalCtrl;
  late TextEditingController _currentPassCtrl;
  late TextEditingController _newPassCtrl;
  bool _saving = false;
  bool _savingPass = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _courseCtrl = TextEditingController(text: user?.course ?? '');
    _goalCtrl =
        TextEditingController(text: (user?.dailyGoalMinutes ?? 120).toString());
    _currentPassCtrl = TextEditingController();
    _newPassCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _courseCtrl.dispose();
    _goalCtrl.dispose();
    _currentPassCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final ok = await context.read<AuthProvider>().updateProfile(
          name: _nameCtrl.text,
          course: _courseCtrl.text,
          dailyGoalMinutes: int.tryParse(_goalCtrl.text) ?? 120,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Perfil atualizado com sucesso!'
              : (context.read<AuthProvider>().errorMessage ??
                  'Não foi possível salvar o perfil.'),
        ),
      ),
    );
  }

  Future<void> _savePassword() async {
    if (!_passFormKey.currentState!.validate()) return;

    setState(() => _savingPass = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.changePassword(
      currentPassword: _currentPassCtrl.text,
      newPassword: _newPassCtrl.text,
    );
    if (!mounted) return;
    setState(() => _savingPass = false);

    if (ok) {
      _currentPassCtrl.clear();
      _newPassCtrl.clear();
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Senha atualizada no banco com sucesso!'
              : (auth.errorMessage ?? 'Não foi possível alterar a senha.'),
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    final study = context.read<StudyProvider>();
    final audio = context.read<AudioMixerProvider>();

    await audio.stopAll();
    if (!mounted) return;

    study.configureSession(
      api: auth.apiClient,
      userId: null,
      onUnauthorized: () {},
    );

    await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CONTA & SESSÃO', style: AppTypography.eyebrow()),
          const SizedBox(height: 4),
          Text('Seu perfil.', style: AppTypography.serifTitle()),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.cardCream,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        size: 16,
                        color: AppColors.terracottaDeep,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          user?.email ?? '',
                          style: AppTypography.eyebrow(
                            color: AppColors.terracottaDeep,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nome',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Informe seu nome (mínimo 2 caracteres)'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _courseCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Curso',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Informe seu curso'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _goalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Meta diária de foco (minutos)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final val = int.tryParse(v ?? '');
                      if (val == null || val < 15 || val > 720) {
                        return 'Escolha entre 15 e 720 minutos';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cardPetroleum,
                        foregroundColor: AppColors.textLight,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Salvando...' : 'Salvar Perfil'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.cardCream,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
            ),
            child: Form(
              key: _passFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Alterar senha',
                      style: AppTypography.serifTitle(size: 17)),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _currentPassCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Senha atual',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Informe sua senha atual'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _newPassCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Nova senha (mínimo 8 caracteres)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.length < 8)
                        ? 'A nova senha deve ter ao menos 8 caracteres'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cardPetroleum,
                        foregroundColor: AppColors.textLight,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _savingPass ? null : _savePassword,
                      child:
                          Text(_savingPass ? 'Atualizando...' : 'Salvar Senha'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.dangerRed,
                side: const BorderSide(color: AppColors.dangerRed),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sair da Conta com Segurança'),
            ),
          ),
        ],
      ),
    );
  }
}