import 'package:flutter/material.dart';

import 'app_update.dart';

/// Shows "New version available" over [child] when Galaxy Store has a newer
/// version. Checks when it first appears and each time the app comes back to
/// the front. Place it on a screen after the start and sign-in screens.
class UpdateNotice extends StatefulWidget {
  final String appName;
  final Widget child;

  /// False while the user is on a form: the popup then waits until it is true.
  final bool active;

  /// Only tests pass this.
  final AppUpdate? update;

  const UpdateNotice({
    super.key,
    required this.appName,
    required this.child,
    this.active = true,
    this.update,
  });

  @override
  State<UpdateNotice> createState() => _UpdateNoticeState();
}

class _UpdateNoticeState extends State<UpdateNotice> with WidgetsBindingObserver {
  late final AppUpdate _update = widget.update ?? AppUpdate();
  bool _busy = false;

  /// Found while a form was open, not shown yet.
  NewVersion? _waiting;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void didUpdateWidget(UpdateNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (_busy || !mounted || !widget.active) return;
    _busy = true;
    try {
      final found = _waiting ?? await _update.check();
      if (found == null || !mounted) return;
      if (!widget.active) {
        _waiting = found;
        return;
      }
      _waiting = null;
      final wantsUpdate = await _ask(found);
      // Both answers, and the back button, are quiet for the rest of the day:
      // someone back from the store without updating is not asked again.
      await _update.stayQuietToday();
      if (wantsUpdate != true || await _update.openStore() || !mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
        content: Text('Could not open Galaxy Store. Please open it and search '
            'for the app there.'),
      ));
    } finally {
      _busy = false;
    }
  }

  Future<bool?> _ask(NewVersion found) => showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('New version available'),
          content: Text('${widget.appName} ${found.newVersion} is ready. '
              'You have ${found.installedVersion}.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Update'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => widget.child;
}
