import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class TestFirebaseAuth extends Fake implements FirebaseAuth {
  TestFirebaseAuth([String? uid = 'buyer-1'])
      : currentUser = uid == null ? null : TestUser(uid);

  @override
  User? currentUser;
}

class TestUser extends Fake implements User {
  TestUser(this.uid);

  @override
  final String uid;
}
