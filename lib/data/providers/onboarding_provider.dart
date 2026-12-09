import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'auth_provider.dart';
import 'boards_provider.dart';

String _key(String userId) => 'onboarding_completed_$userId';

/// False only for someone signed in who has no boards and has not skipped the
/// introduction on this device.
final onboardingCompletedProvider = FutureProvider<bool>((ref) async {
  final userId = ref.watch(authProvider.select((auth) => auth.user?.id));
  if (userId == null) return true;

  final storage = ref.read(secureStorageProvider);
  if (await storage.read(key: _key(userId)) == 'true') return true;

  final boards = await ref.read(boardSummariesProvider.future);
  if (boards.isEmpty) return false;
  await storage.write(key: _key(userId), value: 'true');
  return true;
});

Future<void> completeOnboarding(WidgetRef ref) async {
  final userId = ref.read(authProvider).user?.id;
  if (userId == null) return;
  await ref
      .read(secureStorageProvider)
      .write(key: _key(userId), value: 'true');
  ref.invalidate(onboardingCompletedProvider);
}
