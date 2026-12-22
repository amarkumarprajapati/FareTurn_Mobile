import 'dart:async';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'data/connect_api.dart';

enum _UpiAttempt { pending, failed }

class RideUpiPayment extends StatefulWidget {
  const RideUpiPayment({
    super.key,
    required this.api,
    required this.ride,
    required this.onRefresh,
    required this.openWeeklyPayments,
  });

  final ConnectApi api;
  final Json ride;
  final Future<void> Function() onRefresh;
  final VoidCallback openWeeklyPayments;

  @override
  State<RideUpiPayment> createState() => _RideUpiPaymentState();
}

class _RideUpiPaymentState extends State<RideUpiPayment> {
  static const _channel = MethodChannel('bus_connect/upi');
  static const _storage = FlutterSecureStorage();
  late final String _path;
  late final String _storageKey;
  _UpiAttempt? _attempt;
  bool _busy = true;
  String? _notice;
  String? _reportedStatus;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String get _status => widget.ride['paymentStatus'] == 'pending'
      ? _reportedStatus ?? 'pending'
      : widget.ride['paymentStatus'] as String;

  @override
  void initState() {
    super.initState();
    final id = widget.ride['id'] as String;
    _path = '/rides/${Uri.encodeComponent(id)}';
    _storageKey = 'ride_upi_${widget.api.profile?['id']}_$id';
    unawaited(_restore());
  }

