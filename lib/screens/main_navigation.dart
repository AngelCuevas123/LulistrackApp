import 'dart:async';
import 'dart:ui';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/driver_location_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../services/api_service.dart';
import '../services/biometric_service.dart';
import '../services/offline_sync_service.dart';
import '../services/wake_word_service.dart';
import 'home_screen.dart';
import 'my_route_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';
import 'photo_evidence_screen.dart';
import 'voice_assistant_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _isLocked = false;
  bool _authInProgress = false;
  bool _externalCameraActivity = false;
  bool _voiceAssistantOpen = false;
  bool _wakeWordStarting = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectivitySubscription =
        Connectivity().onConnectivityChanged.listen((results) {
      final hasConnection =
          results.any((result) => result != ConnectivityResult.none);
      if (hasConnection) {
        unawaited(OfflineSyncService.instance.syncPendingDeliveries().then((_) {}));
      }
    });

    WakeWordService.instance.configure(onWakeWord: _openVoiceAssistant);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(OfflineSyncService.instance.syncPendingDeliveries().then((_) {}));
      unawaited(DriverLocationService.instance.start());
      unawaited(_startWakeWordIfEnabled());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(DriverLocationService.instance.resume());
      unawaited(_startWakeWordIfEnabled());
      if (!_externalCameraActivity) unawaited(_unlockIfNeeded());
    } else if (state == AppLifecycleState.paused) {
      unawaited(WakeWordService.instance.stop());
      unawaited(DriverLocationService.instance.pause());
      if (!_externalCameraActivity) unawaited(_lockIfBiometricsEnabled());
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(DriverLocationService.instance.pause());
    }
  }

  void _setExternalCameraActivity(bool active) {
    _externalCameraActivity = active;
  }

  Future<void> _startWakeWordIfEnabled() async {
    if (!mounted || _wakeWordStarting || _voiceAssistantOpen) return;
    _wakeWordStarting = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool('immersive_voice_assistant_enabled') ?? false;
      if (!enabled) {
        await WakeWordService.instance.stop();
        return;
      }
      await WakeWordService.instance.start();
    } catch (error) {
      debugPrint('No se pudo preparar Oye, Luli: $error');
    } finally {
      _wakeWordStarting = false;
    }
  }

  void _openVoiceAssistant() {
    if (!mounted || _voiceAssistantOpen) return;
    _voiceAssistantOpen = true;
    unawaited(() async {
      await WakeWordService.instance.stop();
      if (!mounted) {
        _voiceAssistantOpen = false;
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const VoiceAssistantScreen()),
      );
      _voiceAssistantOpen = false;
      if (mounted) await _startWakeWordIfEnabled();
    }());
  }

  Future<void> _lockIfBiometricsEnabled() async {
    if (!await BiometricService.instance.isEnabled() || !mounted) return;
    setState(() => _isLocked = true);
  }

  Future<void> _unlockIfNeeded() async {
    if (!_isLocked || _authInProgress || !mounted) return;
    _authInProgress = true;
    final authenticated = await BiometricService.instance.authenticate();
    _authInProgress = false;
    if (authenticated && mounted) {
      setState(() => _isLocked = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    unawaited(WakeWordService.instance.dispose());
    unawaited(DriverLocationService.instance.stop());
    super.dispose();
  }

  final List<Widget> _screens = [
    const HomeScreen(),
    const MyRouteScreen(),
    const HistoryScreen(), // Corresponde al índice 2
    const ProfileScreen(),
  ];

  static const Color primaryNavy = Color(0xFF1E3A8A);
  static const Color accentPink = Color(0xFFC23B75);

  Future<void> _openEvidenceForOrder() async {
    try {
      final orders = await ApiService.getActiveOrders();

      if (!mounted) return;

      if (orders.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No tienes pedidos activos para registrar evidencia.'),
          ),
        );
        return;
      }

      final selectedOrder = await showModalBottomSheet<OrderModel>(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Selecciona el pedido',
                  style: TextStyle(
                    color: Color(0xFF1E3A8A),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(sheetContext).size.height * 0.55,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: orders.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFEEF2FF),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        title: Text(
                          order.clientName.isEmpty
                              ? 'Cliente'
                              : order.clientName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          order.trackingNumber.isEmpty
                              ? order.id
                              : order.trackingNumber,
                        ),
                        onTap: () => Navigator.pop(sheetContext, order),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      if (selectedOrder == null || !mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PhotoEvidenceScreen(
            orderId: selectedOrder.id,
            clientName: selectedOrder.clientName,
            onExternalActivityChanged: _setExternalCameraActivity,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No se pudieron consultar tus pedidos: ${error.toString()}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),
          if (_isLocked)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xFFF8FAFC),
                child: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.fingerprint_rounded,
                            size: 76,
                            color: primaryNavy,
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Lulistrack está bloqueado',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: primaryNavy,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Confirma tu identidad para continuar.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.black54),
                          ),
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            onPressed: _authInProgress
                                ? null
                                : _unlockIfNeeded,
                            icon: const Icon(Icons.lock_open_rounded),
                            label: const Text('Desbloquear'),
                            style: FilledButton.styleFrom(
                              backgroundColor: accentPink,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _isLocked ? null : SafeArea(
        child: Container(
          height: 84,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          alignment: Alignment.center,
          color: Colors.transparent,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Cápsula flotante central translúcida expandida y accesible
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(40),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      height: 72,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: primaryNavy.withOpacity(0.90),
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.25),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildNavItem(index: 0, icon: Icons.home_rounded, label: 'Inicio'),
                          _buildNavItem(index: 1, icon: Icons.inventory_2_rounded, label: 'Entregas'),
                          _buildNavItem(index: 2, icon: Icons.history_rounded, label: 'Historial'),
                          _buildNavItem(index: 3, icon: Icons.person_rounded, label: 'Perfil'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Botón flotante independiente de la cámara
              GestureDetector(
                onTap: _openEvidenceForOrder,
                child: Container(
                  height: 72,
                  width: 72,
                  decoration: BoxDecoration(
                    color: accentPink,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accentPink.withOpacity(0.45),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    return _AnimatedNavItem(
      index: index,
      icon: icon,
      label: label,
      selected: _currentIndex == index,
      onTap: () {
        if (_currentIndex == index) return;
        setState(() => _currentIndex = index);
        Feedback.forSelection(context);
      },
    );
  }
}

class _AnimatedNavItem extends StatefulWidget {
  final int index;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AnimatedNavItem({
    required this.index,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_AnimatedNavItem> createState() => _AnimatedNavItemState();
}

class _AnimatedNavItemState extends State<_AnimatedNavItem> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapCancel: () => _setPressed(false),
      onTapUp: (_) => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : (selected ? 1.045 : 1.0),
        duration: Duration(milliseconds: _pressed ? 90 : 260),
        curve: _pressed ? Curves.easeOut : Curves.elasticOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 13 : 10,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: selected
                ? Colors.white.withOpacity(0.19)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected
                  ? Colors.white.withOpacity(0.13)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSlide(
                offset: selected ? const Offset(0, -0.04) : Offset.zero,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                child: AnimatedScale(
                  scale: selected ? 1.10 : 1.0,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    widget.icon,
                    color: selected ? Colors.white : Colors.white70,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontSize: selected ? 10.2 : 9.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  letterSpacing: selected ? 0.15 : 0,
                ),
                child: Text(widget.label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
