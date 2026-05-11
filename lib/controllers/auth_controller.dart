import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_controller.dart';

class AuthController {
  AuthController._();

  static final AuthController instance = AuthController._();

  final FirebaseController _firebase = FirebaseController.instance;

  FirebaseAuth get _auth => _firebase.auth;
  FirebaseFirestore get _firestore => _firebase.firestore;
  User? get currentUser => _auth.currentUser;
  Stream<User?> authStateChanges() {
    return _auth.authStateChanges();
  }

  Future<UserCredential> signIn(String email, String password) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> registerUser(String email, String password) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    await _createUserRecord(credential.user?.uid, email, 'user');
    return credential;
  }

  Future<void> _createUserRecord(String? uid, String email, String role) async {
    if (uid == null) {
      throw FirebaseAuthException(
        code: 'invalid-user-id',
        message: 'Unable to create user profile for a null UID.',
      );
    }

    await _firestore.collection('users').doc(uid).set({
      'email': email,
      'role': role,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getUserDocument(String uid) {
    return _firestore.collection('users').doc(uid).get();
  }

  Future<Map<String, dynamic>?> getCurrentUserProfile() async {
    final user = _firebase.currentUser;
    if (user == null) return null;

    final snapshot = await getUserDocument(user.uid);
    return snapshot.data();
  }

  Future<String?> getCurrentUserRole() async {
    final profile = await getCurrentUserProfile();
    return profile?['role'] as String?;
  }

  Future<void> updateUserRole(String uid, String role) async {
    await _firestore.collection('users').doc(uid).update({'role': role});
  }
}
