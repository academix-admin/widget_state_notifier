## 0.0.1
- Initial release of `widget_state_notifier`.

## 0.0.1+1
- Edited some changes.

## 1.0.0
- Fixed the type cast return in consumer widget.

## 1.1.0
- Added a 'MultiConsumerWidget' to manage states from different widget_state_notifiers.

## 1.1.1
- Fixed some changes.

## 1.1.2
- Fixed some changes.

## 1.1.3
- Fixed some changes.

## 2.0.0
- Fixed 'WidgetStateConsumer' instance changed.

## 3.0.0
- Fixed 'WidgetStateConsumer' instance changed.

## 3.1.0
- Added 'WidgetControlState' to control states.

## 3.1.1
- Added tests classes.

## 3.1.2
- Added [loading] control state.

## 3.1.3
- Implemented a default init control state.

## 3.1.4
- Changed the control interface to allow optional state update.

## 4.0.0
- Added 'WidgetStateProvider' and 'WidgetStateRequest'

## 5.0.0
- Added 'WidgetStateDependency' and Custom 'WidgetStateControl'

## 5.1.0
- Added Method to call for an update without a state or control

## 5.1.1
- Added Method to 'Register','Create or Replace', 'Unregister' and 'Dispose'

## 5.1.2
- Fixed minor compile error

## 5.2.0
- Added 'RestrictedWidgetStateNotifier' for exposing read-only and 'SendUpdatedWidgetStateControl'

## 5.2.1
- Updated 'RestrictedWidgetStateNotifier' 

## 5.2.2
- Patch update  

## 5.2.3
- Patch update  

## 5.3.3
- Added 'sendChangedState'  

## 5.4.0
- Added 'free' and 'canSendState'

## 5.5.0
Nothing is renamed or removed; every 5.4.0 call keeps working.

Fixed
- A send after `dispose()` threw `StateError: Cannot add new events after calling close`, so a
  network reply that landed after its screen had gone crashed the app. It is now dropped, with a
  debug-only warning.
- The read-only view (`restrictedWidgetStateNotifier()`) let `sendChangedState` through: listeners got
  the new value while the view still read the old one. It now throws `RestrictedWidgetStateException`,
  as do `sendError` and `free` (which silently did nothing).
- The read-only view no longer creates a stream of its own that was never closed.
- `WidgetStateRequest.removeRequestListener` dropped its stream without closing it.

Added
- `sendError(error, [stackTrace])`, with `error` and `stackTrace` getters; the next control that is
  not `error` clears them.
- `WidgetStateViewModel`, a mixin for MVVM view models: `notifier<T>({initial, control})` creates an
  owned notifier, `disposeNotifiers()` ends them all, and `isDisposed` reports it.
- `WidgetStateRequest.dispose()` and `isDisposed`.
- Debug warnings (never errors) for a second `addController` and a second request listener, which were
  silently ignored.

Docs
- README rewritten to match the code, with the MVVM pattern; `llms.txt` for AI assistants; an MVVM
  example app; tests for every change.

