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
  return MediaQuery.paddingOf(context).bottom +
      kFloatingNavHeight +
      kFloatingNavBottomGap;
}
