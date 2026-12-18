import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widget_state_notifier/widget_state_notifier.dart';

/// The pattern the README teaches: the view model owns notifiers, returns results, never sees a
/// BuildContext; the repository is injected so a test can fake it.
abstract class CounterRepository {
  Future<int> load();
}

class FakeRepository implements CounterRepository {
  FakeRepository(this.result);
  final Object result;
  @override
  Future<int> load() async {
    if (result is int) return result as int;
    throw result;
  }
}

class CounterViewModel with WidgetStateViewModel {
  CounterViewModel(this._repository);
  final CounterRepository _repository;

  late final WidgetStateNotifier<int> _count = notifier<int>(initial: 0);
  late final WidgetStateNotifier<int> count =
      _count.restrictedWidgetStateNotifier();

  late final WidgetStateNotifier<String> label =
      notifier<String>(initial: 'idle', control: WidgetStateControl.custom);

  Future<bool> refresh() async {
    _count.sendUpdatedControl(WidgetStateControl.loading);
    try {
      _count.sendStateWithControl(WidgetStateControl.data,
          state: await _repository.load());
      return true;
    } catch (e, st) {
      _count.sendError(e, st);
      return false;
    }
  }

  void dispose() => disposeNotifiers();
}

void main() {
  test('notifier() starts at its initial value and control', () {
    final vm = CounterViewModel(FakeRepository(1));
    expect(vm.count.currentValue, 0);
    expect(vm.label.currentValue, 'idle');
    expect(vm.label.currentStateControl, WidgetStateControl.custom);
  });

  test('a success moves loading -> data', () async {
    final vm = CounterViewModel(FakeRepository(42));
    final controls = <WidgetStateControl>[];
    vm.count.stream.listen((_) => controls.add(vm.count.currentStateControl));
    expect(await vm.refresh(), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(vm.count.currentValue, 42);
    expect(vm.count.currentStateControl, WidgetStateControl.data);
    expect(controls.length, 2);
  });

  test('a failure keeps the value and records the error', () async {
    final vm = CounterViewModel(FakeRepository(StateError('offline')));
    expect(await vm.refresh(), isFalse);
    expect(vm.count.currentStateControl, WidgetStateControl.error);
    expect(vm.count.currentValue, 0);
    expect(vm.count.error, isA<StateError>());
  });

  test('disposeNotifiers ends every owned notifier, safe twice', () async {
    final vm = CounterViewModel(FakeRepository(1));
    vm.label; // touch the lazy fields so both exist
    vm.count;
    vm.dispose();
    vm.dispose();
    expect(vm.isDisposed, isTrue);
    expect(vm.count.canSendState, isFalse);
    expect(vm.label.canSendState, isFalse);
    // A reply that lands after the screen has gone is dropped, not a crash.
    expect(await vm.refresh(), isTrue);
  });

  testWidgets('a view reads the view model through consumers', (tester) async {
    final vm = CounterViewModel(FakeRepository(3));
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: WidgetStateConsumer<int>(
        widgetStateNotifier: vm.count,
        widgetControlStateBuilder: (_, v, c) =>
            Text(c == WidgetStateControl.loading ? 'loading' : 'count $v'),
      ),
    ));
    expect(find.text('count 0'), findsOneWidget);
    await tester.runAsync(vm.refresh);
    await tester.pumpAndSettle();
    expect(find.text('count 3'), findsOneWidget);
    vm.dispose();
  });
}
