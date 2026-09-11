import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_config.dart';

class SupabaseService {
  static bool _isInitialized = false;

  static bool get isInitialized => _isInitialized;

  static SupabaseClient? get client {
    if (!_isInitialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Initialize Supabase with graceful fallback
  static Future<void> initialize() async {
    // Only attempt if a non-placeholder anon key or custom URL is configured
    if (AppConfig.supabaseAnonKey == 'public-anon-key-placeholder') {
      debugPrint('[SupabaseService] Running in standalone/demo mode (placeholder anon key).');
      return;
    }

    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabaseAnonKey,
      );
      _isInitialized = true;
      debugPrint('[SupabaseService] Supabase initialized successfully for ${AppConfig.supabaseUrl}');
    } catch (e) {
      debugPrint('[SupabaseService] Could not initialize Supabase: $e. Falling back to local offline mode.');
      _isInitialized = false;
    }
  }
}
