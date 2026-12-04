import 'package:flutter/material.dart';
import '../core/api_service.dart';
import '../core/travel_theme.dart';
import '../widgets/travel_ui.dart';

/// Preview dashboard with real, server-protected account counts.
/// Content management screens can be added in later lessons.
class AdminDashboardScreen extends StatefulWidget {
  final String name;
  final Future<void> Function() onLogout;
  const AdminDashboardScreen({
    super.key,
    required this.name,
    required this.onLogout,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late Future<Map<String, dynamic>> _summary;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _summary = ApiService.instance.adminSummary();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GlowBackground(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: TravelColors.card,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(Icons.admin_panel_settings_rounded,
                            color: TravelColors.mint, size: 29),
                      ),
                      const SizedBox(width: 13),
                      const Expanded(child: Text('SMART TRAVEL  /  ADMIN',
                          style: TextStyle(color: TravelColors.white,
                              fontWeight: FontWeight.w900, letterSpacing: 1.2))),
                      IconButton(
                        tooltip: 'Log out',
                        onPressed: widget.onLogout,
                        icon: const Icon(Icons.logout_rounded),
                      ),
                    ]),
                    const SizedBox(height: 38),
                    Text('Welcome, ${widget.name.split(' ').first}!',
                        style: const TextStyle(fontSize: 33,
                            fontWeight: FontWeight.w900,
                            color: TravelColors.white)),
                    const SizedBox(height: 8),
                    const Text('Your platform at a glance.',
                        style: TextStyle(color: TravelColors.muted,
                            fontSize: 16)),
                    const SizedBox(height: 26),
                    FutureBuilder<Map<String, dynamic>>(
                      future: _summary,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(child: Padding(
                            padding: EdgeInsets.all(30),
                            child: CircularProgressIndicator(),
                          ));
                        }
                        if (snapshot.hasError) {
                          return Column(children: [
                            Text('Could not load statistics: ${snapshot.error}',
                                style: const TextStyle(color: TravelColors.coral)),
                            TextButton(onPressed: () => setState(_refresh),
                                child: const Text('Try again')),
                          ]);
                        }
                        final data = snapshot.data!;
                        return LayoutBuilder(builder: (context, constraints) {
                          final wide = constraints.maxWidth > 550;
                          final cards = [
                            _metric('Total accounts', '${data['totalUsers'] ?? 0}',
                                Icons.groups_rounded),
                            _metric('Administrators', '${data['admins'] ?? 0}',
                                Icons.verified_user_rounded),
                          ];
                          return wide
                              ? Row(children: [
                                  Expanded(child: cards[0]),
                                  const SizedBox(width: 15),
                                  Expanded(child: cards[1]),
                                ])
                              : Column(children: [
                                  cards[0], const SizedBox(height: 15), cards[1],
                                ]);
                        });
                      },
                    ),
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: TravelColors.border),
                        color: TravelColors.card,
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Icon(Icons.auto_awesome_rounded,
                                color: TravelColors.mint),
                            SizedBox(width: 10),
                            Expanded(child: Text('Management tools — coming next',
                                style: TextStyle(fontSize: 18,
                                    fontWeight: FontWeight.w800))),
                          ]),
                          SizedBox(height: 12),
                          Text('This first version securely separates admin and '
                              'user access. Destination management, booking '
                              'oversight and reports are planned for later lessons.',
                              style: TextStyle(color: TravelColors.muted,
                                  height: 1.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _metric(String label, String value, IconData icon) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF16465D), Color(0xFF0E273D)],
          ),
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: TravelColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: TravelColors.mint, size: 29),
          const SizedBox(height: 22),
          Text(value, style: const TextStyle(color: TravelColors.white,
              fontWeight: FontWeight.w900, fontSize: 38)),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: TravelColors.muted,
              fontSize: 14)),
        ]),
      );
}
