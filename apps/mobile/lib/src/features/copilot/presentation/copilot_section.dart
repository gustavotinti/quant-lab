import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/info_box.dart';
import '../../../core/widgets/section_title.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/portfolio_repository.dart';
import 'copilot_providers.dart';
import 'widgets/portfolio_box.dart';
import 'widgets/sign_in_button.dart';
import 'widgets/sign_out_button.dart';

/// The Copilot: a read-only view of broker positions.
///
/// Android: Google sign-in + Firestore (owner only). Web: an honest note
/// plus a bundled, clearly labelled sample portfolio.
class CopilotSection extends ConsumerWidget {
  const CopilotSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(appConfigProvider).isWeb
      ? const _WebCopilot()
      : const _NativeCopilot();
}

class _WebCopilot extends ConsumerWidget {
  const _WebCopilot();

  static const note =
      'Copilot sign-in (Google + Firestore) runs in the Android app — below '
      'is a sample portfolio.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sample = ref.watch(samplePortfolioProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          'Copilot — your eToro account',
          subtitle: 'read-only view of broker positions, with leveraged P&L',
        ),
        const SizedBox(height: 8),
        const InfoBox(note, icon: Icons.info_outline),
        const SizedBox(height: 10),
        switch (sample) {
          AsyncValue(:final value?) => PortfolioBox(portfolio: value),
          AsyncValue(hasError: true) => const InfoBox(
            "Couldn't load the sample portfolio.",
          ),
          _ => const _SmallProgress(),
        },
      ],
    );
  }
}

class _NativeCopilot extends ConsumerWidget {
  const _NativeCopilot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final auth = ref.watch(authStateProvider);
    final user = auth.value;
    // Firebase failed to start (or auth errored): an enabled button would
    // only lead to a generic failure, so say so plainly instead.
    final signInUnavailable =
        auth.hasError ||
        firebaseReady.hasError ||
        (firebaseReady.hasValue && !firebaseReady.requireValue);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          user == null
              ? 'Copilot — your eToro account'
              : 'Copilot — eToro · live account',
          subtitle: user == null
              ? 'sign in with Google to see your real positions'
              : (user.email ?? ''),
        ),
        const SizedBox(height: 8),
        if (user != null)
          _LivePortfolio(uid: user.uid)
        else if (signInUnavailable)
          const InfoBox('Sign-in is unavailable right now.')
        else
          SignInButton(enabled: !auth.isLoading),
      ],
    );
  }
}

class _LivePortfolio extends ConsumerWidget {
  const _LivePortfolio({required this.uid});

  /// The signed-in account; its portfolio is cached per uid.
  final String uid;

  static const noAccess =
      'No portfolio access on this account (the Copilot is private to the '
      'lab owner).';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portfolio = ref.watch(livePortfolioProvider(uid));
    return switch (portfolio) {
      AsyncValue(:final value?) => PortfolioBox(
        portfolio: value,
        action: const SignOutButton(),
      ),
      AsyncValue(isLoading: true) => const _SmallProgress(),
      AsyncValue(:final error?) => _WithSignOut(
        text: error is PortfolioLoadFailure
            ? error.message
            : "Couldn't load the portfolio.",
      ),
      _ => const _WithSignOut(text: noAccess),
    };
  }
}

class _WithSignOut extends StatelessWidget {
  const _WithSignOut({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InfoBox(text),
      const Align(alignment: Alignment.centerRight, child: SignOutButton()),
    ],
  );
}

class _SmallProgress extends StatelessWidget {
  const _SmallProgress();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Center(
      child: SizedBox.square(
        dimension: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: context.colors.accent,
        ),
      ),
    ),
  );
}
