import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/collaboration/data/firestore_collaboration_repository.dart';

void main() {
  test('invite codes are normalised from what people type', () {
    expect(FirestoreCollaborationRepository.normalize('k7p2 qx9m'), 'K7P2QX9M');
    expect(FirestoreCollaborationRepository.normalize(' K7P2-QX9M '), 'K7P2QX9M');
  });
}
