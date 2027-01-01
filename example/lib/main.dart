// package:flutter/material.dart is deprecated in Flutter >=3.47, but
// Flutter >=3.24 compatibility requires keeping it.
// ignore_for_file: deprecated_member_use

import 'package:accessibility_inspector/accessibility_inspector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const A11yInspectorDemoApp());
}

/// Minimal runnable demo comparing passing and failing accessibility controls
/// inside [A11yOverlay].
class A11yInspectorDemoApp extends StatelessWidget {
  /// Creates the demo application.
  const A11yInspectorDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'accessibility_inspector Demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
        useMaterial3: true,
      ),
      home: const A11yOverlay(
        enabled: kDebugMode,
        child: DemoHomePage(),
      ),
    );
  }
}

/// Screen showcasing intentional accessibility issues alongside passing widgets.
class DemoHomePage extends StatelessWidget {
  /// Creates the demo home page.
  const DemoHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('accessibility_inspector Demo')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Passing Controls',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {},
              child: const Text('Save changes'),
            ),
            const SizedBox(height: 12),
            IconButton(
              tooltip: 'Share item',
              onPressed: () {},
              icon: const Icon(Icons.share),
            ),
            const SizedBox(height: 28),
            const Text(
              'Intentional Violations',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () {},
              child: const ColoredBox(
                color: Color(0xFF1565C0),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: Icon(Icons.add, color: Colors.white, size: 16),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Low contrast helper text',
                  style: TextStyle(color: Color(0xFFBDBDBD), fontSize: 14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            IconButton(
              onPressed: () {},
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}
