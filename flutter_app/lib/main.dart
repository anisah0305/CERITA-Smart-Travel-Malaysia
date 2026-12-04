import 'package:flutter/material.dart';
import 'core/api_service.dart';
import 'core/travel_theme.dart';
import 'screens/home_dashboard_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartTravelApp());
}

class SmartTravelApp extends StatelessWidget {
  const SmartTravelApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Smart Travel Malaysia',
        debugShowCheckedModeBanner: false,
        theme: TravelTheme.dark(),
        home: const SessionGate(),
      );
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  bool _loading = true;
  bool _showLogin = false;
  AuthUser? _user;
  String? _restoreError;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    if (mounted) setState(() { _loading = true; _restoreError = null; });
    try {
      await ApiService.instance.restoreSession();
      if (ApiService.instance.hasSession) {
        final user = await ApiService.instance.currentUser();
        if (mounted) setState(() => _user = user);
      }
    } on ApiException catch (error) {
      if (error.status == 401) {
        await ApiService.instance.logout();
      } else {
        if (mounted) setState(() => _restoreError = error.message);
      }
    } catch (error) {
      if (mounted) setState(() => _restoreError = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    await ApiService.instance.logout();
    if (mounted) {
      setState(() {
        _user = null;
        _showLogin = false;
        _restoreError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_restoreError != null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wifi_off_rounded, size: 58,
                    color: TravelColors.mint),
                const SizedBox(height: 16),
                const Text('Cannot restore your session',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                Text(_restoreError!, textAlign: TextAlign.center,
                    style: const TextStyle(color: TravelColors.muted)),
                const SizedBox(height: 24),
                FilledButton(onPressed: _restore, child: const Text('Try again')),
                TextButton(onPressed: _logout, child: const Text('Log out')),
              ]),
            ),
          ),
        ),
      );
    }
    if (_user != null) {
      if (_user!.isAdmin) {
        return AdminDashboardScreen(name: _user!.name, onLogout: _logout);
      }
     return HomeDashboardScreen(
      name: _user!.name,
        onLogout: _logout,
      );
    }
    if (_showLogin) {
      return LoginScreen(
        onAuthenticated: (user) => setState(() => _user = user),
        onBackToRegister: () => setState(() => _showLogin = false),
      );
    }
    return RegisterScreen(
      onAuthenticated: (user) => setState(() => _user = user),
      onShowLogin: () => setState(() => _showLogin = true),
    );
  }
}
