import 'package:flutter/widgets.dart';

/// Height of the floating customer nav pill itself (excluding safe area).
const double kFloatingNavHeight = 68;

/// Gap between the floating pill and the bottom safe-area edge.
const double kFloatingNavBottomGap = 10;

/// Total space occupied at the bottom by the floating customer nav.
///
/// Scrollable customer tabs keep their final content above this inset so the
/// glass bar never covers the last item or checkout action.
double customerNavInset(BuildContext context) {
  final media = MediaQuery.of(context);
  // A Scaffold removes `padding.bottom` from its body when a
  // bottomNavigationBar is present, but `viewPadding.bottom` still carries
  // the device's safe-area inset. Use whichever is larger so bottom-docked
  // customer content clears the floating nav pill by the intended margin.
  final bottomSafeArea = media.viewPadding.bottom > media.padding.bottom
      ? media.viewPadding.bottom
      : media.padding.bottom;
  return bottomSafeArea + kFloatingNavHeight + kFloatingNavBottomGap;
}
