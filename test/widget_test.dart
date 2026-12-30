import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickee_app/data/models/price_model.dart';
import 'package:quickee_app/data/repositories/price_repository.dart';
import 'package:quickee_app/presentation/bloc/price_bloc.dart';
import 'package:quickee_app/presentation/bloc/price_event.dart';
import 'package:quickee_app/presentation/screens/product_page.dart';
import 'package:quickee_app/presentation/widgets/chart_widget.dart';
import 'package:quickee_app/presentation/widgets/hold_button.dart';

class FakePriceRepository extends PriceRepository {
  final controller = StreamController<PriceModel>();

  @override
  Stream<PriceModel> getPriceStream() => controller.stream;
}

void main() {
  group('PriceBloc', () {
    late FakePriceRepository repository;
    late PriceBloc bloc;

    setUp(() {
      repository = FakePriceRepository();
      bloc = PriceBloc(repository);
    });

    tearDown(() async {
      await bloc.close();
      // Not awaited: without a listener this future never completes.
      unawaited(repository.controller.close());
    });

    test('loads 100 chart points', () async {
      final loaded = bloc.stream.firstWhere((s) => !s.isLoading);
      bloc.add(LoadInitialData());

      expect((await loaded).chartData, hasLength(100));
    });

    test('applies price updates and keeps the newest 100 points', () async {
      final last = bloc.stream.firstWhere((s) => s.price == 105);
      bloc.add(StartPriceStream());
      for (var i = 1; i <= 105; i++) {
        repository.controller.add(
          PriceModel(price: i.toDouble(), inventory: 200 - i),
        );
      }

      final state = await last;
      expect(state.inventory, 95);
      expect(state.chartData, hasLength(100));
      expect(state.chartData.first, 6);
      expect(state.chartData.last, 105);
    });
  });

  testWidgets('product page shows a spinner, then price, stock and chart',
      (tester) async {
    final repository = FakePriceRepository();
    // Created in real async time so its event handlers also run there.
    final bloc = (await tester.runAsync(() async => PriceBloc(repository)))!;

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(value: bloc, child: const ProductPage()),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(ChartWidget), findsNothing);

    // Parsing runs in a real isolate, so it needs real async time.
    await tester.runAsync(() async {
      final loaded = bloc.stream.firstWhere((s) => !s.isLoading);
      bloc.add(LoadInitialData());
      await loaded;

      final updated = bloc.stream.firstWhere((s) => s.price == 1234);
      bloc.add(StartPriceStream());
      repository.controller.add(const PriceModel(price: 1234, inventory: 42));
      await updated;
    });
    await tester.pump();

    expect(find.text('₹1234.00'), findsOneWidget);
    expect(find.text('42 left in stock'), findsOneWidget);
    expect(find.byType(ChartWidget), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await bloc.close();
      unawaited(repository.controller.close());
    });
  });

  group('HoldToSecureButton', () {
    Future<TestGesture> startHold(WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: HoldToSecureButton())),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Hold to Secure')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Holding...'), findsOneWidget);
      return gesture;
    }

    testWidgets('resets when released early', (tester) async {
      final gesture = await startHold(tester);
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Hold to Secure'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);
    });

    testWidgets('shows success after a full hold', (tester) async {
      final gesture = await startHold(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      await gesture.up();
    });

    testWidgets('can be removed while loading', (tester) async {
      final gesture = await startHold(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));

      expect(tester.takeException(), isNull);
      await gesture.up();
    });
  });
}
