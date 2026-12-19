import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bus_connect/app/app.dart';
import 'package:bus_connect/core/location/distance_calculator.dart';
import 'package:bus_connect/core/utils/validators.dart';
import 'package:bus_connect/features/ride/data/connect_api.dart';
import 'package:bus_connect/features/ride/support_screen.dart';

void main() {
  test('DistanceCalculator computes Haversine distance accurately', () {
    final meters = DistanceCalculator.haversineMeters(
      lat1: 12.9716,
      lon1: 77.5946,
      lat2: 12.97164,
      lon2: 77.59464,
    );
    expect(meters, greaterThan(4.0));
    expect(meters, lessThan(10.0));
  });

  test('shared account password validation uses the API byte limit', () {
    expect(Validators.accountPassword('pass1234'), isNull);
    expect(Validators.accountPassword('short12'), isNotNull);
    expect(Validators.accountPassword('é' * 36), isNull);
    expect(Validators.accountPassword('é' * 37), isNotNull);
  });

  testWidgets('Opening leads to the shared login and account creation link', (
    WidgetTester tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: BusConnectApp()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpAndSettle();

    expect(find.text('Login'), findsWidgets);
    expect(find.text('Create an account'), findsOneWidget);
  });

  testWidgets('Feedback shows a sending state and then its saved reference', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(600, 1050));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final reply = Completer<void>();
    final client = Dio(BaseOptions(baseUrl: 'https://example.test/v1'));
    client.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) async {
          expect(request.path, '/feedback');
          expect(request.data['source'], 'app');
          expect(request.data['category'], 'payments');
          await reply.future;
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 201,
              data: <String, dynamic>{'id': 'test-reference'},
            ),
          );
        },
      ),
    );
    final api = ConnectApi(client: client);
    addTearDown(api.dispose);
    await tester.pumpWidget(MaterialApp(home: SupportScreen(api: api)));
    await tester.tap(find.text('Topic'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Payments').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Please improve payment status.',
    );
    await tester.tap(find.text('Send feedback').last);
    await tester.pump();
    expect(find.text('Sending…'), findsOneWidget);
    reply.complete();
    await tester.pumpAndSettle();
    expect(
      find.text('Feedback sent. Reference test-reference'),
      findsOneWidget,
    );
  });
}
