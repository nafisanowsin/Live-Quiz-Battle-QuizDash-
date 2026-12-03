import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider() {
    _init();
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  AppUser? _user;
  bool _initializing = true;
  bool _busy = false;
  String? _error;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;

  AppUser? get user => _user;
  bool get initializing => _initializing;
  bool get busy => _busy;
  String? get error => _error;

  void _init() {
    _authSub = _auth.authStateChanges().listen((fbUser) {
      _profileSub?.cancel();
      if (fbUser == null) {
        _user = null;
        _initializing = false;
        notifyListeners();
        return;
      }
      _profileSub =
          _db.collection('users').doc(fbUser.uid).snapshots().listen((snap) {
        _user = snap.exists
            ? AppUser.fromDoc(snap)
            : AppUser(
                uid: fbUser.uid,
                name: fbUser.displayName ?? 'Player',
                email: fbUser.email ?? '',
              );
        _initializing = false;
        notifyListeners();
      }, onError: (_) {
        _initializing = false;
        notifyListeners();
      });
    });
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await cred.user!.updateDisplayName(name.trim());
      await _db.collection('users').doc(cred.user!.uid).set({
        'name': name.trim(),
        'email': email.trim(),
        'gamesPlayed': 0,
        'gamesWon': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return true;
    } on FirebaseAuthException catch (e) {
      _error = _messageFor(e);
      return false;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return true;
    } on FirebaseAuthException catch (e) {
      _error = _messageFor(e);
      return false;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> logout() => _auth.signOut();

  String _messageFor(FirebaseAuthException e) => switch (e.code) {
        'invalid-email' => 'That email address is not valid.',
        'user-not-found' => 'No account exists for that email.',
        'wrong-password' => 'Incorrect password.',
        'email-already-in-use' => 'An account already uses that email.',
        'weak-password' => 'Choose a password of at least 6 characters.',
        _ => e.message ?? 'Something went wrong. Please try again.',
      };

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}