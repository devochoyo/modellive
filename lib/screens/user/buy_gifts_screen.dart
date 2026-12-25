import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../model/gift_item_model.dart';
import '../../model/wallet_model.dart';
import '../../service/api_service.dart';
import '../../service/gift_service.dart';
import '../../service/wallet_service.dart';
import '../../widget/common_widgets.dart';
import '../colors.dart';

// Buy gifts (the flower is one of them) with coins or diamonds. The gifts go
// into the person's collection and are used first when sending in a live.
// Open it with: Navigator.pushNamed(context, '/buy-gifts')
//
// Safety: this screen never changes a balance itself. The backend charges the
// price and answers with the new wallet.
class BuyGiftsScreen extends StatefulWidget {
  const BuyGiftsScreen({super.key});

  @override
  State<BuyGiftsScreen> createState() => _BuyGiftsScreenState();
}

class _BuyGiftsScreenState extends State<BuyGiftsScreen> {
  List<GiftItemModel> _items = [];
  WalletModel? _wallet;
  int _diamondRate = 0; // coins one diamond is worth (admin setting)
  String? _selectedCode;
  int _quantity = 1;
  @override
  void dispose() {
    _quantityText.dispose();
    super.dispose();
  }

  final _quantityText = TextEditingController(text: '1');

  void _setQuantity(int value) {
    setState(() => _quantity = value.clamp(1, 1000).toInt());
    _quantityText.text = '$_quantity';
  }
  String _payWith = 'coins'; // or 'diamonds'

