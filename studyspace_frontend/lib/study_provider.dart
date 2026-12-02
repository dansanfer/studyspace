import 'dart:async';
import 'package:flutter/material.dart';
import 'api_client.dart';

class StudyProvider extends ChangeNotifier {
  ApiClient? _api;
  VoidCallback? _onUnauthorized;

  String? _boundUserId;
  List<Map<String, dynamic>> disciplinas = [];
  List<Map<String, dynamic>> tarefas = [];
  int? disciplinaSelecionadaId;
  int totalMinutosHistorico = 0;
  int _segundosFocadosSessao = 0;
  final Map<int, int> _segundosExtrasPorDisciplina = {};
  bool carregandoDados = false;
  String? ultimoErro;

  int segundosRestantes = 25 * 60;
  int tempoTotalCiclo = 25 * 60;
  bool emExecucao = false;
  bool modoPausa = false;
  bool modoUltraFoco = false;
  int ciclosConcluidosHoje = 0;
  Timer? _timer;

  void configureSession({
    required ApiClient api,
    required String? userId,
    required VoidCallback onUnauthorized,
  }) {
    _api = api;
    _onUnauthorized = onUnauthorized;

    if (_boundUserId == userId) return;
    _resetEstadoLocal();
    _boundUserId = userId;

    if (userId != null) {
      carregarDados();
    }
  }

  void _resetEstadoLocal() {
    _timer?.cancel();
    emExecucao = false;
    modoPausa = false;
    modoUltraFoco = false;
    ciclosConcluidosHoje = 0;
    disciplinaSelecionadaId = null;
    disciplinas = [];
    tarefas = [];
    totalMinutosHistorico = 0;
    _segundosFocadosSessao = 0;
    _segundosExtrasPorDisciplina.clear();
    ultimoErro = null;
    segundosRestantes = 25 * 60;
    tempoTotalCiclo = 25 * 60;
    notifyListeners();
  }

  void alternarModoUltraFoco(bool ativo) {
    modoUltraFoco = ativo;
    notifyListeners();
  }

  Map<String, dynamic>? get materiaAtual {
    if (disciplinas.isEmpty) return null;
    try {
      return disciplinas.firstWhere((d) => d['id'] == disciplinaSelecionadaId);
    } catch (_) {
      return disciplinas.first;
    }
  }

  int get _focoMinutosAtual {
    final m = materiaAtual;
    if (m == null) return 25;
    return (m['focus_minutes'] as int?) ?? 25;
  }

  int get _pausaMinutosAtual {
    final m = materiaAtual;
    if (m == null) return 5;
    return (m['break_minutes'] as int?) ?? 5;
  }

  int segundosTotaisDisciplina(Map<String, dynamic> disciplina) {
    final baseMinutos = (disciplina['studied_minutes'] as int?) ?? 0;
    final id = disciplina['id'];
    final extraSegundos =
        id is int ? (_segundosExtrasPorDisciplina[id] ?? 0) : 0;
    return (baseMinutos * 60) + extraSegundos;
  }

  int get totalSegundosFocadosAoVivo {
    final baseMinutos = totalMinutosHistorico > 0
        ? totalMinutosHistorico
        : disciplinas.fold<int>(
            0, (soma, d) => soma + ((d['studied_minutes'] as int?) ?? 0));
    return (baseMinutos * 60) + _segundosFocadosSessao;
  }

  double get progressoCircular {
    if (tempoTotalCiclo == 0) return 0;
    return segundosRestantes / tempoTotalCiclo;
  }

  String get tempoFormatado {
    final minutos = (segundosRestantes ~/ 60).toString().padLeft(2, '0');
    final segundos = (segundosRestantes % 60).toString().padLeft(2, '0');
    return '$minutos:$segundos';
  }

  void _aplicarDuracaoCicloAtual({required bool resetarContagem}) {
    final minutos = modoPausa ? _pausaMinutosAtual : _focoMinutosAtual;
    tempoTotalCiclo = minutos * 60;
    if (resetarContagem) {
      segundosRestantes = tempoTotalCiclo;
    }
    notifyListeners();
  }

  Future<void> carregarDados() async {
    final api = _api;
    if (api == null || !api.hasToken) return;

    carregandoDados = true;
    ultimoErro = null;
    notifyListeners();

    try {
      final subsRaw = await api.get('/subjects');
      final tasksRaw = await api.get('/tasks');
      final metricsRaw = await api.get('/metrics/summary');

      disciplinas = subsRaw is List
          ? subsRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : [];
      tarefas = tasksRaw is List
          ? tasksRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : [];

      if (metricsRaw is Map<String, dynamic>) {
        totalMinutosHistorico =
            (metricsRaw['total_studied_minutes'] as int?) ?? 0;
      }

      if (disciplinas.isNotEmpty) {
        final existe =
            disciplinas.any((d) => d['id'] == disciplinaSelecionadaId);
        if (!existe) {
          disciplinaSelecionadaId = disciplinas.first['id'] as int;
        }
      } else {
        disciplinaSelecionadaId = null;
      }

      if (!emExecucao) {
        _aplicarDuracaoCicloAtual(resetarContagem: true);
      }
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
    } finally {
      carregandoDados = false;
      notifyListeners();
    }
  }

  void selecionarDisciplina(int? id) {
    _timer?.cancel();
    emExecucao = false;
    disciplinaSelecionadaId = id;
    _aplicarDuracaoCicloAtual(resetarContagem: true);
  }

