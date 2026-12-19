import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/constants/app_config.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/notifications/local_notification_service.dart';
import '../../../core/payment/upi_intent_service.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/app_toast.dart';
import '../../../shared/models/payment_model.dart';
import '../../authentication/providers/auth_provider.dart';

class MemberPaymentScreen extends ConsumerStatefulWidget {
  const MemberPaymentScreen({super.key});

  @override
  ConsumerState<MemberPaymentScreen> createState() =>
      _MemberPaymentScreenState();
}

class _MemberPaymentScreenState extends ConsumerState<MemberPaymentScreen> {
  bool _processing = false;
  PaymentModel? _lastPayment;
  String? _statusNote;

  Future<void> _payViaUpi() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;

    setState(() {
      _processing = true;
      _statusNote = 'Creating payment request...';
    });

    try {
      final repo = ref.read(paymentRepositoryProvider);
      final req = await repo.createUpiPaymentRequest(
        memberId: user.id,
        busId: user.busId,
        amount: AppConfig.busFeeAmountInr,
      );

      setState(() => _statusNote = 'Detecting installed UPI apps...');
      final upiService = ref.read(upiIntentServiceProvider);
      final apps = await upiService.detectInstalledUpiApps();

      if (!mounted) return;
      bool launched = false;
      if (apps.isEmpty) {
        AppToast.showError(context, 'No UPI app found on this device.');
      } else {
        final selected = await _showUpiAppPicker(apps);
        if (selected != null) {
          setState(() => _statusNote = 'Opening ${selected.name}...');
          launched = await upiService.launchUpiApp(
            app: selected,
            upiId: req.upiId,
            payeeName: req.payeeName,
            transactionRef: req.transactionRef,
            amount: req.amount,
            note: req.note,
          );
        }
      }

      if (!launched && mounted) {
        setState(() {
          _statusNote = 'Payment not launched or cancelled.';
        });
      }

      // Always verify with trusted backend; never treat returning to app as proof.
      final verified = await repo.verifyPayment(
        paymentId: req.paymentId,
        transactionRef: req.transactionRef,
      );

      if (verified.status == PaymentStatus.success) {
        await LocalNotificationService.instance.cancelPaymentReminder();
      }

      if (!mounted) return;
      setState(() {
        _lastPayment = verified;
        _processing = false;
        _statusNote = null;
      });
      if (verified.status == PaymentStatus.success) {
        AppToast.showSuccess(context, '₹20 bus fee payment verified!');
      } else {
        AppToast.showInfo(
          context,
          'Payment status: ${verified.status.name.toUpperCase()}',
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.showError(context, 'Payment request failed');
      setState(() {
        _processing = false;
        _statusNote = 'Payment request failed: $e';
      });
    }
  }

  Future<UpiAppOption?> _showUpiAppPicker(List<UpiAppOption> apps) {
    return showModalBottomSheet<UpiAppOption>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Select UPI App',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ...apps.map(
                  (app) => ListTile(
                    leading: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: AppColors.secondary,
                    ),
                    title: Text(
                      app.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () => Navigator.pop(ctx, app),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(title: const Text('Pay Bus Fee')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 40,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'DAILY BUS FEE',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.gold,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '₹${AppConfig.busFeeAmountInr.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        user?.busName ?? user?.busId ?? 'BUS-101',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Direct UPI Intent • Verified via Backend',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _processing ? null : _payViaUpi,
                        icon: _processing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.payment_rounded),
                        label: const Text('PAY ₹20'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            const ClipboardData(
                              text: AppConfig.receivingUpiId,
                            ),
                          );
                          if (context.mounted) {
                            AppToast.showSuccess(
                              context,
                              'UPI ID copied: ${AppConfig.receivingUpiId}',
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text(
                          'Copy UPI ID (${AppConfig.receivingUpiId})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_statusNote != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _statusNote!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
                if (_lastPayment != null) ...[
                  const SizedBox(height: 16),
                  _PaymentResultCard(payment: _lastPayment!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentResultCard extends StatelessWidget {
  const _PaymentResultCard({required this.payment});

  final PaymentModel payment;

  Future<UpiAppOption?> _showUpiAppPicker(
    List<UpiAppOption> apps,
    BuildContext context,
  ) {
    return showModalBottomSheet<UpiAppOption>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Select UPI App',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ...apps.map(
                  (app) => ListTile(
                    leading: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: AppColors.secondary,
                    ),
                    title: Text(
                      app.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () => Navigator.pop(ctx, app),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = switch (payment.status) {
      PaymentStatus.success => AppColors.success,
      PaymentStatus.pending => AppColors.warning,
      PaymentStatus.failed => AppColors.danger,
    };
    return Card(
      child: ListTile(
        leading: Icon(Icons.verified_rounded, color: color, size: 32),
        title: Text(
          'Status: ${payment.status.name.toUpperCase()}',
          style: TextStyle(fontWeight: FontWeight.w700, color: color),
        ),
        subtitle: Text(
          'Ref: ${payment.transactionId}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ),
    );
  }
}
