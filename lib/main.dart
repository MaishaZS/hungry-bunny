import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const HungryBunnyApp());
}

class HungryBunnyApp extends StatelessWidget {
  const HungryBunnyApp({super.key});

  static const cream = Color(0xFFF7EFD9);
  static const olive = Color(0xFF515740);
  static const darkBrown = Color(0xFF302C24);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hungry Bunny',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: olive,
          primary: olive,
          surface: cream,
          onSurface: darkBrown,
        ),
        scaffoldBackgroundColor: cream,
      ),
      home: const HungryBunnyHome(),
    );
  }
}

class HungryBunnyHome extends StatelessWidget {
  const HungryBunnyHome({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CustomPaint(
                  size: Size(96, 96),
                  painter: BunnyLogoPainter(),
                ),
                const SizedBox(height: 16),
                Text(
                  'Hungry Bunny',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontFamily: 'serif',
                    color: HungryBunnyApp.darkBrown,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Meal Planner',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: HungryBunnyApp.olive,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BunnyLogoPainter extends CustomPainter {
  const BunnyLogoPainter();

  // Draw the bunny's ears, head, and face inside the logo area.
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 96, size.height / 96);

    final outline = Paint()
      ..color = HungryBunnyApp.olive
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final face = Paint()..color = HungryBunnyApp.cream;
    final details = Paint()..color = HungryBunnyApp.olive;

    canvas.drawOval(const Rect.fromLTWH(28, 8, 14, 42), outline);
    canvas.drawOval(const Rect.fromLTWH(53, 8, 14, 42), outline);

    const head = Rect.fromLTWH(21, 36, 54, 44);
    canvas.drawOval(head, face);
    canvas.drawOval(head, outline);

    canvas.drawCircle(const Offset(38, 56), 2, details);
    canvas.drawCircle(const Offset(58, 56), 2, details);
    canvas.drawOval(const Rect.fromLTWH(45, 62, 6, 4), details);

    final mouth = Path()
      ..moveTo(48, 66)
      ..quadraticBezierTo(45, 72, 41, 68)
      ..moveTo(48, 66)
      ..quadraticBezierTo(51, 72, 55, 68);
    canvas.drawPath(mouth, outline);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BunnyLogoPainter oldDelegate) => false;
}