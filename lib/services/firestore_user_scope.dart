import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreUserScope {
  FirestoreUserScope._();

  static final FirebaseFirestore firestore = FirebaseFirestore.instance;

  static String userIdFor(String email) {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      return user.uid;
    }
    return Uri.encodeComponent(email.trim().toLowerCase());
  }

  static DocumentReference<Map<String, dynamic>> userDoc(String email) {
    return firestore.collection('users').doc(userIdFor(email));
  }

  static String docIdForName(String value) {
    return Uri.encodeComponent(value.trim().toLowerCase());
  }
}
