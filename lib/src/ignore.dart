import 'package:flutter/widgets.dart';

import 'models.dart';

/// Tells `A11yAuditor` to skip [child], completely or for some rules.
///
/// ```dart
/// A11yIgnore(
///   rules: {A11yRule.contrastRatio},
///   child: Text('Brand slogan', style: TextStyle(color: brandGrey)),
/// )
/// ```
///
/// It changes nothing on screen.
class A11yIgnore extends StatelessWidget {
  /// Creates a marker that hides [child] from the audit.
  const A11yIgnore({super.key, this.rules, required this.child});

  /// The rules to skip. `null` skips every rule.
  final Set<A11yRule>? rules;

  /// The widget to skip.
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
