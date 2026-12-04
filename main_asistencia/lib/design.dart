import 'dart:math' as math;

import 'package:flutter/material.dart';

const ink = Color(0xff102e36),
    mint = Color(0xff94f0cd),
    teal = Color(0xff006958);
ThemeData skin(bool dark) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: teal,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: dark ? mint : teal,
        surface: dark ? const Color(0xff162b30) : Colors.white,
      );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: dark
        ? const Color(0xff0e2025)
        : const Color(0xfff3f6f8),
    useMaterial3: true,
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ClipOval(
        child: Image.asset(
          'assets/main.png',
          width: 40,
          height: 40,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(width: 9),
      const Text(
        'MAIN',
        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1),
      ),
      const Text(' Asistencia', style: TextStyle(fontSize: 15)),
    ],
  );
}

class BannerArt extends StatelessWidget {
  final String kicker, title, subtitle;
  const BannerArt(this.kicker, this.title, this.subtitle, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xff102c40), Color(0xff08685f)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -20,
            top: -14,
            bottom: -12,
            width: 165,
            child: CustomPaint(painter: Dial()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 84, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kicker.toUpperCase(),
                  style: const TextStyle(
                    color: mint,
                    fontSize: 11,
                    letterSpacing: 1.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    height: 1.06,
                    fontSize: 32,
                    letterSpacing: -1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xffd3e9e4),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class Dial extends CustomPainter {
  const Dial();
  @override
  void paint(Canvas c, Size s) {
    final o = Offset(s.width * .8, s.height * .53);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xff306367);
    for (final r in [43.0, 54.0, 70.0, 87.0, 104.0]) {
      c.drawCircle(o, r, p);
    }
    for (int i = 0; i < 60; i++) {
      final a = i * math.pi / 30;
      final v = Offset(math.cos(a), math.sin(a));
      p.color = i % 5 == 0 ? const Color(0xff76b8a6) : const Color(0xff386568);
      c.drawLine(o + v * 56, o + v * (i % 5 == 0 ? 66 : 60), p);
    }
    p
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4
      ..color = const Color(0xff83b9aa);
    c.drawLine(o, o + const Offset(-30, -22), p);
    c.drawLine(o, o + const Offset(15, -41), p);
    c.drawCircle(o, 4, p);
  }

  @override
  bool shouldRepaint(CustomPainter old) => false;
}

class Panel extends StatelessWidget {
  final Widget child;
  const Panel(this.child, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: Theme.of(context).colorScheme.outlineVariant
            .withValues(alpha: .65),
      ),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

Widget heading(String s) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 20, 0, 10),
  child: Text(
    s,
    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
  ),
);
Widget line(
  String title,
  String sub, {
  Widget? trailing,
  IconData icon = Icons.schedule_rounded,
  VoidCallback? tap,
}) => Panel(
  ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    leading: Icon(icon),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(sub),
    trailing: trailing,
    onTap: tap,
  ),
);