  bool _isLoading = true;
  bool _isRetrying = false;
  bool _isBuying = false;
  String? _errorMessage;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool retry = false}) async {
    setState(() {
      if (retry) {
        _isRetrying = true;
      } else {
        _isLoading = true;
      }
    });
    try {
      final items = await GiftService.getGiftItems();
      final wallet = await WalletService.getWallet();
      int rate = _diamondRate;
      try {
        final rates = await WalletService.getWalletRates();
        final value = rates['diamond_to_coins'];
        if (value is num) rate = value.toInt();
      } catch (_) {
        // Paying with diamonds stays unavailable until the rate loads.
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _wallet = wallet;
        _diamondRate = rate;
        _selectedCode ??= items.first.code;
        _errorMessage = null;
        _isLoading = false;
        _isRetrying = false;
      });
    } on ApiException catch (e) {
      _showLoadError(e.message);
    } catch (_) {
      _showLoadError('Could not load the gifts. Please try again.');
    }
  }

  void _showLoadError(String message) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _isLoading = false;
      _isRetrying = false;
    });
  }

  GiftItemModel? get _selected {
    for (final item in _items) {
      if (item.code == _selectedCode) return item;
    }
    return null;
  }

  int _ownedOf(GiftItemModel item) => _wallet?.gifts[item.code] ?? item.owned;

  // What the chosen gifts cost in the chosen currency.
  int _cost(GiftItemModel item) {
    final coins = item.coinCost * _quantity;
    if (_payWith == 'coins') return coins;
    if (_diamondRate < 1) return 0;
    return (coins + _diamondRate - 1) ~/ _diamondRate; // rounded up
  }

  Future<void> _buy() async {
    final item = _selected;
    final wallet = _wallet;
    if (item == null || wallet == null || _isBuying) return;
    final cost = _cost(item);
    if (_payWith == 'diamonds' && _diamondRate < 1) return;
    final have = _payWith == 'coins' ? wallet.coins : wallet.diamonds;
    if (cost > have) {
      setState(() => _message = _payWith == 'coins'
          ? 'You do not have enough coins.'
          : 'You do not have enough diamonds.');
      return;
    }
    setState(() {
      _isBuying = true;
      _message = null;
    });
    try {
      final fresh = await GiftService.buyGifts(
        itemCode: item.code,
        quantity: _quantity,
        payWith: _payWith,
      );
      if (!mounted) return;
      setState(() {
        _wallet = fresh;
        _isBuying = false;
      });
      await _showSuccess(item, _quantity);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isBuying = false;
        _message = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBuying = false;
        _message = 'Could not buy the gifts. Please try again.';
      });
    }
  }

  Future<void> _showSuccess(GiftItemModel item, int quantity) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(giftAssetFor(item.code), width: 84, height: 84),
              const SizedBox(height: 16),
              const Text('Gifts Added!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text(
                '$quantity x ${item.name} ${quantity == 1 ? 'is' : 'are'} now in your gifts. Send them during any live.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.softGrey, fontSize: 15, height: 1.4),
              ),
              const SizedBox(height: 22),
              PinkButton(
                text: 'Done',
                width: double.infinity,
                height: 50,
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wallet = _wallet;
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      appBar: AppBar(
        backgroundColor: AppColors.darkBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: AppColors.white),
        title: const Text('Buy Gifts',
            style: TextStyle(
                color: AppColors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold)),
        actions: [
          if (wallet != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.monetization_on_rounded,
                        color: AppColors.gold, size: 22),
                    const SizedBox(width: 6),
                    Text('${wallet.coins}',
                        style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const LoadingView(message: 'Loading gifts...');
    if (_errorMessage != null) {
      return ErrorRetryView(
        message: _errorMessage!,
        retrying: _isRetrying,
        onRetry: () => _load(retry: true),
      );
    }
    final item = _selected;
    final wallet = _wallet;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Stock up, then send them during any live. Prices are set by ModelLive.',
                  style: TextStyle(
                      color: AppColors.softGrey, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.05,
                  children: _items.map(_buildTile).toList(),
                ),
                if (item != null) ...[
                  const SizedBox(height: 22),
                  Text('Selected: ${item.name}',
                      style: const TextStyle(
                          color: AppColors.softGrey, fontSize: 14)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _roundButton(Icons.remove_rounded, outlined: true,
                          onTap: () {
                        _setQuantity(_quantity - 1);
                      }),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          height: 60,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.darkSurface,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: TextField(
                            controller: _quantityText,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            decoration: const InputDecoration(
                                border: InputBorder.none, filled: false),
                            style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.bold),
                            onChanged: (v) => setState(() => _quantity =
                                (int.tryParse(v) ?? 1).clamp(1, 1000).toInt()),
                            onEditingComplete: () {
                              _setQuantity(_quantity);
                              FocusScope.of(context).unfocus();
                            },
                            onTapOutside: (_) {
                              _setQuantity(_quantity);
                              FocusScope.of(context).unfocus();
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _roundButton(Icons.add_rounded, onTap: () {
                        _setQuantity(_quantity + 1);
                      }),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text('Pay with',
                          style: TextStyle(
                              color: AppColors.softGrey, fontSize: 14)),
                      const SizedBox(width: 12),
                      _payChip('Coins', 'coins'),
                      const SizedBox(width: 10),
                      _payChip('Diamonds', 'diamonds'),
                    ],
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(_message!,
                        style: const TextStyle(
                            color: AppColors.primaryPink, fontSize: 13)),
                  ],
                  if (wallet != null && _payWith == 'diamonds') ...[
                    const SizedBox(height: 10),
                    Text(
                        _diamondRate > 0
                            ? 'You have ${wallet.diamonds} diamonds. 1 diamond = $_diamondRate coins.'
                            : 'Loading the diamond rate...',
                        style: const TextStyle(
                            color: AppColors.softGrey, fontSize: 13)),
                  ],
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Opacity(
            opacity: item == null || (_payWith == 'diamonds' && _diamondRate < 1) ? 0.5 : 1,
            child: PinkButton(
              text: item == null
                  ? 'Select a gift'
                  : 'Buy',
              width: double.infinity,
              loading: _isBuying,
              onPressed: item == null ? null : _buy,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTile(GiftItemModel item) {
    final selected = item.code == _selectedCode;
    final owned = _ownedOf(item);
    return GestureDetector(
      onTap: _isBuying
          ? null
          : () => setState(() {
                _selectedCode = item.code;
                _message = null;
              }),
      child: Container(
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryPink.withOpacity(0.10)
              : AppColors.darkSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected
                ? AppColors.primaryPink
                : AppColors.softGrey.withOpacity(0.18),
            width: selected ? 2 : 1,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(giftAssetFor(item.code), width: 64, height: 64),
                  const SizedBox(height: 8),
                  Text(item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text('${item.coinCost} coins',
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 14,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            if (owned > 0)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPink,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('x$owned',
                      style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _payChip(String text, String value) {
    final selected = _payWith == value;
    return GestureDetector(
      onTap: () => setState(() {
        _payWith = value;
        _message = null;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryPink : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected
                  ? AppColors.primaryPink
                  : AppColors.softGrey.withOpacity(0.4)),
        ),
        child: Text(text,
            style: const TextStyle(
                color: AppColors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold)),
      ),
    );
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
}
