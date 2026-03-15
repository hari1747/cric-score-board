import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../main.dart';
import 'activity_log_service.dart';

class AuthService {
  // Email & Password Sign Up
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    required String username,
    String? phone,
  }) async {
    final response = await supabase.auth.signUp(
      email: email,
      password: password,
    );

    if (response.user != null) {
      await supabase.from('profiles').insert({
        'id': response.user!.id,
        'full_name': fullName,
        'username': username,
        'phone': phone,
      });
      ActivityLogService.log(
        action: 'auth.signup',
        entityType: 'auth',
        entityId: response.user!.id,
        details: {'username': username},
      );
    }

    return response;
  }

  // Email & Password Sign In
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final response = await supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
    ActivityLogService.log(
      action: 'auth.login',
      entityType: 'auth',
      entityId: response.user?.id,
    );
    return response;
  }

  // Google Sign In
  Future<void> signInWithGoogle() async {
    const webClientId = 'YOUR_GOOGLE_WEB_CLIENT_ID'; // Add your Google Client ID
    
    final GoogleSignIn googleSignIn = GoogleSignIn(serverClientId: webClientId);
    final googleUser = await googleSignIn.signIn();
    final googleAuth = await googleUser!.authentication;
    final accessToken = googleAuth.accessToken;
    final idToken = googleAuth.idToken;

    if (accessToken == null) throw 'No Access Token found.';
    if (idToken == null) throw 'No ID Token found.';

    final response = await supabase.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );

    // Create profile if new user
    if (response.user != null) {
      final existing = await supabase
          .from('profiles')
          .select()
          .eq('id', response.user!.id)
          .maybeSingle();

      if (existing == null) {
        await supabase.from('profiles').insert({
          'id': response.user!.id,
          'full_name': googleUser.displayName ?? '',
          'username': googleUser.email.split('@')[0],
          'profile_photo': googleUser.photoUrl,
        });
      }
    }
  }

  // Sign Out
  Future<void> signOut() async {
    ActivityLogService.log(
      action: 'auth.logout',
      entityType: 'auth',
    );
    await supabase.auth.signOut();
  }

  // Get current user profile
  Future<Map<String, dynamic>?> getCurrentProfile() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;

    return await supabase
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();
  }

  // Update profile
  Future<void> updateProfile({
    required String fullName,
    String? phone,
    String? profilePhoto,
  }) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;

    await supabase.from('profiles').update({
      'full_name': fullName,
      'phone': phone,
      'profile_photo': profilePhoto,
    }).eq('id', userId);
    ActivityLogService.log(
      action: 'profile.update',
      entityType: 'profile',
      entityId: userId,
    );
  }
}
