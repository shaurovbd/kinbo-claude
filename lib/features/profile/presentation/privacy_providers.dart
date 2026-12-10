import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../firebase/firebase_providers.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../data/privacy_repository.dart';

final privacyRepositoryProvider = Provider<PrivacyRepository>((ref) => PrivacyRepository(ref.watch(firestoreProvider)));

/// Whether the signed-in person hides their photo from list members.
final hidePhotoProvider = StreamProvider<bool>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(false);
  return ref.watch(privacyRepositoryProvider).watchHidePhoto(user.uid);
});
