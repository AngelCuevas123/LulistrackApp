import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../services/biometric_service.dart';

import 'personal_data_screen.dart';
import 'notifications_settings_screen.dart';
import 'immersive_settings_screen.dart';
import 'voice_assistant_screen.dart';
import 'security_privacy_screen.dart';
import 'help_support_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const Color primaryNavy = Color(0xFF1E3A8A);
  static const Color accentPink = Color(0xFFC23B75);
  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color textGray = Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              decoration: const BoxDecoration(
                color: primaryNavy,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: Colors.white24,
                    child: Text(
                      ApiService.currentDriver?.initials ?? 'R',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ApiService.currentDriver?.name ?? 'Repartidor',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Conductor Autorizado · Lulistrack',
                        style: TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                children: [
                  const Text(
                    'Configuración de cuenta',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildProfileOption(
                    context,
                    icon: Icons.person_outline_rounded,
                    title: 'Datos Personales',
                    subtitle: 'Editar nombre, teléfono y correo',
                    destination: const PersonalDataScreen(),
                  ),
                  const SizedBox(height: 10),
                  _buildProfileOption(
                    context,
                    icon: Icons.notifications_outlined,
                    title: 'Notificaciones',
                    subtitle: 'Alertas de nuevos paquetes y rutas',
                    destination: const NotificationsSettingsScreen(),
                  ),
                  const SizedBox(height: 10),
                  _buildProfileOption(
                    context,
                    icon: Icons.spatial_audio_rounded,
                    title: 'Hablar con Luli',
                    subtitle: 'Consulta pedidos y entregas con comandos de voz locales',
                    destination: const VoiceAssistantScreen(),
                  ),
                  const SizedBox(height: 10),
                  _buildProfileOption(
                    context,
                    icon: Icons.graphic_eq_rounded,
                    title: 'Experiencia inmersiva',
                    subtitle: 'Vibraciones, asistente de voz y modo manos libres',
                    destination: const ImmersiveSettingsScreen(),
                  ),
                  const SizedBox(height: 10),
                  _buildProfileOption(
                    context,
                    icon: Icons.security_rounded,
                    title: 'Seguridad y Privacidad',
                    subtitle: 'Contraseña y accesos',
                    destination: const SecurityPrivacyScreen(),
                  ),
                  const SizedBox(height: 10),
                  _buildProfileOption(
                    context,
                    icon: Icons.help_outline_rounded,
                    title: 'Ayuda y Soporte',
                    subtitle: 'Reportar problemas con entregas',
                    destination: const HelpSupportScreen(),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      onPressed: () async {
                        try {
                          await NotificationService.unregisterCurrentInstallation();
                        } catch (error) {
                          debugPrint('No se pudo desregistrar FCM al cerrar sesión: $error');
                        }
                        await Supabase.instance.client.auth.signOut();
                        await BiometricService.instance.clearForSignOut();
                        ApiService.authToken = null;
                        ApiService.currentDriver = null;
                        if (!context.mounted) return;
                        // SessionGate reacts to signOut and shows LoginScreen.
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFEF4444)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Cerrar Sesión',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileOption(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget destination,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => destination),
          ),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: bgLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: primaryNavy, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: primaryNavy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: textGray),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: textGray, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
