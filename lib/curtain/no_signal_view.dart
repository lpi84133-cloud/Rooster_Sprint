import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../ui/ember_button.dart';

/// Shown when the device cannot reach the network on a first launch or on
/// the first frame after a runtime drop.  Uses the project's dedicated
/// no-wifi artwork (orientation-aware) with a Retry pill overlaid at the
/// bottom.  Retry rebuilds whatever screen the caller supplies.
///
/// Layout rule (per TZ): the Retry button is horizontally centered against
/// the SCREEN width, not against a SafeArea-cropped column — otherwise the
/// display-cutout inset on landscape phones would slide the button off-axis.
class NoSignalView extends StatefulWidget {
  const NoSignalView({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<NoSignalView> createState() => _NoSignalViewState();
}

class _NoSignalViewState extends State<NoSignalView> {
  bool _busy = false;

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg =
        landscape ? AppAssets.horizontalNoWifi : AppAssets.verticalNoWifi;

    return Scaffold(
      backgroundColor: const Color(0xFF1A0E08),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
          // No SafeArea wrapper on purpose — see class doc above.
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * (landscape ? 0.07 : 0.08),
            child: Center(
              child: _busy
                  ? const SizedBox(
                      width: 42,
                      height: 42,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Color(0xFFF9C24B),
                        ),
                      ),
                    )
                  : EmberPillButton(
                      label: 'Retry',
                      compact: landscape,
                      width: landscape ? size.width * 0.32 : size.width * 0.6,
                      onTap: _retry,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
