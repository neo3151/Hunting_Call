import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart' hide PurchaseStatus;
import 'package:outcall/core/services/analytics_service.dart';
import 'package:outcall/core/theme/app_colors.dart';
import 'package:outcall/features/payment/data/payment_repository.dart';
import 'package:outcall/features/payment/presentation/controllers/payment_controller.dart';
import 'package:outcall/features/profile/presentation/controllers/profile_controller.dart';
import 'package:outcall/features/demo/demo_mode_controller.dart';
import 'package:outcall/features/settings/presentation/privacy_policy_screen.dart';
import 'package:outcall/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

/// Luxury upgrade screen — fetches real prices from App Store / Google Play on mobile,
/// falls back to static prices on desktop or if the store is unavailable.

class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key});

  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PaywallScreen(),
    );
  }

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;

  List<ProductDetails> _storeProducts = [];
  bool _isLoadingProducts = true;

  static const _staticPlans = [
    _PlanOption(
        id: 'outcall_premium_monthly',
        title: 'Monthly',
        price: '\$4.99',
        period: '/mo'),
    _PlanOption(
        id: 'outcall_premium_yearly',
        title: 'Yearly',
        price: '\$29.99',
        period: '/yr'),
  ];

  String _selectedProductId = 'outcall_premium_yearly';

  bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    AnalyticsService.logPaywallViewed();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    if (!_isMobile) {
      if (mounted) setState(() => _isLoadingProducts = false);
      return;
    }
    try {
      final repo = ref.read(paymentRepositoryProvider);
      if (repo is NativePaymentRepository) {
        final products = await repo.queryProducts();
        if (mounted) {
          setState(() {
            _storeProducts = products;
            _isLoadingProducts = false;
            if (_storeProducts.isNotEmpty) {
              final hasYearly =
                  _storeProducts.any((p) => p.id == 'outcall_premium_yearly');
              _selectedProductId = hasYearly
                  ? 'outcall_premium_yearly'
                  : _storeProducts.first.id;
            }
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingProducts = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingProducts = false);
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  List<_PlanOption> get _plans {
    if (_storeProducts.isNotEmpty) {
      // Sort products to ensure Monthly then Yearly order
      final sortedProducts = List<ProductDetails>.from(_storeProducts);
      sortedProducts.sort((a, b) {
        if (a.id.contains('monthly') && b.id.contains('yearly')) return -1;
        if (a.id.contains('yearly') && b.id.contains('monthly')) return 1;
        return 0;
      });

      return sortedProducts.map((p) {
        final cleanPrice = _stripBillingPeriod(p.price);
        final isMonthly = p.id.contains('monthly');
        return _PlanOption(
          id: p.id,
          title: isMonthly ? 'Monthly' : 'Yearly',
          price: cleanPrice,
          period: isMonthly ? '/mo' : '/yr',
        );
      }).toList();
    }
    return _staticPlans;
  }

  /// Strips billing period text from store price strings.
  /// e.g., "$24.99/30 min" → "$24.99", "$14.99 / year" → "$14.99",
  /// "US$149.99 / 5 minutes" → "US$149.99"
  String _stripBillingPeriod(String price) {
    // Strip common sandbox and store-injected billing period suffixes.
    // e.g., "$24.99/30 min" -> "$24.99"
    // e.g., "$4.99 (30 minutes)" -> "$4.99"
    // e.g., "$14.99 per year" -> "$14.99"

    // 1. Strip anything after a slash or " per "
    final slashMatch =
        RegExp(r'^(.*?\d[\d.,]*)\s*(/| per | - |\(|\[).*$').firstMatch(price);
    if (slashMatch != null) return slashMatch.group(1)!.trim();

    return price;
  }

  _PlanOption get _selectedPlan => _plans.firstWhere(
        (p) => p.id == _selectedProductId,
        orElse: () => _plans.first,
      );

  @override
  Widget build(BuildContext context) {
    final paymentState = ref.watch(paymentNotifierProvider);
    final colors = AppColors.of(context);

    // Show error feedback when a purchase fails (except when user cancels)
    ref.listen<PaymentState>(paymentNotifierProvider, (prev, next) {
      if (next.status == PurchaseStatus.failed && context.mounted) {
        final errorMsg = next.error ?? '';
        final isUserCancel = errorMsg.contains('cancelled') || errorMsg.contains('canceled');
        if (!isUserCancel) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMsg.contains('not found')
                  ? 'Product not available yet. Please try again later.'
                  : 'Purchase failed. Please try again.'),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        ref.read(paymentNotifierProvider.notifier).reset();
      }
    });

    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && result != true) {
          AnalyticsService.logPaywallAbandoned('manual_dismiss');
        }
      },
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.textSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  children: [
                    _buildHeader(colors),
                    const SizedBox(height: 24),
                    _buildComparisonMatrix(colors),
                    const SizedBox(height: 28),
                    if (_isLoadingProducts)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: CircularProgressIndicator(),
                      )
                    else
                      _buildPricingToggle(colors),
                    const SizedBox(height: 20),
                    if (!_isLoadingProducts)
                      _buildPurchaseButton(paymentState, colors),
                    const SizedBox(height: 12),
                    _buildRestoreButton(paymentState, colors),
                    const SizedBox(height: 16),
                    _buildLegal(colors),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppColorPalette colors) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                AppColors.accentGoldDark,
                AppColors.accentGold,
                AppColors.accentGoldLight
              ],
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: AppColors.accentGold.withOpacity(0.3),
                  blurRadius: 20,
                  spreadRadius: 2),
            ],
          ),
          child: const Icon(Icons.workspace_premium_rounded,
              size: 36, color: Colors.white),
        ),
        const SizedBox(height: 16),
        Text(S.of(context).unlockOutcallPro,
            style: TextStyle(
              fontFamily: 'Oswald',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
              color: colors.textPrimary,
            )),
        const SizedBox(height: 8),
        Text(
          'Master 135+ hunting calls with unlimited access',
          style: TextStyle(fontSize: 14, color: colors.textSecondary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildComparisonMatrix(AppColorPalette colors) {
    final features = [
      ('Call Library', '16 Free Calls', 'All 135+ Calls'),
      ('Audio Analysis', 'Basic Info', 'Detailed AI Scoring'),
      ('Daily Challenge', 'Free Calls Only', 'Unlimited Access'),
      ('Global Rankings', '✔️', '✔️'),
      ('Offline Practice', 'Free Calls', 'All Downloaded Calls'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: colors.cardOverlay,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              Expanded(
                  flex: 2,
                  child: Text(S.of(context).featureColumn,
                      style: _matrixHeaderStyle(colors))),
              Expanded(
                  flex: 1,
                  child: Text(S.of(context).freeColumn,
                      textAlign: TextAlign.center,
                      style: _matrixHeaderStyle(colors))),
              Expanded(
                  flex: 1,
                  child: Text(S.of(context).proColumn,
                      textAlign: TextAlign.center,
                      style: _matrixHeaderStyle(colors)
                          .copyWith(color: AppColors.accentGold))),
            ]),
          ),
          Divider(color: colors.border, height: 1),
          ...features.map((f) => Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  Expanded(
                      flex: 2,
                      child: Text(f.$1,
                          style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600))),
                  Expanded(
                      flex: 1,
                      child: Text(f.$2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: colors.textSecondary, fontSize: 12))),
                  Expanded(
                      flex: 1,
                      child: Text(f.$3,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: AppColors.accentGold,
                              fontSize: 12,
                              fontWeight: FontWeight.w600))),
                ]),
              )),
        ],
      ),
    );
  }

  TextStyle _matrixHeaderStyle(AppColorPalette colors) {
    return TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.bold,
        letterSpacing: 1,
        color: colors.textTertiary);
  }

  Widget _buildPricingToggle(AppColorPalette colors) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
          color: colors.surfaceLight, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: _plans.map((plan) {
          final isSelected = _selectedProductId == plan.id;
          final isYearly = plan.id.contains('yearly');
          return _pricingOption(
            plan.title,
            plan.price,
            plan.period,
            isSelected,
            colors,
            () => setState(() => _selectedProductId = plan.id),
            showBadge: isYearly,
          );
        }).toList(),
      ),
    );
  }

  Widget _pricingOption(String title, String price, String period,
      bool selected, AppColorPalette colors, VoidCallback onTap,
      {bool showBadge = false}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? Border.all(color: AppColors.accentGold.withOpacity(0.5))
                : null,
            boxShadow: selected
                ? [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.15), blurRadius: 8)
                  ]
                : null,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(children: [
                Center(
                  child: Text(title,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: selected
                              ? colors.textPrimary
                              : colors.textTertiary)),
                ),
                const SizedBox(height: 2),
                Center(
                  child: RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: price,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? AppColors.accentGold
                                : colors.textSubtle,
                          ),
                        ),
                        TextSpan(
                          text: period,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
              if (showBadge)
                Positioned(
                  top: -24,
                  right: -4,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.accentGold,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.accentGold.withOpacity(0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2))
                      ],
                    ),
                    child: const Text(
                      'SAVE OVER 50%',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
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

  Widget _buildPurchaseButton(
      PaymentState paymentState, AppColorPalette colors) {
    final profile = ref.watch(profileNotifierProvider).profile;
    final isProcessing = paymentState.isProcessing;
    final plan = _selectedPlan;
    final buttonText = 'Upgrade — ${plan.price}${plan.period}';

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: AnimatedBuilder(
        animation: _shimmerController,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: const [
                  AppColors.accentGoldDark,
                  AppColors.accentGold,
                  AppColors.accentGoldLight,
                  AppColors.accentGold,
                  AppColors.accentGoldDark
                ],
                stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
                begin: Alignment(-1.0 + 2.0 * _shimmerController.value, 0),
                end: Alignment(1.0 + 2.0 * _shimmerController.value, 0),
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: AppColors.accentGold.withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: isProcessing
                    ? null
                    : () async {
                        final userId = profile?.id ?? '';
                        if (userId.isNotEmpty) {
                          if (kIsWeb && !ref.read(demoModeProvider).canPreviewPremium) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Premium preview is available for invited prospects.'),
                              ),
                            );
                            return;
                          }

                          if (kIsWeb) {
                            ref.read(demoModeProvider.notifier).enablePremium();
                            await ref
                                .read(profileNotifierProvider.notifier)
                                .enableDemoPremium(userId);
                            if (context.mounted) {
                              Navigator.of(context).pop(true);
                            }
                            return;
                          }

                          AnalyticsService.logPurchaseStarted(_selectedProductId);
                          final success = await ref
                              .read(paymentNotifierProvider.notifier)
                              .purchasePremium(userId,
                                  packageId: _selectedProductId);
                          if (context.mounted) {
                            if (success) {
                              AnalyticsService.logPurchaseCompleted(_selectedProductId);
                              await ref
                                  .read(profileNotifierProvider.notifier)
                                  .loadProfile(userId);
                              if (context.mounted) {
                                Navigator.of(context).pop(true);
                              }
                            }
                            // Error feedback is handled by the ref.listen above
                          }
                        }
                      },
                borderRadius: BorderRadius.circular(16),
                child: Center(
                  child: isProcessing
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white))
                      : Text(buttonText,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.5)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRestoreButton(
      PaymentState paymentState, AppColorPalette colors) {
    final profile = ref.watch(profileNotifierProvider).profile;
    return TextButton(
      onPressed: paymentState.isProcessing
          ? null
          : () async {
              final userId = profile?.id ?? '';
              if (userId.isNotEmpty) {
                final success = await ref
                    .read(paymentNotifierProvider.notifier)
                    .restorePurchases(userId);
                if (success && mounted) {
                  await ref
                      .read(profileNotifierProvider.notifier)
                      .loadProfile(userId);
                  if (mounted) Navigator.of(context).pop(true);
                }
              }
            },
      child: Text('Restore Purchases',
          style: TextStyle(
              fontSize: 13,
              color: colors.textTertiary,
              decoration: TextDecoration.underline)),
    );
  }

  Widget _buildLegal(AppColorPalette colors) {
    final isApple = !kIsWeb && (Platform.isIOS || Platform.isMacOS);
    final accountLabel = isApple ? 'Apple ID account' : 'Google Play account';
    final eulaUrl = isApple
        ? 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/'
        : 'https://play.google.com/intl/en-US_us/about/play-terms/';

    return Column(
      children: [
        Text(
          'Payment will be charged to your $accountLabel upon confirmation of purchase. '
          'Subscriptions automatically renew unless cancelled at least 24 hours before the end of the current billing period.',
          style: TextStyle(fontSize: 10, color: colors.textSubtle, height: 1.5),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
                );
              },
              child: Text(
                'Privacy Policy',
                style: TextStyle(
                  fontSize: 10,
                  color: colors.textTertiary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            Text(
              '•',
              style: TextStyle(fontSize: 10, color: colors.textSubtle),
            ),
            GestureDetector(
              onTap: () async {
                final uri = Uri.parse(eulaUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              child: Text(
                'Terms of Use (EULA)',
                style: TextStyle(
                  fontSize: 10,
                  color: colors.textTertiary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PlanOption {
  final String id;
  final String title;
  final String price;
  final String period;
  const _PlanOption(
      {required this.id,
      required this.title,
      required this.price,
      required this.period});
}
