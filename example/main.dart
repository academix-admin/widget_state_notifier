import 'dart:math';

import 'package:flutter/material.dart';
import 'package:widget_state_notifier/widget_state_notifier.dart';

/// MVVM with widget_state_notifier: a repository, a view model that owns its notifiers, and a view
/// that draws the state and acts on results. The same shape as the README and llms.txt.
void main() => runApp(const ExampleApp());

// 1. Repository: I/O only, behind an interface a test can fake.
abstract class QuoteRepository {
  Future<String> next();
}

class SlowQuoteRepository implements QuoteRepository {
  final _random = Random();
  static const _quotes = ['Compete.', 'Learn.', 'Win.'];

  @override
  Future<String> next() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (_random.nextInt(4) == 0) throw StateError('The network dropped');
    return _quotes[_random.nextInt(_quotes.length)];
  }
}

// 2. View model: owns state, returns results, never takes a BuildContext.
class QuoteViewModel with WidgetStateViewModel {
  QuoteViewModel(this._repository);
  final QuoteRepository _repository;

  late final WidgetStateNotifier<String> _quote =
      notifier<String>(initial: 'Tap for a quote');

  /// Read-only for views.
  late final WidgetStateNotifier<String> quote =
      _quote.restrictedWidgetStateNotifier();

  Future<bool> refresh() async {
    _quote.sendUpdatedControl(WidgetStateControl.loading);
    try {
      _quote.sendStateWithControl(WidgetStateControl.data,
          state: await _repository.next());
      return true;
    } catch (e, st) {
      _quote.sendError(e, st);
      return false;
    }
  }

  void dispose() => disposeNotifiers();
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const MaterialApp(home: QuoteScreen());
}

// 3. View: draws state, sends intents, shows UI for results.
class QuoteScreen extends StatefulWidget {
  const QuoteScreen({super.key});

  @override
  State<QuoteScreen> createState() => _QuoteScreenState();
}

class _QuoteScreenState extends State<QuoteScreen> {
  final QuoteViewModel _viewModel = QuoteViewModel(SlowQuoteRepository());

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final ok = await _viewModel.refresh();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_viewModel.quote.error}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('widget_state_notifier')),
      body: Center(
        child: WidgetStateConsumer<String>(
          widgetStateNotifier: _viewModel.quote,
          widgetControlStateBuilder: (context, quote, control) {
            if (control == WidgetStateControl.loading) {
              return const CircularProgressIndicator();
            }
            return Text(quote ?? '',
                style: Theme.of(context).textTheme.headlineMedium);
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _refresh,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
