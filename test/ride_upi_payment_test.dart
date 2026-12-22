import 'package:bus_connect/features/ride/data/connect_api.dart';
import 'package:bus_connect/features/ride/ride_preview_screen.dart';
import 'package:bus_connect/features/ride/ride_upi_payment.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  const channel = MethodChannel('bus_connect/upi');
  const url = 'upi://pay?pa=volunteer%40bank&am=20.00&cu=INR&tr=ride-ref';
  final ride = <String, dynamic>{
    'id': 'ride-id',
    'paymentStatus': 'pending',
    'farePaise': 2000,
    'upiUrl': url,
    'payer': {'name': 'Volunteer', 'upiId': 'volunteer@bank'},
  };

  testWidgets('The ride payer can upload a UPI QR from Today', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 600);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 34);
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'importQr');
      return 'upi://pay?pa=volunteer%40bank&am=1.00';
    });
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
    });

    const group = {'id': 'group-id', 'name': 'Bus group'};
    final payerRide = <String, dynamic>{
      'id': 'ride-id',
      'date': '2026-12-22',
      'payer': {'name': 'Amar1'},
      'checkedIn': true,
      'totals': {'reimbursementDuePaise': 2000, 'collectedPaise': 0},
      'roster': [
        {'id': 'payer', 'name': 'Amar1'},
        {'id': 'rider', 'name': 'Rider', 'paymentStatus': 'pending'},
      ],
    };
    var saved = false;
    final client = Dio();
    client.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          final data = switch ((request.method, request.path)) {
            ('GET', '/groups') => {'groups': [group]},
            ('GET', '/groups/group-id') => group,
            ('GET', '/groups/group-id/rides/today') => payerRide,
            ('GET', '/notifications') => {'notifications': []},
            ('PUT', '/rides/ride-id/payer/upi') => {
              ...payerRide,
              'payer': {'name': 'Amar1', 'upiId': 'volunteer@bank'},
            },
            _ => throw StateError('Unexpected request ${request.path}'),
          };
          if (request.method == 'PUT') {
            expect(request.data, {'upiId': 'volunteer@bank'});
            saved = true;
          }
          handler.resolve(
            Response(requestOptions: request, statusCode: 200, data: data),
          );
        },
      ),
    );
    final api = ConnectApi(client: client)
      ..profile = {'id': 'payer', 'name': 'Amar1'};
    addTearDown(api.dispose);
    await tester.pumpWidget(MaterialApp(home: RidePreviewScreen(api: api)));
    await tester.pumpAndSettle();
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
    final signOutPosition = tester.getBottomLeft(find.text('Sign out')).dy;
    expect(signOutPosition, lessThan(566));
    final menu = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(ListView),
    );
    await tester.drag(menu, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.text('Sign out')).dy, signOutPosition);
    await tester.drag(menu, const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close menu'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Upload QR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Confirm payment QR'), findsOneWidget);
    expect(find.text('volunteer@bank'), findsOneWidget);
    expect(saved, isFalse);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(saved, isTrue);
    expect(find.text('Your UPI QR is ready for riders.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final previous in [null, 'failed', 'pending']) {
    testWidgets('Rider uses the QR with previous attempt $previous', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      FlutterSecureStorage.setMockInitialValues({
        if (previous != null) 'ride_upi_rider-id_ride-id': previous,
      });
      final client = Dio();
      client.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            final reporting = request.method == 'POST';
            expect(
              request.path,
              reporting ? '/rides/ride-id/payments' : '/rides/ride-id',
            );
            if (reporting) expect(request.data, isEmpty);
            handler.resolve(
              Response(
                requestOptions: request,
                data: reporting ? {'status': 'reported'} : ride,
                statusCode: reporting ? 201 : 200,
              ),
            );
          },
        ),
      );
      final api = ConnectApi(client: client)..profile = {'id': 'rider-id'};
      addTearDown(api.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RideUpiPayment(
              api: api,
              ride: ride,
              onRefresh: () async {},
              openWeeklyPayments: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Pay now'), findsNothing);
      expect(find.textContaining('Retry'), findsNothing);
      if (previous == 'pending') {
        expect(find.text('Payment pending'), findsOneWidget);
        expect(find.text('Show UPI QR'), findsNothing);
        await tester.tap(find.text('I didn’t pay'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('No payment made'));
        await tester.pumpAndSettle();
      }
      final qrButton = find.widgetWithText(FilledButton, 'Show UPI QR');
      final reportButton = find.widgetWithText(OutlinedButton, 'Mark as paid');
      expect(
        tester.getTopLeft(reportButton).dy - tester.getBottomLeft(qrButton).dy,
        greaterThanOrEqualTo(8),
      );
      await tester.tap(find.text('Show UPI QR'));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('₹20.00 to Volunteer'), findsOneWidget);
      expect(find.text('Save QR'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark as paid'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Pending confirmation'), findsOneWidget);
      expect(find.text('Paid'), findsNothing);
    });
  }
}
