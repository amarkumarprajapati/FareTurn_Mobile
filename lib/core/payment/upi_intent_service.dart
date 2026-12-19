import 'package:url_launcher/url_launcher.dart';

class UpiAppOption {
  const UpiAppOption({
    required this.name,
    required this.scheme,
    required this.host,
    required this.path,
  });

  final String name;
  final String scheme;
  final String host;
  final String path;
}

/// Detects installed UPI apps and launches direct UPI payment intents
/// without any third-party payment gateway.
class UpiIntentService {
  static const List<UpiAppOption> _knownApps = [
    UpiAppOption(name: 'Google Pay', scheme: 'tez', host: 'upi', path: '/pay'),
    UpiAppOption(name: 'PhonePe', scheme: 'phonepe', host: 'pay', path: ''),
    UpiAppOption(name: 'Paytm', scheme: 'paytmmp', host: 'pay', path: ''),
    UpiAppOption(name: 'BHIM UPI', scheme: 'bhim', host: 'upi', path: '/pay'),
  ];

  /// Detects which UPI apps are installed on the device.
  Future<List<UpiAppOption>> detectInstalledUpiApps() async {
    final installed = <UpiAppOption>[];
    for (final app in _knownApps) {
      final probe = Uri(scheme: app.scheme, host: app.host, path: app.path);
      try {
        if (await canLaunchUrl(probe)) {
          installed.add(app);
        }
      } catch (_) {}
    }

    // Always include generic UPI chooser so Android's system UPI sheet can
    // handle any installed UPI app even if individual probes return false.
    if (installed.isEmpty) {
      installed.add(
        const UpiAppOption(
          name: 'Default UPI App',
          scheme: 'upi',
          host: 'pay',
          path: '',
        ),
      );
    }

    return installed;
  }

  /// Launches the selected UPI app with pre-filled â‚¹20 payment details.
  Future<bool> launchUpiApp({
    required UpiAppOption app,
    required String upiId,
    required String payeeName,
    required String transactionRef,
    required double amount,
    required String note,
  }) async {
    final uri = Uri(
      scheme: app.scheme,
      host: app.host,
      path: app.path.isEmpty ? null : app.path,
      queryParameters: {
        'pa': upiId,
        'pn': payeeName,
        'am': amount.toStringAsFixed(2),
        'cu': 'INR',
        'tn': note,
        if (transactionRef.isNotEmpty) 'tr': transactionRef,
      },
    );

    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<bool> launchUpiIntent({
    required String upiId,
    required String payeeName,
    required String transactionRef,
    required double amount,
    required String note,
  }) {
    return launchUpiApp(
      app: const UpiAppOption(
        name: 'Default UPI App',
        scheme: 'upi',
        host: 'pay',
        path: '',
      ),
      upiId: upiId,
      payeeName: payeeName,
      transactionRef: transactionRef,
      amount: amount,
      note: note,
    );
  }
}
