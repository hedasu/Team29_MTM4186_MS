// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:convert';
import 'dart:html' as html;

/// "Beni Hatırla" tercihi için yalnızca e-posta bilgisini saklar; şifre asla saklanmaz.
class RememberMeData {
  final bool enabled;
  final String email;

  const RememberMeData({
    this.enabled = false,
    this.email = '',
  });
}

class RememberMeStorage {
  static const String _storageKey = 'habipet_remember_me';

  static void save({required bool enabled, required String email}) {
    try {
      if (!enabled) {
        clear();
        return;
      }
      html.window.localStorage[_storageKey] = jsonEncode({
        'enabled': true,
        'email': email.trim(),
      });
    } catch (_) {}
  }

  static RememberMeData load() {
    try {
      final raw = html.window.localStorage[_storageKey];
      if (raw == null || raw.isEmpty) return const RememberMeData();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final enabled = decoded['enabled'] == true;
      final email = enabled ? (decoded['email'] as String? ?? '') : '';
      return RememberMeData(enabled: enabled, email: email);
    } catch (_) {}
    return const RememberMeData();
  }

  static void clear() {
    try {
      html.window.localStorage.remove(_storageKey);
    } catch (_) {}
  }
}
