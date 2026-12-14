/// Build-time public Supabase configuration loaded from `--dart-define`.
library;

import 'package:flutter/foundation.dart';

/// Public client configuration for Edge Assistant's Supabase endpoint.
///
/// Only the project URL and public `anon` key are ever passed to the mobile
/// client via `--dart-define-from-file` (section 8). Neither `service_role`
/// nor cloud LLM provider keys ever enter the APK.
@immutable
class SupabaseRuntimeConfig {
  /// Creates a [SupabaseRuntimeConfig].
  const new({
    required this.url,
    required this.anonKey,
    this.llmProxyFunction = 'llm-proxy',
  });

  /// Reads values injected at build/run time via `--dart-define-from-file`.
  factory fromEnvironment() {
    const rawAnon = String.fromEnvironment('SUPABASE_ANON_KEY');
    const rawPublishable = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    const rawProxy = String.fromEnvironment('LLM_PROXY_FUNCTION');
    final resolvedKey = rawAnon.isNotEmpty ? rawAnon : rawPublishable;
    return SupabaseRuntimeConfig(
      url: const String.fromEnvironment('SUPABASE_URL'),
      anonKey: resolvedKey,
      llmProxyFunction: rawProxy.isEmpty ? 'llm-proxy' : rawProxy,
    );
  }

  /// Supabase project HTTPS endpoint (`https://<ref>.supabase.co`).
  final String url;

  /// Public `anon` / publishable key authorized solely for RLS `INSERT` and
  /// `llm-proxy` calls.
  final String anonKey;

  /// Edge Function slug reserved for Increment I5.
  final String llmProxyFunction;

  /// Whether [url] and [anonKey] contain non-placeholder runtime values.
  bool get isConfigured {
    final trimmedUrl = url.trim();
    final trimmedKey = anonKey.trim();
    if (trimmedUrl.isEmpty || trimmedKey.isEmpty) return false;
    if (trimmedUrl.contains('YOUR_PROJECT_REF')) return false;
    if (trimmedKey.contains('YOUR_SUPABASE_ANON_KEY_HERE') ||
        trimmedKey.contains('YOUR_SUPABASE_PUBLISHABLE_KEY_HERE')) {
      return false;
    }
    final parsed = Uri.tryParse(trimmedUrl);
    return parsed != null &&
        (parsed.scheme == 'https' || parsed.scheme == 'http') &&
        parsed.host.isNotEmpty;
  }
}
