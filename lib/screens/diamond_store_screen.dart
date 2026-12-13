import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/payu_checkout.dart';
import '../widgets/app_brand_background.dart';
import '../providers/language_provider.dart';

class DiamondStoreScreen extends StatefulWidget {
  /// true when opened from the dashboard's "Pay ₹1 & start" popup: the checkout opens right away.
  final bool autoStartSubscription;
  const DiamondStoreScreen({super.key, this.autoStartSubscription = false});
  @override
  State<DiamondStoreScreen> createState() => _DiamondStoreScreenState();
}

class _DiamondStoreScreenState extends State<DiamondStoreScreen> {
  static const String supportEmail = 'support@tubepilot.com';

  List<dynamic> packages = [];
  int balance = 0;
  bool loading = true;
  int? _payingDiamonds;

  final PayuCheckout _payu = PayuCheckout();

  Future<void> _openSupportEmail() async {
    final uri = Uri(scheme: 'mailto', path: supportEmail);
    final opened = await launchUrl(uri);
    if (!opened && mounted) {
      showToast(context, context.tr('diamond_support_error'), isError: true);
    }
  }

  @override
  void initState() {
    super.initState();
    _load(); // Rs1 offer lives on its own full-screen page now (no card / auto-start here)
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final pkgRes = await ApiService.instance.getDiamondPackages();
      debugPrint('[Diamond] packages loaded: ${pkgRes['packages']?.length}');
      setState(() {
        packages = [
          {
            'diamonds': 99,
            'priceINR': 10,
            'features': const ['10 Video Uploads', 'AI Title Generation', 'AI Description', 'AI Hashtags', '1 Thumbnail Prompt', 'Video SEO Optimizer'],
          },
          {
            'diamonds': 299,
            'priceINR': 25,
            'features': const ['30 Video Uploads', 'AI Title Generation', 'AI Description', 'AI Hashtags', '5 Thumbnail Prompts', 'Video SEO Optimizer'],
          },
          {
            'diamonds': 599,
            'priceINR': 45,
            'features': const ['60 Video Uploads', 'AI Title Generation', 'AI Description', 'AI Hashtags', '10 Thumbnail Prompts', 'Video SEO Optimizer', 'Channel SEO Score', 'Competitor Analysis Basic'],
          },
          {
            'diamonds': 799,
            'priceINR': 55,
            'features': const ['60 Video Uploads', 'AI Title Generation', 'AI Description', 'AI Hashtags', '20 Thumbnail Prompts', 'Video SEO Optimizer', 'Channel SEO Score', 'Competitor Analysis Advance'],
          },
        ];
        balance = pkgRes['currentBalance'] ?? 0;
      });
    } catch (e) {
      debugPrint('[Diamond] load failed: $e');
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _buy(int diamonds) async {
    if (_payingDiamonds != null) return;
    setState(() => _payingDiamonds = diamonds);
    try {
      final r = await _payu.pay(diamonds);
      if (!mounted) return;
      if (r.approved) {
        var updatedBalance = balance + diamonds;
        try {
          final refreshed = await ApiService.instance.getDiamondPackages();
          final serverBalance = (refreshed['currentBalance'] as num?)?.toInt();
          if (serverBalance != null && serverBalance > updatedBalance) updatedBalance = serverBalance;
        } catch (_) {}
        if (!mounted) return;
        setState(() => balance = updatedBalance);
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Payment Successful! 🎉'),
            content: Text('$diamonds Credits Added\nYour Balance: $balance Credits'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Start Using AI Tools'),
              ),
            ],
          ),
        );
      } else if (r.status == 'pending') {
        showToast(context, r.message, isError: false);
      } else if (r.status != 'cancelled') {
        showToast(context, r.message, isError: true);
      }
    } catch (e) {
      debugPrint('[PayU] Buy failed: $e');
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _payingDiamonds = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _payingDiamonds == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _payingDiamonds != null) {
          showToast(context, 'Please wait — confirming your payment...', isError: false);
        }
      },
      child: AppBrandBackground(
        watermarkWhenNormal: false,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Credit Store'),
          ),
          body: loading
              ? const LoadingView()
              : Stack(
                  children: [
                    SafeArea(
                  bottom: true,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).padding.bottom + 24),
                    children: [
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(border: Border.all(color: context.surfaces.border), borderRadius: BorderRadius.circular(16)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text(context.tr('your_balance'), style: TextStyle(color: context.surfaces.textDim, fontSize: 13)),
                          Text('$balance Credits', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                      const SizedBox(height: 20),
                      const Text('Choose a credit pack', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(
                        'Credits are for uploads and AI tools. Live Stream plans are sold separately.',
                        style: TextStyle(color: context.surfaces.textDim, fontSize: 12.5, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      ...List.generate(
                        packages.length,
                        (index) => Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _packageCard(context, index),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _enterpriseCard(),
                    ],
                  ),
                    ),
                    if (_payingDiamonds != null)
                      Positioned.fill(
                        child: ColoredBox(
                          color: Colors.black54,
                          child: Center(
                            child: Container(
                              margin: const EdgeInsets.all(28),
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Buying $_payingDiamonds Credits... Please don\'t press back', textAlign: TextAlign.center,
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                  const SizedBox(height: 8),
                                  Text('$_payingDiamonds Credits Pack', style: TextStyle(color: context.surfaces.textDim)),
                                  const SizedBox(height: 18),
                                  const CircularProgressIndicator(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _packageCard(BuildContext context, int index) {
    final p = packages[index];
    final diamonds = p['diamonds'] as int;
    final price = (p['priceINR'] as num).toDouble();
    final isPaying = _payingDiamonds == diamonds;
    final features = (p['features'] as List?)?.cast<String>() ?? const <String>[];

    String? badgeText;
    Color? badgeColor;
    if (packages.length >= 3) {
      if (index == packages.length - 1) {
        badgeText = context.tr('diamond_badge_best_value');
        badgeColor = AppColors.green;
      } else if (index == 1) {
        badgeText = context.tr('diamond_badge_popular');
        badgeColor = Theme.of(context).colorScheme.primary;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
      decoration: BoxDecoration(
        border: Border.all(color: badgeText != null ? (badgeColor ?? context.surfaces.border) : context.surfaces.border, width: badgeText != null ? 1.4 : 1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (badgeText != null)
            Positioned(
              top: -22,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    badgeText.toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.3),
                  ),
                ),
              ),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text('💎', style: TextStyle(fontSize: 30)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '₹${price.toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                        ),
                        const SizedBox(height: 2),
                        Text('$diamonds Diamonds', style: TextStyle(color: context.surfaces.textDim, fontSize: 12.5)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: context.surfaces.border),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: features
                    .map((feature) => Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text(
                            '• $feature',
                            style: TextStyle(color: context.surfaces.textDim, fontSize: 12.5, height: 1.25),
                          ),
                        ))
                    .toList(),
              ),
              Row(
                children: [
                  Icon(Icons.bolt_rounded, size: 14, color: AppColors.green),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('diamond_feature_instant'),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _payingDiamonds != null ? null : () => _buy(diamonds),
                  child: isPaying
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(context.tr('buy_btn')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _enterpriseCard() {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _openSupportEmail,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.workspaces_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('diamond_enterprise_title'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(context.tr('diamond_enterprise_subtitle'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.mail_outline_rounded, color: Colors.white, size: 14),
                      const SizedBox(width: 5),
                      Text(context.tr('diamond_enterprise_cta'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _enterpriseFeatureRow(context.tr('diamond_enterprise_feature_1')),
                const SizedBox(height: 6),
                _enterpriseFeatureRow(context.tr('diamond_enterprise_feature_2')),
                const SizedBox(height: 6),
                _enterpriseFeatureRow(context.tr('diamond_enterprise_feature_3')),
              ],
            ),
            const SizedBox(height: 12),
            Container(height: 1, color: Colors.white.withValues(alpha: 0.18)),
            const SizedBox(height: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.touch_app_rounded, color: Colors.white70, size: 13),
                const SizedBox(width: 6),
                Text(
                  context.tr('diamond_support_title'),
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _enterpriseFeatureRow(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.check_circle_rounded, color: Colors.white, size: 14),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12.5))),
      ],
    );
  }
}