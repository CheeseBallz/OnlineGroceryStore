import 'package:flutter/widgets.dart';

/// Height of the floating customer nav pill itself (excluding safe area).
const double kFloatingNavHeight = 68;

/// Gap between the floating pill and the bottom safe-area edge.
const double kFloatingNavBottomGap = 10;

/// Gap between floating customer content (cart bar / totals panel) and the
/// top of the floating nav pill.
const double kFloatingContentNavGap = 4;

/// Total space occupied at the bottom by the floating customer nav.
///
/// Scrollable customer tabs keep their final content above this inset so the
/// glass bar never covers the last item or checkout action.
///
/// Inside the customer shell, the `Scaffold` body already receives
/// `padding.bottom` equal to the full height of the floating
/// `bottomNavigationBar` (pill + safe area + gap). Only when used outside that
/// shell do we need to add the pill metrics ourselves.
double customerNavInset(BuildContext context) {
  final media = MediaQuery.of(context);
  final systemBottom = media.viewPadding.bottom;
  final navSpace = kFloatingNavHeight + kFloatingNavBottomGap;
  final shellInset = media.padding.bottom;
  if (shellInset >= systemBottom + navSpace) {
    return shellInset;
  }
  return (shellInset > systemBottom ? shellInset : systemBottom) + navSpace;
}

/// Bottom offset for floating content that should sit just above the customer
/// nav pill, rather than above the full scroll-clearance inset.
double customerFloatingContentInset(BuildContext context) {
  return customerNavInset(context) + kFloatingContentNavGap;
}
