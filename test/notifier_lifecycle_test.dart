
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widget_state_notifier/widget_state_notifier.dart';

/// 5.5.0: sends after dispose, errors, the read-only view and requests.
void main() {
  group('after dispose', () {
    test('every send is dropped, nothing throws', () {
      final n = WidgetStateNotifier<int>(currentValue: 1)..dispose();
      expect(n.canSendState, isFalse);
      n.sendNewState(2);
      n.sendChangedState(3);
      n.sendForUpdate();
      n.sendStateWithControl(WidgetStateControl.data, state: 4);
      n.sendUpdatedControl(WidgetStateControl.loading);
      n.sendError(StateError('late'));
      expect(n.currentValue, isNull);
      expect(n.currentStateControl, WidgetStateControl.initial);
      expect(n.error, isNull);
    });

    testWidgets('a consumer of a disposed notifier keeps its last frame',
        (tester) async {
      final n = WidgetStateNotifier<int>(currentValue: 1);
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: WidgetStateConsumer<int>(
            widgetStateNotifier: n, widgetStateBuilder: (_, v) => Text('v$v')),
      ));
      n.dispose();
      n.sendNewState(9);
      await tester.pumpAndSettle();
      expect(find.text('v1'), findsOneWidget);
    });
  });

  group('sendError', () {
    test('keeps the value, records the error, the next control clears it',
        () async {
      final n = WidgetStateNotifier<int>(currentValue: 5);
      final events = <int?>[];
      n.stream.listen(events.add);
      final st = StackTrace.current;
      n.sendError(ArgumentError('bad'), st);
      expect(n.currentStateControl, WidgetStateControl.error);
      expect(n.currentValue, 5);
      expect(n.error, isA<ArgumentError>());
      expect(n.stackTrace, st);

      n.sendUpdatedControl(WidgetStateControl.loading);
      expect(n.error, isNull);
      expect(n.stackTrace, isNull);
      await Future<void>.delayed(Duration.zero);
      expect(events, [5, 5]);
    });

    test('sendStateWithControl(error) keeps a recorded error; data clears it',
        () {
      final n = WidgetStateNotifier<int>();
      n.sendError('x');
      n.sendStateWithControl(WidgetStateControl.error, state: 1);
      expect(n.error, 'x');
      n.sendStateWithControl(WidgetStateControl.data, state: 2);
      expect(n.error, isNull);
    });

    testWidgets('a control builder sees the error state', (tester) async {
      final n = WidgetStateNotifier<int>(currentValue: 1);
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: WidgetStateConsumer<int>(
          widgetStateNotifier: n,
          widgetControlStateBuilder: (_, v, c) => Text(
              c == WidgetStateControl.error ? 'failed: ${n.error}' : 'v$v'),
        ),
      ));
      n.sendError('offline');
      // A stream delivers in a microtask; pumpAndSettle runs the frame it schedules.
      await tester.pumpAndSettle();
      expect(find.text('failed: offline'), findsOneWidget);
    });
  });

  group('read-only view', () {
    late WidgetStateNotifier<int> source;
    late WidgetStateNotifier<int> view;
    setUp(() {
      source = WidgetStateNotifier<int>(currentValue: 7);
      view = source.restrictedWidgetStateNotifier();
    });

    test('blocks every write', () {
      expect(() => view.sendNewState(1),
          throwsA(isA<RestrictedWidgetStateException>()));
      expect(() => view.sendForUpdate(),
          throwsA(isA<RestrictedWidgetStateException>()));
      expect(() => view.sendStateWithControl(WidgetStateControl.data, state: 1),
          throwsA(isA<RestrictedWidgetStateException>()));
      expect(() => view.sendChangedState(1),
          throwsA(isA<RestrictedWidgetStateException>()));
      expect(() => view.sendError('x'),
          throwsA(isA<RestrictedWidgetStateException>()));
      expect(() => view.free(), throwsA(isA<RestrictedWidgetStateException>()));
      expect(source.currentValue, 7);
    });

    test('reads follow the source, including error and disposal', () async {
      final seen = <int?>[];
      view.stream.listen(seen.add);
      source.sendError('boom');
      expect(view.error, 'boom');
      expect(view.currentStateControl, WidgetStateControl.error);
      source.sendStateWithControl(WidgetStateControl.data, state: 8);
      expect(view.currentValue, 8);
      await Future<void>.delayed(Duration.zero);
      expect(seen, [7, 8]);
      source.dispose();
      expect(view.canSendState, isFalse);
    });

    test('sendUpdatedControl stays allowed (as documented)', () {
      view.sendUpdatedControl(WidgetStateControl.loading);
      expect(source.currentStateControl, WidgetStateControl.loading);
    });
  });

  group('addController', () {
    test('a second controller is refused until the first is removed', () {
      final n = WidgetStateNotifier<int>();
      final a = ChangeNotifier();
      final b = ChangeNotifier();
      expect(n.addController(a, (_) {}), isTrue);
      expect(n.addController(b, (_) {}), isFalse);
      expect(n.removeController(), isTrue);
      expect(n.addController(b, (_) {}), isTrue);
    });
  });

  group('WidgetStateRequest', () {
    test('remove closes the old listener; a new one replaces it', () async {
      final req = WidgetStateRequest<String, int>();
      var calls = 0;
      req.addRequestListener('a', (_) => calls += 1);
      req.removeRequestListener('a');
      req.addRequestListener('a', (_) => calls += 100);
      req.sendRequest('a', data: 1);
      await Future<void>.delayed(Duration.zero);
      expect(calls, 100);
    });

    test('a duplicate listener is not added', () async {
      final req = WidgetStateRequest<String, int>();
      var first = 0, second = 0;
      req.addRequestListener('a', (_) => first++);
      req.addRequestListener('a', (_) => second++);
      req.sendRequest('a');
      await Future<void>.delayed(Duration.zero);
      expect([first, second], [1, 0]);
    });

    test('dispose stops everything and is safe twice', () async {
      final req = WidgetStateRequest<String, int>();
      var calls = 0;
      req.addRequestListener('a', (_) => calls++);
      req.dispose();
      req.dispose();
      expect(req.isDisposed, isTrue);
      req.sendRequest('a');
      req.addRequestListener('b', (_) => calls++);
      req.sendRequest('b');
      await Future<void>.delayed(Duration.zero);
      expect(calls, 0);
    });
  });

  test('debug warnings print, they do not throw', () {
    final printed = <String?>[];
    final old = debugPrint;
    debugPrint = (m, {wrapWidth}) => printed.add(m);
    try {
      final n = WidgetStateNotifier<int>()..dispose();
      n.sendNewState(1);
    } finally {
      debugPrint = old;
    }
    expect(printed.single, contains('after dispose()'));
  });
}
