import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/collaboration/data/firestore_collaboration_repository.dart';
import 'package:kinbo/features/collaboration/domain/invite_code.dart';

void main() {
  test('invite codes are normalised from what people type', () {
    expect(FirestoreCollaborationRepository.normalize('k7p2 qx9m'), 'K7P2QX9M');
    expect(FirestoreCollaborationRepository.normalize(' K7P2-QX9M '), 'K7P2QX9M');
  });

  test('the code alone, however it was typed', () {
    expect(InviteCode.find('K7P2QX9M'), 'K7P2QX9M');
    expect(InviteCode.find(' k7p2 qx9m '), 'K7P2QX9M');
    expect(InviteCode.find('K7P2-QX9M'), 'K7P2QX9M');
  });

  test('from a link or a QR code', () {
    expect(InviteCode.find('kinbo://join/K7P2QX9M'), 'K7P2QX9M');
    expect(InviteCode.find('https://kinbo.web.app/j/K7P2QX9M'), 'K7P2QX9M');
    expect(InviteCode.find(InviteCode.link('AB23CD45')), 'AB23CD45');
  });

  test('from a whole pasted invite message', () {
    expect(InviteCode.find('Kinbo-তে আমার "Weekly" বাজারের লিস্টে যোগ দাও 🛒\nকোড: K7P2 QX9M\nঅ্যাপে কোডটা দাও'), 'K7P2QX9M');
    expect(InviteCode.find('Join my "Weekly" list on Kinbo. Code: K7P2 QX9M'), 'K7P2QX9M');
  });

  test('nothing that only looks like a code', () {
    expect(InviteCode.find(''), isNull);
    expect(InviteCode.find('hello'), isNull);
    expect(InviteCode.find('K7P2QX9'), isNull); // 7 characters
    expect(InviteCode.find('K7P2QX9MZ'), isNull); // 9 characters
    expect(InviteCode.find('IL0O1234'), isNull); // look-alikes are never used
  });

  test('spaced for reading', () {
    expect(InviteCode.spaced('K7P2QX9M'), 'K7P2 QX9M');
  });

  test("the invite link is Kinbo's web address with the code", () {
    expect(InviteCode.link('K7P2QX9M'), 'https://kinbo-1ac5d.web.app/j/K7P2QX9M');
    expect(InviteCode.find('যোগ দিতে চাপুন: https://kinbo-1ac5d.web.app/j/K7P2QX9M\n\nকোড: K7P2 QX9M'), 'K7P2QX9M');
  });
}
