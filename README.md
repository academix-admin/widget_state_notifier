# widget_state_notifier

State for Flutter with MVVM: a notifier holds a value plus a **control** (initial, loading, data,
error, and so on), widgets rebuild from it, and a view model owns the notifiers. No code
generation, no `BuildContext` in view models, and no dependency other than Flutter.

```yaml
dependencies:
  widget_state_notifier: ^5.5.0
```

```dart
import 'package:widget_state_notifier/widget_state_notifier.dart';
```

Writing code with an AI assistant? Point it at [`llms.txt`](llms.txt): the whole API and its rules
in one page.

## The pieces

| Piece | What it is |
|---|---|
| `WidgetStateNotifier<T>` | A value of type `T?` and a `WidgetStateControl`, broadcast on every send |
| `WidgetStateControl` | Where the value stands: `initial`, `loading`, `data`, `error`, `start`, `end`, `pause`, `resume`, `stop`, `lag`, `over`, `custom`, or your own with `WidgetStateControl.customState('name')` |
| `WidgetStateConsumer<T>` | Rebuilds from one notifier |
| `MultiWidgetStateConsumer` | Rebuilds when any of several notifiers sends |
| `restrictedWidgetStateNotifier()` | A read-only view of a notifier, to hand to views |
| `WidgetStateViewModel` | A mixin for view models: owns notifiers, disposes them together |
| `WidgetStateRequest<R, D>` | One-off requests keyed by `R` (a screen asking its owner to do something) |
| `WidgetStateDependency` | A type-keyed service registry (`register`, `get`, `replace`, `unregister`) |
| `WidgetStateProvider<T>`, `WidgetDependencyProvider` | Put a notifier or the registry in the widget tree |

## MVVM in four files

**1. The repository** does I/O only, behind an interface a test can fake.

```dart
abstract class ProfileRepository {
  Future<Profile> load(String id);
}
```

**2. The view model** owns state, never takes a `BuildContext`, and returns results instead of
showing dialogs or navigating.

```dart
class ProfileViewModel with WidgetStateViewModel {
  ProfileViewModel(this._repository);
  final ProfileRepository _repository;

  late final WidgetStateNotifier<Profile> _profile = notifier<Profile>();

  /// Views read this; only the view model writes.
  late final WidgetStateNotifier<Profile> profile =
      _profile.restrictedWidgetStateNotifier();

  Future<bool> open(String id) async {
    _profile.sendUpdatedControl(WidgetStateControl.loading);
    try {
      _profile.sendStateWithControl(WidgetStateControl.data,
          state: await _repository.load(id));
      return true;
    } catch (e, st) {
      _profile.sendError(e, st); // keeps the old value, records what failed
      return false;
    }
  }

  void dispose() => disposeNotifiers();
}
```

**3. The view** draws the state and acts on results.

```dart
WidgetStateConsumer<Profile>(
  widgetStateNotifier: viewModel.profile,
  widgetControlStateBuilder: (context, profile, control) {
    if (control == WidgetStateControl.loading) return const CircularProgressIndicator();
    if (control == WidgetStateControl.error) {
      return Text('Could not load: ${viewModel.profile.error}');
    }
    return Text(profile?.name ?? '');
  },
);

// Results, not side effects, come back from the view model:
final ok = await viewModel.open(id);
if (!ok && context.mounted) showSnackBar(context);
```

**4. The test** fakes the repository; no widgets needed.

```dart
test('a failure keeps the value and records the error', () async {
  final vm = ProfileViewModel(FakeRepository(error: StateError('offline')));
  expect(await vm.open('1'), isFalse);
  expect(vm.profile.currentStateControl, WidgetStateControl.error);
  expect(vm.profile.error, isA<StateError>());
});
```

[`example/main.dart`](example/main.dart) is this pattern as a running app, and
[`test/view_model_test.dart`](test/view_model_test.dart) its tests.

## WidgetStateNotifier

```dart
final count = WidgetStateNotifier<int>(currentValue: 0);
```

| Member | Does |
|---|---|
| `currentValue`, `currentStateControl` | The current value and control |
| `sendNewState(v)` | Sets the value and broadcasts, even if unchanged |
| `sendChangedState(v)` | Sets and broadcasts only if `v != currentValue` |
| `sendStateWithControl(control, state: v)` | Sets value and control together, broadcasts |
| `sendUpdatedControl(control)` | Sets the control, keeps the value, broadcasts |
| `sendForUpdate()` | Broadcasts the current value again |
| `sendError(error, [stackTrace])` | Control `error`, keeps the value, records `error` and `stackTrace` (cleared by the next non-error control) |
| `stream` | The broadcast stream of values |
| `addController(listenable, listener)` / `removeController()` | Calls `listener` whenever a `Listenable` (a `TextEditingController`, say) changes. One at a time |
| `free({widgetStateControl, includeListeners})` | Clears the value and the controller, keeps the notifier usable |
| `dispose()` | Ends the notifier. Later sends are dropped (a debug warning, never a crash) |
| `canSendState` | False after `dispose()` |

## Consumers

```dart
WidgetStateConsumer<int>(
  widgetStateNotifier: count,
  widgetStateBuilder: (context, value) => Text('$value'),
);

WidgetStateConsumer<int>(
  widgetStateNotifier: count,
  widgetControlStateBuilder: (context, value, control) => ...,
);

MultiWidgetStateConsumer(
  widgetStateListNotifiers: [email, password, submit],
  widgetStateListBuilder: (context) => SubmitButton(enabled: ...),
);
```

Pass exactly one of `widgetStateBuilder` and `widgetControlStateBuilder`.

## Read-only views

`restrictedWidgetStateNotifier()` returns a view that reads through to its source (value, control,
error, stream). `sendNewState`, `sendChangedState`, `sendStateWithControl`, `sendForUpdate`,
`sendError` and `free` throw `RestrictedWidgetStateException`. `sendUpdatedControl` and `dispose`
pass through.

## Requests

```dart
final requests = WidgetStateRequest<String, int>();
requests.addRequestListener('scrollTo', (index) => ...); // one listener per key
requests.sendRequest('scrollTo', data: 3);
requests.removeRequestListener('scrollTo');
requests.dispose();
```

## Dependencies

```dart
final deps = WidgetStateDependency.instance;
deps.register<ProfileViewModel>(ProfileViewModel(SupabaseProfileRepository()));
final vm = deps.get<ProfileViewModel>();
deps.get<Clock>(create: () => SystemClock()); // registers on first use
deps.replace<ProfileRepository>(FakeRepository()); // tests
deps.clear(); // between tests
```

## Rules that keep it working

- **View models never take a `BuildContext`.** They return a result. The view shows the dialog,
  the snackbar or the next screen. This is what makes a view model testable.
- **Views get read-only views.** Expose `restrictedWidgetStateNotifier()` and keep the writable
  notifier private.
- **Errors go through `sendError(e, st)`** so the view can say what failed.
- **One controller per notifier.** A second `addController` is refused until `removeController()`.
- **In widget tests, settle after a send.** A stream delivers in a microtask, so use
  `await tester.pumpAndSettle()` (or two `pump()`s) before expecting the rebuild.

## Upgrading

5.5.0 adds and fixes without breaking anything. [CHANGELOG.md](CHANGELOG.md) lists what changed.

## Contributing

Issues and pull requests are welcome at
[github.com/academix-admin/widget_state_notifier](https://github.com/academix-admin/widget_state_notifier).
Run `flutter analyze` and `flutter test` before sending one.
