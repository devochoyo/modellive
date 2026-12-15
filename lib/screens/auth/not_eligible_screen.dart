import 'package:flutter/material.dart';

import '../../widget/blocked_page.dart';

// Shown when the person picked an age under 18. The phone remembers this
// (AccountGate), so this page opens again every time the app starts.
class NotEligibleScreen extends StatelessWidget {
  const NotEligibleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // No way back: the system back button does nothing here.
    return PopScope(
      canPop: false,
      child: BlockedPage(
        icon: Icons.block_rounded,
        title: 'Sorry, you are not eligible to use this platform',
        message: 'ModelLive is only for people aged 18 and above. '
            'An account cannot be created on this phone.',
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: Text(
              '18+ only',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
