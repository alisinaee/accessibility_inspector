/// Finds accessibility problems in a running Flutter app.
///
/// Wrap the app in [A11yOverlay] to see them on screen, call [expectAccessible] in a widget test,
/// or use [contrastRatio] to check the colours of a design system.
library;

export 'src/assertions.dart';
export 'src/auditor.dart';
export 'src/contrast.dart';
export 'src/ignore.dart';
export 'src/models.dart';
export 'src/overlay.dart';
