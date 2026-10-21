import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/oracle_failure.dart';
import 'oracle_providers.dart';

/// Opens the Oracle's execution plan for [prompt] in a bottom sheet.
Future<void> showOracleSheet(BuildContext context, {required String prompt}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => OracleSheet(prompt: prompt),
    );

/// Shows the plan generated for [prompt].
///
/// The request future is created once in [State.initState] (and again only
/// on Retry), never inside `build`: bottom sheets rebuild on drag-handle
/// hover and drag, and each rebuild would otherwise fire a new paid LLM call.
class OracleSheet extends ConsumerStatefulWidget {
  const OracleSheet({required this.prompt, super.key});

  final String prompt;

  @override
  ConsumerState<OracleSheet> createState() => _OracleSheetState();
}

class _OracleSheetState extends ConsumerState<OracleSheet> {
  late Future<String> _plan;

  @override
  void initState() {
    super.initState();
    _plan = _request();
  }

  Future<String> _request() async {
    try {
      return await ref
          .read(oracleRepositoryProvider)
          .executionPlan(widget.prompt);
    } on OracleFailure catch (e) {
      debugPrint('Oracle request failed: $e');
      rethrow;
    }
  }

  void _retry() {
    final plan = _request();
    setState(() {
      _plan = plan;
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
    child: FutureBuilder<String>(
      future: _plan,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          final error = snap.error;
          return OracleErrorView(
            message: error is OracleFailure
                ? error.message
                : 'The Oracle is unavailable right now.',
            onRetry: _retry,
          );
        }
        return SingleChildScrollView(
          child: SelectableText(
            snap.data ?? '',
            style: const TextStyle(fontSize: 13.5, height: 1.5),
          ),
        );
      },
    ),
  );
}

/// Friendly failure message with a Retry action.
class OracleErrorView extends StatelessWidget {
  const OracleErrorView({
    required this.message,
    required this.onRetry,
    super.key,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.cloud_off, color: colors.dimmer, size: 36),
        const SizedBox(height: 10),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.dim, fontSize: 13.5),
        ),
        const SizedBox(height: 14),
        FilledButton.tonalIcon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Retry'),
        ),
      ],
    );
  }
}
