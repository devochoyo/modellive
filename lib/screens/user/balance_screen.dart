import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../model/gift_item_model.dart';
import '../../model/transaction_model.dart';
import '../../model/wallet_model.dart';
import '../../service/api_service.dart';
import '../../service/gift_service.dart';
import '../../service/wallet_service.dart';
import '../../widget/common_widgets.dart';
import '../colors.dart';

// The logged-in user's wallet. Every number comes from the backend.
// Open it with: Navigator.pushNamed(context, '/balance')
//
// After a live ends the app opens it with {'earnedDiamonds': n, 'asHost': bool}.
// When n is more than 0 a "Congratulations" dialog tells the person what they
// earned from that live; with 0 nothing extra is shown.
class BalanceScreen extends StatefulWidget {
  const BalanceScreen({super.key});

  @override
  State<BalanceScreen> createState() => _BalanceScreenState();
}

class _BalanceScreenState extends State<BalanceScreen> {
  WalletModel? _wallet;
  List<TransactionModel> _recent = [];
  bool _isLoading = true;
  bool _isRetrying = false;
  String? _errorMessage;
  bool _earningsShown = false;

  @override
  void initState() {
    super.initState();
    _loadWallet();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_earningsShown) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['earnedDiamonds'] is int && args['earnedDiamonds'] > 0) {
      _earningsShown = true;
      final earned = args['earnedDiamonds'] as int;
      final asHost = args['asHost'] == true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showCongratulations(earned, asHost);
      });
    } else {
      _earningsShown = true;
    }
  }

  // [silent] reloads without hiding the balances (used after returning
  // from the Buy Coins screen).
  Future<void> _loadWallet({bool retry = false, bool silent = false}) async {
    if (!silent) {
      setState(() {
        if (retry) {
          _isRetrying = true;
        } else {
          _isLoading = true;
        }
      });
    }

    try {
      final wallet = await WalletService.getWallet();
      List<TransactionModel> recent = _recent;
      try {
        recent = await WalletService.getTransactions(perPage: 5);
      } catch (_) {
        // The balances matter more than the list of recent activity.
      }
      if (!mounted) return;
      setState(() {
        _wallet = wallet;
        _recent = recent;
        _errorMessage = null;
        _isLoading = false;
        _isRetrying = false;
      });
    } on ApiException catch (e) {
      _showLoadError(e.message, silent);
    } catch (_) {
      _showLoadError('Could not load your balance. Please try again.', silent);
    }
  }

  void _showLoadError(String message, bool silent) {
    if (!mounted) return;
    // A silent refresh that fails keeps the balances already on screen.
    if (silent && _wallet != null) return;
    setState(() {
      _errorMessage = message;
      _isLoading = false;
      _isRetrying = false;
    });
  }

  Future<void> _open(String route, {Object? arguments}) async {
    await Navigator.pushNamed(context, route, arguments: arguments);
    if (!mounted) return;
    // Coins or gifts may have been bought: ask the backend for the real balance.
    _loadWallet(silent: true);
  }

  Future<void> _showCongratulations(int earned, bool asHost) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Congratulations',
      barrierColor: Colors.black87,
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (dialogContext, _, __) => Center(
        child: Material(
          color: Colors.transparent,
          child: _CongratulationsCard(
            earned: earned,
            buttonText: asHost ? 'Great!' : 'Awesome!',
            onClose: () => Navigator.pop(dialogContext),
          ),
        ),
      ),
      transitionBuilder: (_, animation, __, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
              scale: Tween(begin: 0.8, end: 1.0).animate(curved), child: child),
        );
      },
    );
  }

  // 1250000 -> 1,250,000
  String _formatNumber(int n) {
    final digits = n.abs().toString();
    String result = '';
    for (int i = 0; i < digits.length; i++) {
      final fromEnd = digits.length - i;
      result += digits[i];
      if (fromEnd > 1 && fromEnd % 3 == 1) result += ',';
    }
    return n < 0 ? '-$result' : result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      appBar: AppBar(
        backgroundColor: AppColors.darkBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: AppColors.white),
        title: const Text(
          'My Balance',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const LoadingView(message: 'Loading balance...');
    if (_errorMessage != null) {
      return ErrorRetryView(
        message: _errorMessage!,
        retrying: _isRetrying,
        onRetry: () => _loadWallet(retry: true),
      );
    }

    final wallet = _wallet!;

    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: () => _loadWallet(silent: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildBalanceCard(wallet),
            const SizedBox(height: 22),
            _buildActions(),
            const SizedBox(height: 26),
            _buildGifts(wallet),
            const SizedBox(height: 26),
            _buildRecent(),
          ],
        ),
      ),
    );
  }

  // The big pink card: coins, then diamonds and gifts owned.
  Widget _buildBalanceCard(WalletModel wallet) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEC4899), Color(0xFFA21CAF), Color(0xFF6D28D9)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withOpacity(0.35),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COIN BALANCE',
            style: TextStyle(
              color: AppColors.white.withOpacity(0.8),
              fontSize: 13,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                    color: AppColors.gold, shape: BoxShape.circle),
                child: const Icon(Icons.monetization_on_rounded,
                    color: Color(0xFF8A5A00), size: 30),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _formatNumber(wallet.coins),
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 44,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _miniStat(
                  icon: Icons.diamond_rounded,
                  iconColor: AppColors.diamondBlue,
                  label: 'Diamonds',
                  value: _formatNumber(wallet.diamonds),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _miniStat(
                  icon: Icons.card_giftcard_rounded,
                  iconColor: AppColors.white,
                  label: 'Gifts owned',
                  value: _formatNumber(wallet.giftCount),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 18),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      color: AppColors.white.withOpacity(0.85), fontSize: 13)),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _action(Icons.monetization_on_rounded, AppColors.gold, 'Buy Coins',
            () => _open('/buy-coins')),
        _action(Icons.card_giftcard_rounded, AppColors.primaryPink, 'Buy Gifts',
            () => _open('/buy-gifts')),
        _action(Icons.swap_horiz_rounded, AppColors.diamondBlue,
            'Diamonds to coins', () => _open('/buy-coins', arguments: 'diamonds')),
        _action(Icons.account_balance_rounded, const Color(0xFF22C55E),
            'Withdraw', () => _open('/payout')),
      ],
    );
  }

  Widget _action(IconData icon, Color color, String label, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: AppColors.darkSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.softGrey.withOpacity(0.2)),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGifts(WalletModel wallet) {
    // The gifts the app knows, so each one shows its own picture.
    final codes = <String>[
      ...(GiftService.cachedItems ?? const [GiftItemModel.flower])
          .map((i) => i.code),
    ];
    for (final code in wallet.gifts.keys) {
      if (!codes.contains(code)) codes.add(code);
    }
    final owned = codes.where((c) => (wallet.gifts[c] ?? 0) > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Your gifts',
                  style: TextStyle(
                      color: AppColors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
            ),
            GestureDetector(
              onTap: () => _open('/buy-gifts'),
              child: const Text('Buy more',
                  style: TextStyle(
                      color: AppColors.primaryPink,
                      fontSize: 14,
                      fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (owned.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.darkSurface,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Text(
              'You do not own any gifts yet. Buy some and send them during any live.',
              style: TextStyle(color: AppColors.softGrey, fontSize: 14, height: 1.4),
            ),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final code in owned)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.darkSurface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(giftAssetFor(code), width: 38, height: 38),
                      const SizedBox(width: 10),
                      Text('x${wallet.gifts[code]}',
                          style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildRecent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Recent activity',
            style: TextStyle(
                color: AppColors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_recent.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Nothing yet. Your purchases and gift earnings show up here.',
                style: TextStyle(color: AppColors.softGrey, fontSize: 14)),
          )
        else
          for (final t in _recent) _activityRow(t),
      ],
    );
  }

  String _titleFor(TransactionModel t) {
    switch (t.type) {
      case 'coin_purchase':
        return 'Bought coins';
      case 'gift_purchase':
        return 'Bought gifts';
      case 'gift_sent':
      case 'flower_sent':
        return 'Sent a gift';
      case 'diamond_earned':
        return 'Gift earnings';
      case 'diamonds_to_coins':
        return 'Diamonds to coins';
      case 'withdrawal':
        return 'Withdrawal';
      case 'withdrawal_refund':
        return 'Withdrawal refund';
      default:
        return 'Wallet update';
    }
  }

  Widget _activityRow(TransactionModel t) {
    final gain = t.amount >= 0;
    final color = t.asset == 'diamonds'
        ? AppColors.diamondBlue
        : (t.asset == 'coins' ? AppColors.gold : AppColors.primaryPink);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(
            bottom: BorderSide(color: AppColors.softGrey.withOpacity(0.15))),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
                gain ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                color: color,
                size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_titleFor(t),
                    style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                if (t.description != null)
                  Text(t.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.softGrey, fontSize: 13)),
              ],
            ),
          ),
          Text(
            '${gain ? '+' : '-'} ${_formatNumber(t.amount.abs())} ${t.asset}',
            style: TextStyle(
                color: color, fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

// The "Congratulations" card: a pulsing diamond, a few sparkles and the
// diamonds earned during the live.
class _CongratulationsCard extends StatefulWidget {
  final int earned;
  final String buttonText;
  final VoidCallback onClose;

  const _CongratulationsCard({
    required this.earned,
    required this.buttonText,
    required this.onClose,
  });

  @override
  State<_CongratulationsCard> createState() => _CongratulationsCardState();
}

class _CongratulationsCardState extends State<_CongratulationsCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diamonds = widget.earned == 1 ? '1 diamond' : '${widget.earned} diamonds';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 28),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      constraints: const BoxConstraints(maxWidth: 360),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.primaryPink.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withOpacity(0.35),
            blurRadius: 40,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 150,
            height: 130,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                final pulse = 1 + 0.08 * math.sin(t * 2 * math.pi);
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    for (int i = 0; i < 8; i++) _sparkle(i, t),
                    Transform.scale(
                      scale: pulse,
                      child: Container(
                        width: 92,
                        height: 92,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.diamondBlue.withOpacity(0.16),
                        ),
                        child: const Icon(Icons.diamond_rounded,
                            color: AppColors.diamondBlue, size: 56),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          const Text('Congratulations!',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppColors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              style: const TextStyle(
                  color: AppColors.softGrey, fontSize: 15, height: 1.4),
              children: [
                const TextSpan(text: 'You have earned '),
                TextSpan(
                  text: diamonds,
                  style: const TextStyle(
                      color: AppColors.diamondBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: 17),
                ),
                const TextSpan(text: ' from this live stream.'),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: widget.onClose,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPink,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25)),
              ),
              child: Text(widget.buttonText,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  // A small star that drifts out from the diamond and fades.
  Widget _sparkle(int index, double t) {
    final phase = (t + index / 8) % 1.0;
    final angle = index * (math.pi / 4) + 0.3;
    final distance = 44 + 30 * phase;
    return Transform.translate(
      offset: Offset(math.cos(angle) * distance, math.sin(angle) * distance),
      child: Opacity(
        opacity: (1 - phase).clamp(0.0, 1.0),
        child: Icon(Icons.auto_awesome_rounded,
            color: index.isEven ? AppColors.gold : AppColors.primaryPink,
            size: 10 + 8 * (1 - phase)),
      ),
    );
  }
}