  Future<void> _restore() => _run(() async {
    final saved = await _storage.read(key: _storageKey);
    _attempt = _UpiAttempt.values.asNameMap()[saved];
  });

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await action();
    } on ConnectError catch (error) {
      if (mounted) setState(() => _notice = error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _notice = error.message ?? 'Payment is unavailable.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Could not update payment. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }


  Future<void> _showQr() => _run(() async {
    final current = await widget.api.get(_path);
    if (!mounted) return;
    final url = current['upiUrl'] as String?;
    if (current['paymentStatus'] != 'pending' || url == null) {
      await widget.onRefresh();
      return;
    }
    final amount = (current['farePaise'] as int) / 100;
    final payee = (current['payer'] as Json?)?['name'] as String?;
    await showDialog<void>(
      context: context,
      builder: (_) => _RideUpiQr(
        url: url,
        amount: amount.toStringAsFixed(2),
        payee: payee,
        canSave: _isAndroid,
      ),
    );
  });

  Future<void> _report() => _run(() async {
    final result = await widget.api.request(
      'POST',
      '$_path/payments',
      data: {},
    );
    if (!mounted) return;
    setState(() => _reportedStatus = result['status'] as String?);
    await widget.onRefresh();
  });

  Future<void> _clearAttempt() async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Check your UPI app'),
        content: const Text(
          'Check your transaction history before trying again. '
          'If there is a debit or a pending payment, wait for it to settle.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('No payment made'),
          ),
        ],
      ),
    );
    if (mounted && clear == true && !_busy && _status == 'pending') {
      await _run(() async {
        await _storage.delete(key: _storageKey);
        if (mounted) setState(() => _attempt = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final readyToPay = widget.ride['upiUrl'] != null;
    final pendingAttempt = _attempt == _UpiAttempt.pending;
    final failed = _attempt == _UpiAttempt.failed && _status == 'pending';
    final (label, detail, icon) = switch (_status) {
      'confirmed' => (
        'Paid',
        'Your payment was confirmed.',
        Icons.check_circle_outline,
      ),
      'reported' => (
        'Pending confirmation',
        'The ride payer will confirm they received your payment.',
        Icons.schedule,
      ),
      'checkout' => (
        'Pending checkout',
        'Open weekly payments to check or resume checkout.',
        Icons.schedule,
      ),
      _ when pendingAttempt => (
        'Payment pending',
        'Check your UPI app. If the transfer succeeded, tap Mark as paid.',
        Icons.schedule,
      ),
      _ when failed => (
        'Payment failed',
        'Your UPI app reported a failure. Check your transaction history before retrying.',
        Icons.error_outline,
      ),
      _ => (
        'Payment due',
        readyToPay
            ? 'Scan the UPI QR to pay today’s fare.'
            : 'The ride payer needs to finish payment setup.',
        Icons.account_balance_wallet_outlined,
      ),
    };
    final amount = (widget.ride['farePaise'] as int) / 100;
    final payee = (widget.ride['payer'] as Json?)?['name'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF18243B),
              borderRadius: BorderRadius.circular(32),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: failed ? colors.error : const Color(0xFFFFD464)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: Color(0xFFF0F4FC),
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            text: '₹${amount.toStringAsFixed(0)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
            children: [
              if (payee != null)
                TextSpan(
                  text: '  to $payee',
                  style: const TextStyle(
                    color: Color(0xFFDBE5F8),
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(detail, style: const TextStyle(color: Color(0xFFB8C6DE))),
        const SizedBox(height: 12),
        if (_notice != null)
          Text(_notice!, style: TextStyle(color: colors.error)),
        if (_status == 'pending' && readyToPay && !pendingAttempt)
          FilledButton.icon(
            onPressed: _busy ? null : _showQr,
            icon: const Icon(Icons.qr_code_2),
            label: const Text('Show UPI QR'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
            ),
          ),
        if (_status == 'pending' && readyToPay && !pendingAttempt)
          const SizedBox(height: 8),
        if (_status == 'pending' && (readyToPay || _attempt != null))
          OutlinedButton(
            onPressed: _busy ? null : _report,
            child: const Text('Mark as paid'),
          ),
        if (_status == 'pending' && pendingAttempt)
          TextButton(
            onPressed: _busy ? null : _clearAttempt,
            child: const Text('I didn’t pay'),
          ),
        if (_status == 'checkout' || (_status == 'pending' && !pendingAttempt))
          TextButton(
            onPressed: _busy ? null : widget.openWeeklyPayments,
            child: const Text('Weekly payments'),
          ),
        if (_status == 'reported' || (_status == 'pending' && pendingAttempt))
          TextButton.icon(
            onPressed: _busy ? null : () => _run(widget.onRefresh),
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh status'),
          ),
      ],
    );
  }
}

class _RideUpiQr extends StatefulWidget {
  const _RideUpiQr({
    required this.url,
    required this.amount,
    required this.payee,
    required this.canSave,
  });

  final String url;
  final String amount;
  final String? payee;
  final bool canSave;

  @override
  State<_RideUpiQr> createState() => _RideUpiQrState();
}

class _RideUpiQrState extends State<_RideUpiQr> {
  final _image = GlobalKey();
  bool _saving = false;
  String? _message;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final boundary =
          _image.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      try {
        final png = await image.toByteData(format: ImageByteFormat.png);
        if (png == null) throw StateError('QR image could not be encoded.');
        await _RideUpiPaymentState._channel.invokeMethod<void>('saveQr', {
          'png': png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
        });
      } finally {
        image.dispose();
      }
      if (mounted) setState(() => _message = 'Saved to your gallery.');
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Could not save the QR. You can take a screenshot instead.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('UPI payment QR'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.payee == null
              ? '₹${widget.amount}'
              : '₹${widget.amount} to ${widget.payee}',
        ),
        const SizedBox(height: 12),
        RepaintBoundary(
          key: _image,
          child: SizedBox.square(
            dimension: 224,
            child: QrImageView(
              data: widget.url,
              padding: const EdgeInsets.all(24),
              backgroundColor: Colors.white,
              semanticsLabel: 'UPI payment QR code',
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Scan with another phone or open the saved image in your UPI app. After paying, return to FareTurn and tap Mark as paid.',
        ),
        if (_message != null) ...[const SizedBox(height: 8), Text(_message!)],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      if (widget.canSave)
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save QR'),
        ),
    ],
  );
}
