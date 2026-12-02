import 'package:flutter/material.dart';
import 'api_client.dart';
import 'auth_storage.dart';
import 'models.dart';

class AuthProvider extends ChangeNotifier {
  final AuthStorage _storage = AuthStorage();
  final ApiClient apiClient = ApiClient();

  AuthSession? _session;
  bool isLoading = true;
  String? errorMessage;

  bool get isAuthenticated =>
      _session != null && _session!.accessToken.isNotEmpty;

  UserProfile? get currentUser => _session?.user;
  String? get currentUserId => _session?.user.id;

  AuthProvider() {
    restoreSession();
  }

  Future<void> restoreSession() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    final saved = await _storage.readSession();
    if (saved != null) {
      _session = saved;
      apiClient.setToken(saved.accessToken);
      try {
        final freshProfile = await apiClient.get('/profile');
        if (freshProfile is Map<String, dynamic>) {
          _session = AuthSession(
            accessToken: saved.accessToken,
            user: UserProfile.fromJson(freshProfile),
          );
          await _storage.saveSession(_session!);
        }
      } on ApiUnauthorizedException {
        await logout();
      } catch (_) {}
    }

    isLoading = false;
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final data = await apiClient.post(
        '/auth/login',
        {
          'email': email.trim().toLowerCase(),
          'password': password,
        },
        requiresAuth: false,
      );
      if (data is! Map<String, dynamic>) {
        throw Exception('Resposta inválida do servidor');
      }
      final session = AuthSession.fromJson(data);
      if (session.accessToken.isEmpty || session.user.id.isEmpty) {
        throw Exception('Credenciais ou sessão inválidas');
      }

      _session = session;
      apiClient.setToken(session.accessToken);
      await _storage.saveSession(session);

      isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String course,
    int dailyGoalMinutes = 120,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final data = await apiClient.post(
        '/auth/register',
        {
          'name': name.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          'course': course.trim(),
          'daily_goal_minutes': dailyGoalMinutes,
        },
        requiresAuth: false,
      );
      if (data is! Map<String, dynamic>) {
        throw Exception('Resposta inválida do servidor');
      }
      final session = AuthSession.fromJson(data);
      if (session.accessToken.isEmpty || session.user.id.isEmpty) {
        throw Exception('Falha ao criar conta');
      }

      _session = session;
      apiClient.setToken(session.accessToken);
      await _storage.saveSession(session);

      isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateProfile({
    required String name,
    required String course,
    required int dailyGoalMinutes,
  }) async {
    final current = _session;
    if (current == null) return false;

    errorMessage = null;
    notifyListeners();

    try {
      final updatedRaw = await apiClient.put('/profile', {
        'name': name.trim(),
        'course': course.trim(),
        'daily_goal_minutes': dailyGoalMinutes.clamp(15, 720),
      });
      if (updatedRaw is! Map<String, dynamic>) {
        throw Exception('Falha ao atualizar perfil');
      }
      _session = AuthSession(
        accessToken: current.accessToken,
        user: UserProfile.fromJson(updatedRaw),
      );
      await _storage.saveSession(_session!);
      notifyListeners();
      return true;
    } on ApiUnauthorizedException {
      await logout();
      return false;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    errorMessage = null;
    notifyListeners();

    try {
      await apiClient.put('/profile/password', {
        'current_password': currentPassword,
        'new_password': newPassword,
      });
      notifyListeners();
      return true;
    } on ApiUnauthorizedException {
      await logout();
      return false;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    apiClient.setToken(null);
    _session = null;
    errorMessage = null;
    await _storage.clearSession();
    notifyListeners();
  }
}