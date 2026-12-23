import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/session_state.dart';

/// True when the person has asked for less motion — either through MELO's
/// own Reduce Motion setting or the OS-level accessibility flag. Call this
/// from `didChangeDependencies` / `build` (it subscribes to changes), and
/// have every ambient animation honour it.
bool meloReduceMotion(BuildContext context) {
  final setting = Provider.of<SessionState>(context).reduceMotion;
  return setting || MediaQuery.of(context).disableAnimations;
}

/// Same check, but safe to call from timers and event callbacks (it reads
/// the current value without subscribing to changes).
bool meloReduceMotionNow(BuildContext context) {
  final setting = Provider.of<SessionState>(context, listen: false).reduceMotion;
  return setting || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
}