  void iniciarOuPausarTimer() {
    if (_boundUserId == null) return;

    if (emExecucao) {
      _timer?.cancel();
      emExecucao = false;
      notifyListeners();
      return;
    }

    emExecucao = true;
    notifyListeners();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (segundosRestantes > 0) {
        segundosRestantes--;
        if (!modoPausa) {
          _segundosFocadosSessao++;
          final atualId = materiaAtual?['id'];
          if (atualId is int) {
            _segundosExtrasPorDisciplina[atualId] =
                (_segundosExtrasPorDisciplina[atualId] ?? 0) + 1;
          }
        }
        notifyListeners();
      } else {
        await _finalizarCiclo();
      }
    });
  }

  void resetarTimer() {
    _timer?.cancel();
    emExecucao = false;
    _aplicarDuracaoCicloAtual(resetarContagem: true);
  }

  void alternarModoFocoOuPausa(bool irParaPausa) {
    _timer?.cancel();
    emExecucao = false;
    modoPausa = irParaPausa;
    _aplicarDuracaoCicloAtual(resetarContagem: true);
  }

  Future<void> _finalizarCiclo() async {
    _timer?.cancel();
    emExecucao = false;
    final api = _api;

    if (!modoPausa) {
      ciclosConcluidosHoje++;
      final minutosEstudados = _focoMinutosAtual;
      if (api != null && api.hasToken) {
        try {
          await api.post('/focus-sessions', {
            'subject_id': disciplinaSelecionadaId,
            'minutes': minutosEstudados,
          });
          _segundosFocadosSessao = 0;
          _segundosExtrasPorDisciplina.clear();
          await carregarDados();
        } on ApiUnauthorizedException {
          _onUnauthorized?.call();
          return;
        } catch (_) {}
      }
      modoPausa = true;
      _aplicarDuracaoCicloAtual(resetarContagem: true);
    } else {
      modoPausa = false;
      _aplicarDuracaoCicloAtual(resetarContagem: true);
    }
    notifyListeners();
  }

  Future<bool> adicionarDisciplina({
    required String nome,
    required String cor,
    required int metaHoras,
    int focoMinutos = 25,
    int pausaMinutos = 5,
  }) async {
    final api = _api;
    if (api == null || !api.hasToken) return false;
    try {
      await api.post('/subjects', {
        'name': nome,
        'color': cor,
        'goal_hours': metaHoras.clamp(1, 1000),
        'focus_minutes': focoMinutos.clamp(5, 180),
        'break_minutes': pausaMinutos.clamp(1, 60),
      });
      await carregarDados();
      return true;
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
      return false;
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> editarDisciplina({
    required int id,
    required String nome,
    required String cor,
    required int metaHoras,
    required int focoMinutos,
    required int pausaMinutos,
    required bool arquivada,
  }) async {
    final api = _api;
    if (api == null || !api.hasToken) return false;
    try {
      await api.put('/subjects/$id', {
        'name': nome,
        'color': cor,
        'goal_hours': metaHoras.clamp(1, 1000),
        'focus_minutes': focoMinutos.clamp(5, 180),
        'break_minutes': pausaMinutos.clamp(1, 60),
        'archived': arquivada,
      });
      await carregarDados();
      return true;
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
      return false;
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> excluirDisciplina(int id) async {
    final api = _api;
    if (api == null || !api.hasToken) return false;
    try {
      await api.delete('/subjects/$id');
      _segundosExtrasPorDisciplina.remove(id);
      await carregarDados();
      return true;
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
      return false;
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> adicionarTarefa({
    required String titulo,
    String description = '',
    int? subjectId,
    required String disciplinaNome,
    required String prazo,
  }) async {
    final api = _api;
    if (api == null || !api.hasToken) return false;
    try {
      await api.post('/tasks', {
        'title': titulo,
        'description': description,
        'subject_id': subjectId,
        'subject_name': disciplinaNome,
        'due_label': prazo,
      });
      await carregarDados();
      return true;
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
      return false;
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> editarTarefa({
    required int id,
    required String titulo,
    required String description,
    int? subjectId,
    required String disciplinaNome,
    required String prazo,
    required bool completed,
  }) async {
    final api = _api;
    if (api == null || !api.hasToken) return false;
    try {
      await api.put('/tasks/$id', {
        'title': titulo,
        'description': description,
        'subject_id': subjectId,
        'subject_name': disciplinaNome,
        'due_label': prazo,
        'completed': completed,
      });
      await carregarDados();
      return true;
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
      return false;
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> excluirTarefa(int id) async {
    final api = _api;
    if (api == null || !api.hasToken) return false;
    try {
      await api.delete('/tasks/$id');
      await carregarDados();
      return true;
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
      return false;
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> marcarTarefa(int id, bool concluida) async {
    final api = _api;
    if (api == null || !api.hasToken) return false;
    try {
      await api.patch('/tasks/$id', {'completed': concluida});
      await carregarDados();
      return true;
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
      return false;
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> resetarDadosUsuario() async {
    final api = _api;
    if (api == null || !api.hasToken) return false;
    _timer?.cancel();
    emExecucao = false;
    try {
      await api.delete('/account/data');
      ciclosConcluidosHoje = 0;
      _segundosFocadosSessao = 0;
      _segundosExtrasPorDisciplina.clear();
      await carregarDados();
      return true;
    } on ApiUnauthorizedException {
      _onUnauthorized?.call();
      return false;
    } catch (e) {
      ultimoErro = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
