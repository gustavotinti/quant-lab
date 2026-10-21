import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/domain/auth_failure.dart';
import '../../../auth/presentation/auth_providers.dart';

/// Google sign-in. Failures surface as a SnackBar; a cancelled picker is
/// silent. The portfolio reloads reactively from the auth stream.
class SignInButton extends ConsumerStatefulWidget {
  const SignInButton({super.key, this.enabled = true});

  /// False while Firebase is still starting.
  final bool enabled;

  @override
  ConsumerState<SignInButton> createState() => _SignInButtonState();
}

class _SignInButtonState extends ConsumerState<SignInButton> {
  bool _busy = false;

  Future<void> _signIn() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).signIn();
    } on AuthFailure catch (e) {
      debugPrint('Sign-in failed: $e');
      final message = e.message;
      if (message != null) {
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    } on Object catch (e) {
      debugPrint('Sign-in failed: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('Sign-in failed. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: _busy || !widget.enabled ? null : _signIn,
    icon: const Icon(Icons.login, size: 18),
    label: Text(_busy ? 'Signing in…' : 'Sign in with Google'),
  );
}
