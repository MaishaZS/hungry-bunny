import 'package:material_ui/material_ui.dart';

import 'menu_database.dart';

void main() {
  runApp(const HungryBunnyApp());
}

class HungryBunnyApp extends StatelessWidget {
  const HungryBunnyApp({super.key, this.loadMenu = MenuDatabase.readMenu});

  final Future<List<MenuItem>> Function() loadMenu;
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
      home: HungryBunnyHome(loadMenu: loadMenu),
    );
  }
}

class HungryBunnyHome extends StatefulWidget {
  const HungryBunnyHome({super.key, required this.loadMenu});

  final Future<List<MenuItem>> Function() loadMenu;

  @override
  State<HungryBunnyHome> createState() => _HungryBunnyHomeState();
}

class _HungryBunnyHomeState extends State<HungryBunnyHome> {
  late final Future<List<MenuItem>> _menu;

  @override
  void initState() {
    super.initState();
    _menu = widget.loadMenu();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Center(
          child: CustomPaint(size: Size(40, 40), painter: BunnyLogoPainter()),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hungry Bunny', style: TextStyle(fontFamily: 'serif')),
            Text('Meal Planner', style: TextStyle(fontSize: 13)),
          ],
        ),
      ),
      body: SafeArea(
        child: FutureBuilder<List<MenuItem>>(
          future: _menu,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return const Center(
                child: Text(
                  'Could not load the menu. Reopen the app to retry.',
                ),
              );
            }

            final items = snapshot.requireData;
            if (items.isEmpty) {
              return const Center(child: Text('The menu is empty.'));
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];

                return Card(
                  color: const Color(0xFFEEE3CB),
                  child: ListTile(
                    title: Text(item.name),
                    subtitle: Text(item.category),
                    trailing: Text(item.formattedPrice),
                  ),
                );
              },
            );
          },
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
