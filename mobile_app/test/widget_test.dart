import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dropjet_app/main.dart';
import 'package:dropjet_app/models/delivery_models.dart';
import 'package:dropjet_app/services/api_client.dart';

void main() {
  group('DropJetApiClient local pricing fallback', () {
    test('returns all 4 tiers for 5 kg and filters out bike at 50 kg', () {
      final lightRequest = QuoteRequest(
        pickup: PresetLocations.all[0],
        dropoff: PresetLocations.all[1],
        weightKg: 5,
      );
      final lightResult = DropJetApiClient.calculateLocalQuotes(lightRequest);
      expect(lightResult.isOfflineFallback, isTrue);
      expect(lightResult.quotes.length, 4);

      final heavyRequest = QuoteRequest(
        pickup: PresetLocations.all[0],
        dropoff: PresetLocations.all[1],
        weightKg: 50,
      );
      final heavyResult = DropJetApiClient.calculateLocalQuotes(heavyRequest);
      expect(heavyResult.quotes.length, 3);
      expect(
        heavyResult.quotes.any((q) => q.tier == VehicleTier.bike),
        isFalse,
      );
    });

    test('computes itemized breakdown and exposes saved hubs', () {
      expect(PresetLocations.saved.length, 3);
      expect(PresetLocations.currentGps.tag, 'GPS');

      final request = QuoteRequest(
        pickup: PresetLocations.all[0],
        dropoff: PresetLocations.all[1],
        weightKg: 5,
        isFragile: true,
      );
      final result = DropJetApiClient.calculateLocalQuotes(request);
      final bikeQuote = result.quotes.firstWhere(
        (q) => q.tier == VehicleTier.bike,
      );

      expect(bikeQuote.breakdown.baseFare, 40.0);
      expect(bikeQuote.breakdown.fragileHandlingFee, 20.0);
      expect(bikeQuote.breakdown.platformFee, greaterThan(0));
      expect(bikeQuote.breakdown.gst, greaterThan(0));
      expect(bikeQuote.total, bikeQuote.breakdown.total);
    });
  });

  group('DropJet upgraded Customer App flow', () {
    testWidgets(
        'navigates Home -> Quote (promo & payment) -> Tracking (POD & rating)',
        (tester) async {
      tester.view.physicalSize = const Size(412, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = DropJetApiClient(offlineOnly: true);
      await tester.pumpWidget(DropJetApp(apiClient: client));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('DropJet'), findsOneWidget);
      expect(find.text('4 drivers nearby'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Warehouse'), findsOneWidget);
      expect(find.text('Add Stop'), findsOneWidget);

      final quotesCta = find.text('See Vehicles & Prices');
      await tester.scrollUntilVisible(
        quotesCta,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(quotesCta, findsOneWidget);

      await tester.tap(quotesCta);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Select Vehicle'), findsOneWidget);
      expect(find.text('1.0x Normal'), findsOneWidget);
      expect(find.text('2-Wheeler'), findsOneWidget);
      expect(find.text('UPI'), findsOneWidget);

      // Apply DROPJET20 promo code
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'DROPJET20');
      await tester.ensureVisible(find.text('Apply'));
      await tester.tap(find.text('Apply'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Applied'), findsOneWidget);

      await tester.ensureVisible(find.textContaining('Book DropJet'));
      await tester.tap(find.textContaining('Book DropJet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('PICKUP OTP'), findsOneWidget);
      expect(find.text('DELIVERY OTP'), findsOneWidget);
      expect(find.text('Call Driver'), findsOneWidget);
      expect(find.text('Share Live Link'), findsOneWidget);

      final simBtn = find.text('Simulate Next Step');
      await tester.scrollUntilVisible(
        simBtn,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(simBtn, findsOneWidget);

      // Advance simulated order from DRIVER_ASSIGNED -> DELIVERED (4 steps)
      await tester.drag(
        find.byType(Scrollable).last,
        const Offset(0, -250),
      );
      await tester.pump(const Duration(milliseconds: 100));

      for (var i = 0; i < 4; i++) {
        final btn = find.text('Simulate Next Step');
        await tester.tap(btn);
        await tester.pump(const Duration(milliseconds: 100));
      }

      final podFinder = find.text('Photo Proof of Delivery (POD)');
      if (podFinder.evaluate().isEmpty) {
        await tester.drag(
          find.byType(Scrollable).last,
          const Offset(0, 300),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(podFinder, findsOneWidget);
      expect(find.text('Rate your DropJet Partner'), findsOneWidget);
    });

    testWidgets('switches between Customer, Driver, and Admin tabs',
        (tester) async {
      final client = DropJetApiClient(offlineOnly: true);
      await tester.pumpWidget(DropJetApp(apiClient: client));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Customer'), findsOneWidget);
      expect(find.text('Driver'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);

      // Switch to Driver tab
      await tester.tap(find.text('Driver'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('DropJet Partner'), findsOneWidget);
      expect(find.text('Accepting Deliveries'), findsOneWidget);
      expect(find.text('Accept Demo Job'), findsOneWidget);

      await tester.tap(find.text('Accept Demo Job'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Arrived at Pickup'), findsOneWidget);

      // Switch to Admin tab
      await tester.tap(find.text('Admin'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Admin & Fleet'), findsOneWidget);
      expect(find.text('Total Orders'), findsOneWidget);
      expect(find.text('Live Fleet Roster'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
    });
  });
}
