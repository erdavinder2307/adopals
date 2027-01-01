import 'package:flutter/material.dart';

/// Forms and text are never wider than this, so they stay readable on an iPad.
const double readableWidth = 560;

/// From this window width the pet page shows the photo beside the details. Below it (every iPhone, narrow
/// Split View) the phone layout is used.
const double sideBySideWidth = 700;

/// Centres [child] and gives it the full width, up to [readableWidth]. No effect on a phone.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: readableWidth),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}
