import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/travel_theme.dart';

class GlowBackground extends StatelessWidget {
  final Widget child;
  const GlowBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF092339), TravelColors.background, Color(0xFF08252B)],
                ),
              ),
            ),
          ),
          Positioned(
            right: -130,
            top: 210,
            child: IgnorePointer(
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: TravelColors.turquoise.withOpacity(.12),
                      blurRadius: 130,
                      spreadRadius: 45,
                    ),
                  ],
                ),
              ),
            ),
          ),
          child,
        ],
      );
}

class ScenicHero extends StatefulWidget {
  final double height;
  final bool spacious;
  const ScenicHero({super.key, required this.height, this.spacious = false});

  @override
  State<ScenicHero> createState() => _ScenicHeroState();
}

class _ScenicHeroState extends State<ScenicHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float;
  @override
  void initState() {
    super.initState();
    _float = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // A real Langkawi photo. A gradient fallback is always available.
            Image.asset(
  'assets/images/klcc.jpg',
  fit: BoxFit.cover,
  alignment: Alignment.center,
),
            const DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: [0.0, 0.45, 1.0],
      colors: [
        Color(0x3300E5FF),
        Color(0x66071B2D),
        Color(0xEE050D17),
      ],
    ),
  ),
),
            Positioned(
              top: 23,
              left: 23,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(
                      color: TravelColors.mint,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.explore_rounded,
                        color: TravelColors.background, size: 25),
                  ),
                  const SizedBox(width: 10),
                  const Text('SMART TRAVEL',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        letterSpacing: 1.8,
                      )),
                ],
              ),
            ),
            Positioned(
              right: 24,
              top: widget.spacious ? 120 : 75,
              child: AnimatedBuilder(
                animation: _float,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, math.sin(_float.value * math.pi * 2) * 7),
                  child: child,
                ),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.16),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withOpacity(.3)),
                  ),
                  child: const Icon(Icons.travel_explore_rounded,
                      color: Colors.white, size: 29),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: widget.spacious ? 47 : 23,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: TravelColors.mint.withOpacity(.16),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: TravelColors.mint.withOpacity(.55)),
                    ),
                    child: const Text('✦  YOUR NEXT STORY BEGINS HERE',
                        style: TextStyle(
                          color: TravelColors.mint,
                          fontSize: 9,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w800,
                        )),
                  ),
                  const SizedBox(height: 11),
                  
Text(
  'See Malaysia\nYour Way',
  style: TextStyle(
    height: 1.07,
    fontSize: widget.spacious ? 43 : 30,
    fontWeight: FontWeight.w800,
    color: Colors.white,
    letterSpacing: -0.8,
  ),
),
if (widget.spacious) ...[
  const SizedBox(height: 16),
  const Text(
    'Beautiful Journeys, Personalized For Every Traveler',
    style: TextStyle(
      color: Color(0xFFE3F4F5),
      fontSize: 15,
    ),
  ),
],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroFallback extends StatelessWidget {
  const _HeroFallback();

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF117A7B), Color(0xFF164D68), Color(0xFF061725)],
          ),
        ),
        child: const Align(
          alignment: Alignment.center,
          child: Icon(Icons.landscape_rounded,
              size: 150, color: Color(0x337CFFEA)),
        ),
      );
}

class StepIndicator extends StatelessWidget {
  final int step;
  const StepIndicator({super.key, required this.step});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var i = 0; i < 2; i++) ...[
            AnimatedContainer(
              duration: const Duration(milliseconds: 320),
              width: i == step ? 35 : 23,
              height: 6,
              decoration: BoxDecoration(
                color: i <= step ? TravelColors.mint : TravelColors.border,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            if (i == 0) const SizedBox(width: 7),
          ],
          const Spacer(),
          Text('STEP ${step + 1} OF 2',
              style: const TextStyle(
                color: TravelColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              )),
        ],
      );
}

class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData icon;
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon = Icons.arrow_forward_rounded,
  });

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        opacity: onPressed == null || busy ? .52 : 1,
        duration: const Duration(milliseconds: 220),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [TravelColors.mint, TravelColors.turquoise],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: TravelColors.turquoise.withOpacity(.2),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: busy ? null : onPressed,
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 58,
                child: Center(
                  child: busy
                      ? const SizedBox(
                          width: 23,
                          height: 23,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: TravelColors.background,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: TravelColors.background,
                                )),
                            const SizedBox(width: 12),
                            Icon(icon, color: TravelColors.background),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      );
}

class InterestOption {
  final String id;
  final String title;
  final IconData icon;
  final Color color;
  const InterestOption(this.id, this.title, this.icon, this.color);
}

const interests = <InterestOption>[
  InterestOption('nature', 'Nature', Icons.forest_rounded, Color(0xFF32C999)),
  InterestOption('food', 'Food', Icons.ramen_dining_rounded, Color(0xFFFFBE79)),
  InterestOption('culture', 'Culture', Icons.temple_buddhist_rounded, Color(0xFFB7A0FF)),
  InterestOption('beach', 'Beaches', Icons.beach_access_rounded, Color(0xFF74D7F5)),
  InterestOption('adventure', 'Adventure', Icons.hiking_rounded, Color(0xFFFF947E)),
  InterestOption('photography', 'Photography', Icons.camera_alt_rounded, Color(0xFFF9C6DA)),
];

class InterestCard extends StatelessWidget {
  final InterestOption option;
  final bool selected;
  final VoidCallback onTap;
  const InterestCard({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: selected
                ? [option.color.withOpacity(.33), const Color(0xFF153A4A)]
                : [TravelColors.card, const Color(0xFF0B2633)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? option.color : TravelColors.border,
              width: selected ? 1.6 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: option.color.withOpacity(.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(option.icon, color: option.color, size: 21),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(option.title,
                        style: const TextStyle(
                            color: TravelColors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ),
                  if (selected)
                    Icon(Icons.check_circle_rounded,
                        color: option.color, size: 18),
                ],
              ),
            ),
          ),
        ),
      );
}
