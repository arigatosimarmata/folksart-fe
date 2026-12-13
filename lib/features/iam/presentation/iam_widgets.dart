import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/iam_api.dart';
import '../../../core/widgets/governance_widgets.dart';

class IamField extends StatelessWidget {
  const IamField(
    this.label,
    this.controller, {
    super.key,
    this.secret = false,
    this.keyboard,
    this.required = true,
    this.onChanged,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final bool secret;
  final bool required;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final TextInputType? keyboard;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      onChanged: onChanged,
      enabled: enabled,
      obscureText: secret,
      keyboardType: keyboard,
      autocorrect: !secret,
      decoration: InputDecoration(labelText: label),
      validator: required
          ? (value) => (value ?? '').trim().isEmpty ? 'Enter $label' : null
          : null,
    ),
  );
}

class IamMessage extends StatelessWidget {
  const IamMessage(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: TextStyle(
          color: error ? Theme.of(context).colorScheme.error : null,
        ),
      ),
    ),
  );
}

class IamPage extends StatelessWidget {
  const IamPage({
    super.key,
    required this.title,
    required this.child,
    this.back,
  });

  final String title;
  final Widget child;
  final String? back;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (back != null)
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => context.go(back!),
                        icon: const Icon(Icons.arrow_back),
                      ),
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                GovernanceCard(child: child),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

mixin IamActions<T extends StatefulWidget> on State<T> {
  final api = IamApi.instance;
  bool busy = false;
  String? message;
  bool error = false;
  int retryIn = 0;
  Timer? _countdown;

  void waitBeforeRetry(int seconds) {
    _countdown?.cancel();
    setState(() => retryIn = seconds);
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => retryIn--);
      if (retryIn <= 0) timer.cancel();
    });
  }

  Future<void> run(
    Future<void> Function() action, {
    Future<bool> Function(IamFailure)? handle,
    bool ignoreCooldown = false,
  }) async {
    if (busy || (!ignoreCooldown && retryIn > 0)) return;
    setState(() {
      busy = true;
      message = null;
      error = false;
    });
    try {
      await action();
    } on IamFailure catch (failure) {
      if (!mounted) return;
      if (failure.retryAfter case final int seconds when seconds > 0) {
        waitBeforeRetry(seconds);
      }
      if (handle == null || !await handle(failure)) {
        if (mounted) {
          setState(() {
            message = failure.message;
            error = true;
          });
        }
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget feedback() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (message != null) IamMessage(message!, error: error),
      if (retryIn > 0) IamMessage('Try again in ${retryIn}s.'),
      if (busy) const LinearProgressIndicator(),
    ],
  );

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }
}

Future<bool> confirmIam(
  BuildContext context,
  String title,
  String message,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;
