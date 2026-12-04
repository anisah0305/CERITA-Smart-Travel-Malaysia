import 'package:flutter/material.dart';
import '../core/travel_theme.dart';
import '../widgets/travel_ui.dart';

// Lesson 1 destination. The real Home + ExploreQuest module is a later lesson.
class HomePreviewScreen extends StatelessWidget {
  final String name;
  final Future<void> Function() onLogout;
  const HomePreviewScreen({
    super.key,
    required this.name,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final firstName = name.trim().split(' ').first;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 630),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
                children: [
                  Row(children: [
                    const Icon(Icons.explore_rounded,
                        color: TravelColors.mint, size: 32),
                    const SizedBox(width: 11),
                    const Expanded(child: Text('SMART TRAVEL MALAYSIA',
                        style: TextStyle(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            fontSize: 12))),
                    IconButton(
                      tooltip: 'Log out',
                      onPressed: () => onLogout(),
                      icon: const Icon(Icons.logout_rounded),
                    ),
                  ]),
                  const SizedBox(height: 27),
                  Text('Hello, $firstName 👋',
                      style: const TextStyle(
                        color: TravelColors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 32,
                      )),
                  const SizedBox(height: 8),
                  const Text('Your registration is complete. Ready to explore?',
                      style: TextStyle(color: TravelColors.muted)),
                  const SizedBox(height: 26),
                  const ScenicHero(height: 320),
                  const SizedBox(height: 27),
                  Container(
                    padding: const EdgeInsets.all(21),
                    decoration: BoxDecoration(
                      color: TravelColors.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: TravelColors.border),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.celebration_rounded,
                              color: TravelColors.mint, size: 25),
                          SizedBox(width: 10),
                          Expanded(child: Text('Registration successful',
                              style: TextStyle(
                                  fontSize: 19, fontWeight: FontWeight.w900))),
                        ]),
                        SizedBox(height: 10),
                        Text('Your account and travel interests are stored in MySQL. '
                            'This is the completion screen for Lesson 1. '
                            'The animated Explore dashboard and AI ExploreQuest '
                            'will be developed next.',
                            style: TextStyle(
                                color: TravelColors.muted, height: 1.55)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 21),
                  OutlinedButton.icon(
                    onPressed: onLogout,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Log out'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TravelColors.mint,
                      side: const BorderSide(color: TravelColors.border),
                      minimumSize: const Size.fromHeight(54),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
