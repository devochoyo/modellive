import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../model/coin_package_model.dart';
import '../../model/wallet_model.dart';
import '../../service/api_service.dart';
import '../../service/purchase_service.dart';
import '../../service/wallet_service.dart';
import '../../widget/common_widgets.dart';
import '../colors.dart';

// Buy coins with money (Google Play Billing) or with diamonds.
// Open it with: Navigator.pushNamed(context, '/buy-coins')
// Pass the argument 'diamonds' to open the "Pay with diamonds" tab.
//
// Safety: this screen never adds coins itself. PurchaseService sends the
// Google Play purchase token to the backend, consumes the purchase only after
// the backend confirmed it, and then calls onCompleted. Only then is the
// success message shown, and the balance is reloaded from the backend.
class BuyCoinsScreen extends StatefulWidget {
  const BuyCoinsScreen({super.key});

  @override
  State<BuyCoinsScreen> createState() => _BuyCoinsScreenState();
}

class _BuyCoinsScreenState extends State<BuyCoinsScreen> {
  WalletModel? _wallet;
  bool _walletRefreshing = false;

  List<CoinPackageModel> _packages = [];
  // Google Play details (with the localized price), by product id.
  final Map<String, ProductDetails> _products = {};
  String? _selectedProductId;

  bool _isLoading = true;
  bool _isRetrying = false;
  bool _isBuying = false;
  String? _errorMessage;

  // The "Pay with diamonds" tab.
  bool _payWithDiamonds = false;
  bool _tabChosen = false; // the route argument is read once
  int _diamondRate = 0; // coins one diamond buys (admin setting); 0 = not loaded
  int _diamondsToUse = 10;
  bool _converting = false;

