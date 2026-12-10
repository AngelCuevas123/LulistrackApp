import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/api_service.dart';
import '../services/biometric_service.dart';
import '../services/notification_service.dart';
import '../widgets/lulistrack_loading.dart';
import 'login_screen.dart';
import 'main_navigation.dart';

/// Single source of truth for the authenticated part of the app.
///
/// LoginScreen only signs in. This gate reacts to Supabase Auth events and
/// swaps the authenticated UI without pushing competing routes onto Navigator.
class SessionGateScreen extends StatefulWidget {
  const SessionGateScreen({super.key});

  @override
  State<SessionGateScreen> createState() => _SessionGateScreenState();
}

class _SessionGateScreenState extends State<SessionGateScreen> {
  StreamSubscription<AuthState>? _authSubscription;
  Session? _session;
  bool _preparing = false;
  bool _locked = false;
  bool _authenticating = false;
  bool _initialRestore = true;
  String? _error;
  String? _preparedUserId;

  @override
  void initState() {
    super.initState();
    final auth = Supabase.instance.client.auth;
    _session = auth.currentSession;
    ApiService.authToken = _session?.accessToken;

    _authSubscription = auth.onAuthStateChange.listen(
      _handleAuthState,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('SessionGate auth stream error: $error');
        debugPrintStack(stackTrace: stackTrace);
      },
    );

    final current = _session;
    if (current != null) {
      unawaited(_prepareSession(current, restoring: true));
    } else {
      _initialRestore = false;
    }
  }

  void _handleAuthState(AuthState state) {
    final nextSession = state.session;
    ApiService.authToken = nextSession?.accessToken;

    if (nextSession == null) {
      ApiService.currentDriver = null;
      if (!mounted) return;
      setState(() {
        _session = null;
        _preparing = false;
        _locked = false;
        _authenticating = false;
        _error = null;
        _preparedUserId = null;
        _initialRestore = false;
      });
      return;
    }

    // Token refreshes and INITIAL_SESSION must not trigger a second screen
    // transition or a second profile load for the same authenticated user.
    if (_session?.user.id == nextSession.user.id) {
      _session = nextSession;
      if (mounted) setState(() {});
      return;
    }

    _session = nextSession;
    ApiService.currentDriver = null;
    if (mounted) {
      setState(() {
        _preparing = true;
        _locked = false;
        _error = null;
        _initialRestore = false;
      });
    }
    unawaited(_prepareSession(nextSession, restoring: false));
  }

  Future<void> _prepareSession(
    Session session, {
    required bool restoring,
  }) async {
    final userId = session.user.id;
    if (_preparedUserId == userId || !mounted) return;

    if (mounted) {
      setState(() {
        _preparing = true;
        _initialRestore = false;
      });
    }

    ApiService.authToken = session.accessToken;

    // A valid Supabase session remains usable even if the API is temporarily
    // unavailable. The dashboard itself can show its normal retry state.
    try {
      await ApiService.getMyDriverProfile(forceRefresh: true);
    } catch (error) {
      debugPrint('No se pudo actualizar el perfil de sesión: $error');
    }

    try {
      await NotificationService.initializeAndRegister();
    } catch (error) {
      debugPrint('No se pudo registrar FCM: $error');
    }

    if (!mounted || Supabase.instance.client.auth.currentSession?.user.id != userId) {
      return;
    }

    _preparedUserId = userId;

    // Biometrics are checked on cold restoration only. A fresh login is not
    // interrupted by a second authentication prompt during the route change.
    final shouldLock = restoring && await BiometricService.instance.isEnabled();
    if (!mounted) return;

    setState(() {
      _preparing = false;
      _locked = shouldLock;
      _error = null;
    });

    if (shouldLock) {
      await _unlock();
    }
  }

  Future<void> _unlock() async {
    if (_authenticating || !mounted) return;
    setState(() {
      _authenticating = true;
      _error = null;
    });

    bool authenticated = false;
    try {
      authenticated = await BiometricService.instance.authenticate(
        reason: 'Desbloquea Lulistrack para acceder a tu cuenta.',
      );
    } catch (error) {
      debugPrint('Error de autenticación biométrica: $error');
    }

    if (!mounted) return;
    setState(() {
      _authenticating = false;
      _locked = !authenticated;
      _error = authenticated
          ? null
          : 'No se pudo verificar tu identidad. Inténtalo nuevamente.';
    });
  }

  Future<void> _usePasswordInstead() async {
    if (_authenticating) return;
    try {
      await Supabase.instance.client.auth.signOut();
      await BiometricService.instance.clearForSignOut();
    } catch (error) {
      debugPrint('No se pudo cerrar la sesión bloqueada: $error');
    }
    ApiService.authToken = null;
    ApiService.currentDriver = null;
    // The auth stream switches this gate to LoginScreen. Do not navigate here.
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF213A81);
    const pink = Color(0xFFBA4078);

    if (_session == null) {
      return const LoginScreen();
    }

    if (_preparing || _initialRestore) {
      return const Scaffold(
        backgroundColor: Color(0xFFF8FAFC),
        body: LulistrackLoading(
          title: 'Verificando tu sesión',
          subtitle: 'Estamos preparando tu espacio de trabajo seguro.',
          icon: Icons.fingerprint_rounded,
        ),
      );
    }

    if (_locked) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fingerprint_rounded, color: navy, size: 82),
                  const SizedBox(height: 22),
                  const Text(
                    'Bienvenido de nuevo',
                    style: TextStyle(
                      color: navy,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Confirma tu identidad para continuar en Lulistrack.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, height: 1.5),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _authenticating ? null : _unlock,
                      icon: _authenticating
                          ? const LulistrackActionLoading(color: Colors.white, size: 19)
                          : const Icon(Icons.lock_open_rounded),
                      label: Text(_authenticating ? 'Verificando...' : 'Desbloquear'),
                      style: FilledButton.styleFrom(
                        backgroundColor: pink,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _authenticating ? null : _usePasswordInstead,
                    child: const Text('Cerrar sesión e ingresar con contraseña'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return const MainNavigationScreen();
  }
}
