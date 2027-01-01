// New Flutter versions deprecate package:flutter/material.dart, Flutter 3.27 needs it.
// ignore_for_file: deprecated_member_use

import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/material.dart';

void main() => runApp(const DemoApp());

const _brand = Color(0xFF2563EB);
const _ink = Color(0xFF111827);
const _muted = Color(0xFF4B5563);
const _faint = Color(0xFFB4BAC4);

/// A small coffee order screen, once with accessibility mistakes and once fixed.
class DemoApp extends StatelessWidget {
  /// Creates the demo.
  const DemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'accessibility_inspector demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _brand, primary: _brand),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        // On desktop and desktop web Flutter shrinks buttons to 40 px. This app is for phones.
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
      ),
      // A phone sized screen, also in a wide browser window.
      builder: (context, child) => ColoredBox(
        color: const Color(0xFFDCE3F0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430, maxHeight: 860),
            child: ClipRect(
              child: A11yOverlay(
                // A real app leaves this out, so that release builds have no overlay.
                enabled: true,
                badgeAlignment: Alignment.bottomRight,
                child: child!,
              ),
            ),
          ),
        ),
      ),
      home: const OrderPage(),
    );
  }
}

/// The screen that is audited.
class OrderPage extends StatefulWidget {
  /// Creates the page.
  const OrderPage({super.key});

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  bool _fixed = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Trail Café', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: _fixed ? 'Open basket' : null,
            onPressed: () {},
            icon: const Icon(Icons.shopping_bag_outlined),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('With mistakes')),
              ButtonSegment(value: true, label: Text('Fixed')),
            ],
            selected: {_fixed},
            onSelectionChanged: (value) => setState(() => _fixed = value.first),
          ),
          const SizedBox(height: 16),
          _Hero(fixed: _fixed),
          const SizedBox(height: 16),
          _Drink(
              name: 'Flat white', about: 'Double shot, silky milk', price: '3.80', fixed: _fixed),
          const SizedBox(height: 12),
          _Drink(name: 'Cold brew', about: 'Steeped for 18 hours', price: '4.20', fixed: _fixed),
          const SizedBox(height: 16),
          _Notice(fixed: _fixed),
          const SizedBox(height: 16),
          const FilledButton(onPressed: null, child: Text('Pay at the counter')),
          const SizedBox(height: 4),
          const Text(
            'Disabled controls are not checked for contrast.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.fixed});

  final bool fixed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: _brand, borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Morning, Sam',
              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Your usual is ready in five minutes.',
              style: TextStyle(color: fixed ? Colors.white : const Color(0xFF8FB0F5)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Drink extends StatelessWidget {
  const _Drink({required this.name, required this.about, required this.price, required this.fixed});

  final String name;
  final String about;
  final String price;
  final bool fixed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(about, style: TextStyle(color: fixed ? _muted : _faint, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text('€$price', style: const TextStyle(color: _ink)),
                ],
              ),
            ),
            if (fixed)
              IconButton(
                tooltip: 'Save $name',
                onPressed: () {},
                icon: const Icon(Icons.favorite_border, size: 20),
              )
            else
              GestureDetector(
                onTap: () {},
                child: const Icon(Icons.favorite_border, size: 20, color: _muted),
              ),
            const SizedBox(width: 28),
            IconButton.filled(
              tooltip: fixed ? 'Add $name' : null,
              onPressed: () {},
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.fixed});

  final bool fixed;

  @override
  Widget build(BuildContext context) {
    const note = Text(
      'Oat, soy and almond milk cost nothing extra this week. Ask for them when you order.',
      style: TextStyle(color: _ink, height: 1.4),
    );
    return Material(
      color: const Color(0xFFF0F5FF),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // A fixed height cuts the text off.
            if (fixed) note else const SizedBox(height: 20, child: note),
            if (fixed)
              TextButton(
                onPressed: () {},
                style: TextButton.styleFrom(foregroundColor: const Color(0xFF1D4ED8)),
                child: const Text('All milk options'),
              )
            else
              GestureDetector(
                onTap: () {},
                child: const Text('All milk options', style: TextStyle(color: _brand)),
              ),
          ],
        ),
      ),
    );
  }
}
