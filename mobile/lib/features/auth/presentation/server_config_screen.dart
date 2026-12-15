
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/server_config.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../application/auth_controller.dart';

class ServerConfigScreen extends ConsumerStatefulWidget {
  const ServerConfigScreen({super.key});

  @override
  ConsumerState<ServerConfigScreen> createState() =>
      _ServerConfigScreenState();
}

class _ServerConfigScreenState
    extends ConsumerState<ServerConfigScreen> {

  final _ipController = TextEditingController();
  final _portController = TextEditingController();

  bool _loading = false;
  bool _https = !kDebugMode;

  String? _message;
  bool _success = false;

  @override
  void initState() {
    super.initState();

    final uri = Uri.parse(ServerConfig.baseUrl);

    _ipController.text = uri.host;
    _portController.text = uri.port.toString();

    _https = !kDebugMode || uri.scheme == 'https';
  }

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  // Vérification de l'adresse IPv4 et du port.
  String? _getUrl() {
    final ip = _ipController.text.trim();

    final port = int.tryParse(
      _portController.text.trim(),
    );

    final parts = ip.split('.');

    if (parts.length != 4) {
      return null;
    }

    for (final part in parts) {
      if (!RegExp(r'^\d{1,3}$').hasMatch(part)) {
        return null;
      }

      final value = int.tryParse(part);

      if (value == null || value < 0 || value > 255) {
        return null;
      }
    }

    if (port == null || port < 1 || port > 65535) {
      return null;
    }

    return Uri(
      scheme: _https ? 'https' : 'http',
      host: parts.map((p) => int.parse(p)).join('.'),
      port: port,
    ).toString();
  }

  void _showMessage(String message, bool success) {
    if (!mounted) return;

    setState(() {
      _message = message;
      _success = success;
    });
  }

  // Tester le serveur sans envoyer de jeton Firebase.
  Future<bool> _checkServer(String url) async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
        followRedirects: false,
      ),
    );

    try {
      final response = await dio.get('$url/health');

      return response.statusCode == 200 &&
          response.data is Map &&
          response.data['status'] == 'ok';

    } catch (_) {
      return false;

    } finally {
      dio.close();
    }
  }

  Future<void> _testConnection() async {
    final url = _getUrl();

    if (url == null) {
      _showMessage('Adresse IP ou port invalide.', false);
      return;
    }

    setState(() => _loading = true);

    try {
      final connected = await _checkServer(url);

      _showMessage(
        connected
            ? 'Connexion au serveur réussie.'
            : 'Impossible de contacter le serveur.',
        connected,
      );

    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _saveServer() async {
    final url = _getUrl();

    if (url == null) {
      _showMessage('Adresse IP ou port invalide.', false);
      return;
    }

    setState(() => _loading = true);

    try {
      final connected = await _checkServer(url);

      if (!mounted) return;

      if (!connected) {
        _showMessage(
          'Serveur inaccessible. Vérifiez votre IP.',
          false,
        );
        return;
      }

      // Supprimer la session avant de changer de serveur.
      if (url != ServerConfig.baseUrl) {
        if (!AppConfig.useMock) {
          await FirebaseAuth.instance.signOut();

          if (!mounted) return;

          await ref.read(tokenSourceProvider).clear();

          if (!mounted) return;
        }

        await ref.read(authControllerProvider).logout();
      }

      // Enregistrer la nouvelle adresse.
      await ServerConfig.save(url);

      if (!mounted) return;

      Navigator.of(context).pop(true);

    } catch (_) {
      _showMessage(
        'Impossible de modifier la configuration.',
        false,
      );

    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuration du serveur'),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              const Icon(
                Icons.dns_outlined,
                size: 65,
                color: AppColors.majorelle,
              ),

              const SizedBox(height: 20),

              const Text(
                'Serveur FastAPI',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              const Text(
                'Saisissez l’adresse IP du PC '
                'sur lequel FastAPI est exécuté.',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 30),

              TextField(
                controller: _ipController,
                enabled: !_loading,
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),

                decoration: const InputDecoration(
                  labelText: 'Adresse IP du serveur',
                  hintText: '192.168.1.105',
                  prefixIcon: Icon(Icons.computer),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 18),

              TextField(
                controller: _portController,
                enabled: !_loading,
                keyboardType: TextInputType.number,

                decoration: const InputDecoration(
                  labelText: 'Port FastAPI',
                  hintText: '8000',
                  prefixIcon: Icon(Icons.settings_ethernet),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 12),

              SwitchListTile(
                title: const Text('Utiliser HTTPS'),
                value: _https,
                onChanged: !kDebugMode || _loading
                    ? null
                    : (value) {
                        setState(() => _https = value);
                      },
              ),

              if (!_https)
                const Text(
                  'HTTP : développement uniquement. '
                  'Ne pas utiliser de données réelles.',
                  style: TextStyle(color: Colors.orange),
                ),

              const SizedBox(height: 20),

              if (_message != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),

                  decoration: BoxDecoration(
                    color: _success
                        ? Colors.green.shade50
                        : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),

                  child: Text(
                    _message!,
                    style: TextStyle(
                      color: _success
                          ? Colors.green.shade800
                          : Colors.red.shade800,
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],

              OutlinedButton.icon(
                onPressed:
                    _loading ? null : _testConnection,

                icon: const Icon(Icons.wifi),

                label: const Text('Tester la connexion'),
              ),

              const SizedBox(height: 12),

              ElevatedButton.icon(
                onPressed: _loading ? null : _saveServer,

                icon: const Icon(Icons.save_outlined),

                label: const Text('Enregistrer'),

                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.majorelle,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(16),
                ),
              ),

              if (_loading) ...[
                const SizedBox(height: 20),

                const Center(
                  child: CircularProgressIndicator(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
