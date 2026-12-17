import 'package:flutter/material.dart';

import '../services/force_update_service.dart';
import 'force_update_screen.dart';

/// Wraps the whole app and swaps in the blocking [ForceUpdateScreen] whenever
/// [ForceUpdateService.updateRequired] is `true`.
///
/// Plugged into `MaterialApp.builder` so the gate sits above every route — no
/// screen can be reached while a mandatory update is pending. It also re-checks
/// when the app returns to the foreground (e.g. after the user visits the store
/// but comes back without updating).
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.child});

  final Widget child;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ForceUpdateService.instance.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ForceUpdateService.instance.updateRequired,
      builder: (context, updateRequired, _) {
        if (updateRequired) {
          return const ForceUpdateScreen();
        }
        return widget.child;
      },
    );
  }
}