  @override
  void initState() {
    super.initState();
    // Callbacks first, so nothing delivered by the listener is missed.
    PurchaseService.onPending = _onPending;
    PurchaseService.onCancelled = _onCancelled;
    PurchaseService.onFailed = _onFailed;
    PurchaseService.onCompleted = _onCompleted;
    PurchaseService.startListening();

    _loadWallet();
    _loadPackages();
    _loadRate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tabChosen) return;
    _tabChosen = true;
    _payWithDiamonds = ModalRoute.of(context)?.settings.arguments == 'diamonds';
  }

  Future<void> _loadRate() async {
    try {
      final rates = await WalletService.getWalletRates();
      final rate = rates['diamond_to_coins'];
      if (!mounted || rate is! num) return;
      setState(() => _diamondRate = rate.toInt());
    } catch (_) {
      // The diamonds tab shows a message until the rate loads.
    }
  }

  @override
  void dispose() {
    // The listener keeps running so a purchase in progress still gets
    // verified. Only this screen's callbacks are removed.
    PurchaseService.onPending = null;
    PurchaseService.onCancelled = null;
    PurchaseService.onFailed = null;
    PurchaseService.onCompleted = null;
    super.dispose();
  }

  // ---------- Loading ----------

  Future<void> _loadWallet() async {
    if (mounted) setState(() => _walletRefreshing = true);
    try {
      final wallet = await WalletService.getWallet();
      if (!mounted) return;
      setState(() {
        _wallet = wallet;
        _walletRefreshing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _walletRefreshing = false);
    }
  }

  Future<void> _loadPackages({bool retry = false}) async {
    setState(() {
      if (retry) {
        _isRetrying = true;
      } else {
        _isLoading = true;
      }
    });

    try {
      final available = await PurchaseService.isStoreAvailable();
      if (!available) {
        _showLoadError(
            'Coin purchases are temporarily unavailable. Please try again later.');
        return;
      }

      final packages = await PurchaseService.getCoinPackages();
      final products = await PurchaseService.loadProducts(packages);
      if (!mounted) return;

      setState(() {
        _packages = packages;
        _products.clear();
        for (var product in products) {
          _products[product.id] = product;
        }
        // Forget a selection that is no longer available.
        if (_selectedProductId != null &&
            !_products.containsKey(_selectedProductId)) {
          _selectedProductId = null;
        }
        _errorMessage = null;
        _isLoading = false;
        _isRetrying = false;
      });
    } on ApiException catch (e) {
      _showLoadError(e.message);
    } catch (_) {
      _showLoadError(
          'Coin purchases are temporarily unavailable. Please try again later.');
    }

    if (retry) _loadWallet();
  }

  void _showLoadError(String message) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _isLoading = false;
      _isRetrying = false;
    });
  }

  // ---------- Purchase ----------

  Future<void> _buy() async {
    if (_isBuying) return;
    final product = _products[_selectedProductId];
    if (product == null) return;

    setState(() => _isBuying = true);
    try {
      // The result arrives in the callbacks below.
      await PurchaseService.startPurchase(product);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBuying = false);
      _showMessage(e is ApiException
          ? e.message
          : 'The purchase could not be started. Please try again.');
    }
  }

  void _onPending() {
    if (!mounted) return;
    setState(() => _isBuying = true);
  }

  void _onCancelled() {
    if (!mounted) return;
    setState(() => _isBuying = false);
    _showMessage('Purchase cancelled.');
  }

  void _onFailed(String message) {
    if (!mounted) return;
    setState(() => _isBuying = false);
    _showMessage(message);
  }

  // Called only after the backend verified the purchase.
  void _onCompleted(Map<String, dynamic> result) {
    if (!mounted) return;
    setState(() => _isBuying = false);
    _showSuccessDialog(
        'Purchase Successful!', 'Your coins have been added to your ModelLive wallet.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showSuccessDialog(String title, String message) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppColors.darkSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withOpacity(0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.monetization_on_rounded,
                      color: AppColors.gold, size: 56),
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.softGrey,
                    fontSize: 15,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                PinkButton(
                  text: 'Done',
                  width: double.infinity,
                  height: 50,
                  onPressed: () => Navigator.pop(dialogContext),
                ),
              ],
            ),
          ),
        );
      },
    );

    // The new balance comes from the backend, never from a local sum.
    if (mounted) _loadWallet();
  }

  // ---------- Diamonds to coins ----------

  Future<void> _convert() async {
    if (_converting) return;
    final wallet = _wallet;
    if (wallet == null || _diamondRate < 1) return;
    if (_diamondsToUse < 1 || _diamondsToUse > wallet.diamonds) return;
    setState(() => _converting = true);
    try {
      final result = await WalletService.convertDiamonds(_diamondsToUse);
      if (!mounted) return;
      setState(() {
        _converting = false;
        _wallet = result.wallet;
        if (_diamondsToUse > result.wallet.diamonds) {
          _diamondsToUse = result.wallet.diamonds > 0 ? result.wallet.diamonds : 1;
        }
      });
      await _showSuccessDialog('Coins Added!',
          '${_formatNumber(result.coinsReceived)} coins have been added to your ModelLive wallet.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _converting = false);
      _showMessage(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _converting = false);
      _showMessage('Could not convert your diamonds. Please try again.');
    }
  }

  // ---------- Screen ----------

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
          'Buy Coins',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: _coinChip()),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: _buildTabs(),
            ),
            Expanded(
              child: _payWithDiamonds ? _buildDiamondsTab() : _buildMoneyTab(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _coinChip() {
    if (_walletRefreshing) return const TypingDots(dotSize: 6);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.monetization_on_rounded,
            color: AppColors.gold, size: 22),
        const SizedBox(width: 6),
        Text(
          _wallet == null ? '--' : _formatNumber(_wallet!.coins),
          style: const TextStyle(
              color: AppColors.white, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildTabs() {
    Widget tab(String text, bool selected, VoidCallback onTap) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.primaryPink : Colors.transparent,
              borderRadius: BorderRadius.circular(23),
            ),
            child: Text(
              text,
              style: TextStyle(
                color: selected ? AppColors.white : AppColors.softGrey,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(27),
      ),
      child: Row(
        children: [
          tab('Pay with money', !_payWithDiamonds,
              () => setState(() => _payWithDiamonds = false)),
          tab('Pay with diamonds', _payWithDiamonds,
              () => setState(() => _payWithDiamonds = true)),
        ],
      ),
    );
  }

  // ---------- Pay with money ----------

  Widget _buildMoneyTab() {
    if (_isLoading) return const LoadingView(message: 'Loading coin packages...');
    if (_errorMessage != null) {
      return ErrorRetryView(
        message: _errorMessage!,
        retrying: _isRetrying,
        onRetry: () => _loadPackages(retry: true),
      );
    }
    if (_packages.isEmpty) {
      return const EmptyStateView(
        icon: Icons.monetization_on_outlined,
        title: 'No Packages Yet',
        message: 'Coin packages are not available right now. Please check back soon.',
      );
    }

    final selectedPackage = _packages
        .where((p) => p.productId == _selectedProductId && _products.containsKey(p.productId))
        .toList();
    final canBuy = selectedPackage.isNotEmpty;
    final bestValueId = _bestValueProductId();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            children: [
              for (final package in _packages)
                _buildPackageRow(package, package.productId == bestValueId),
            ],
          ),
        ),
        _bottomBar(
          child: Opacity(
            opacity: canBuy || _isBuying ? 1 : 0.5,
            child: PinkButton(
              text: canBuy
                  ? 'Buy ${_formatNumber(selectedPackage.first.coins)} coins · ${_products[_selectedProductId]!.price}'
                  : 'Select a package',
              width: double.infinity,
              loading: _isBuying,
              onPressed: canBuy ? _buy : null,
            ),
          ),
        ),
      ],
    );
  }

  // The package with the lowest price for each coin (only when it is clear).
  String? _bestValueProductId() {
    String? best;
    double bestRate = double.infinity;
    int counted = 0;
    for (final package in _packages) {
      final product = _products[package.productId];
      if (product == null || package.coins < 1 || product.rawPrice <= 0) continue;
      counted++;
      final rate = product.rawPrice / package.coins;
      if (rate < bestRate) {
        bestRate = rate;
        best = package.productId;
      }
    }
    return counted >= 3 ? best : null;
  }

  Widget _bottomBar({required Widget child}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: child,
    );
  }

  Widget _buildPackageRow(CoinPackageModel package, bool bestValue) {
    final product = _products[package.productId];
    final available = product != null;
    final selected = _selectedProductId == package.productId;

    return GestureDetector(
      onTap: (!available || _isBuying)
          ? null
          : () => setState(() => _selectedProductId = package.productId),
      child: Opacity(
        opacity: available ? 1 : 0.5,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primaryPink.withOpacity(0.10)
                : AppColors.darkSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? AppColors.primaryPink
                  : AppColors.softGrey.withOpacity(0.18),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                    color: AppColors.gold, shape: BoxShape.circle),
                child: const Icon(Icons.monetization_on_rounded,
                    color: Color(0xFF8A5A00), size: 30),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Text(
                  '${_formatNumber(package.coins)} coins',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (bestValue) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPink,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('BEST VALUE',
                      style: TextStyle(
                          color: AppColors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ),
              ],
              const Spacer(),
              // The price comes from Google Play, never from this app.
              Text(
                product != null ? product.price : 'Unavailable',
                style: TextStyle(
                  color: available ? AppColors.white : AppColors.softGrey,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Pay with diamonds ----------

  Widget _buildDiamondsTab() {
    final wallet = _wallet;
    final diamonds = wallet?.diamonds ?? 0;
    final rate = _diamondRate;
    final amount = _diamondsToUse;
    final valid = wallet != null && rate > 0 && amount >= 1 && amount <= diamonds;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.darkSurface,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.diamond_rounded,
                            color: AppColors.diamondBlue, size: 22),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text('Your diamonds',
                              style: TextStyle(
                                  color: AppColors.softGrey, fontSize: 15)),
                        ),
                        Text(_formatNumber(diamonds),
                            style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text('Diamonds to use',
                        style:
                            TextStyle(color: AppColors.softGrey, fontSize: 14)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _roundButton(Icons.remove_rounded, outlined: true,
                            onTap: () => _changeDiamonds(-1)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            height: 64,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.darkBackground,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text('$amount',
                                style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _roundButton(Icons.add_rounded,
                            onTap: () => _changeDiamonds(1)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final n in const [10, 50, 100])
                          _quickChip('$n', amount == n, () => _setDiamonds(n)),
                        _quickChip('All', diamonds > 0 && amount == diamonds,
                            () => _setDiamonds(diamonds)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.swap_horiz_rounded,
                      color: AppColors.primaryPink, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    rate > 0
                        ? '1 diamond = $rate coins'
                        : 'Loading the rate...',
                    style: const TextStyle(
                        color: AppColors.softGrey, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.gold.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.gold.withOpacity(0.35)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                          color: AppColors.gold, shape: BoxShape.circle),
                      child: const Icon(Icons.monetization_on_rounded,
                          color: Color(0xFF8A5A00), size: 34),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('You will get',
                              style: TextStyle(
                                  color: AppColors.softGrey, fontSize: 14)),
                          Text(
                            '${_formatNumber(rate > 0 ? amount * rate : 0)} coins',
                            style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (wallet != null && diamonds < 1) ...[
                const SizedBox(height: 14),
                const Text(
                  'You have no diamonds yet. Earn them from gifts during a live.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.softGrey, fontSize: 13),
                ),
              ] else if (wallet != null && amount > diamonds) ...[
                const SizedBox(height: 14),
                const Text('You do not have that many diamonds.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.primaryPink, fontSize: 13)),
              ],
            ],
          ),
        ),
        _bottomBar(
          child: Opacity(
            opacity: valid || _converting ? 1 : 0.5,
            child: PinkButton(
              text: 'Convert $amount diamonds',
              width: double.infinity,
              loading: _converting,
              onPressed: valid ? _convert : null,
            ),
          ),
        ),
      ],
    );
  }

  void _setDiamonds(int n) {
    setState(() => _diamondsToUse = n < 1 ? 1 : n);
  }

  void _changeDiamonds(int by) {
    final max = _wallet?.diamonds ?? 0;
    final next = _diamondsToUse + by;
    if (next < 1) return;
    if (by > 0 && max > 0 && next > max) return;
    setState(() => _diamondsToUse = next);
  }

  Widget _roundButton(IconData icon,
      {required VoidCallback onTap, bool outlined = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: outlined ? Colors.transparent : AppColors.primaryPink,
          border: outlined
              ? Border.all(color: AppColors.primaryPink, width: 1.5)
              : null,
        ),
        child: Icon(icon,
            color: outlined ? AppColors.primaryPink : AppColors.white, size: 28),
      ),
    );
  }

  Widget _quickChip(String text, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryPink : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: selected
                  ? AppColors.primaryPink
                  : AppColors.softGrey.withOpacity(0.4)),
        ),
        child: Text(text,
            style: const TextStyle(
                color: AppColors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold)),
      ),
    );
  }

  // 1250000 -> 1,250,000
  String _formatNumber(int n) {
    final digits = n.toString();
    String result = '';
    for (int i = 0; i < digits.length; i++) {
      final fromEnd = digits.length - i;
      result += digits[i];
      if (fromEnd > 1 && fromEnd % 3 == 1) result += ',';
    }
    return result;
  }
}
