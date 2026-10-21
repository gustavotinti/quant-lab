import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/domain/auth_failure.dart';
import '../../../auth/presentation/auth_providers.dart';

class SignOutButton extends ConsumerWidget {
  const SignOutButton({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(authRepositoryProvider).signOut();
    } on AuthFailure catch (e) {
      debugPrint('Sign-out failed: $e');
      messenger.showSnackBar(
        SnackBar(content: Text(e.message ?? 'Sign-out failed. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton(
    onPressed: () => _signOut(context, ref),
    child: const Text('sign out'),
  );
}
