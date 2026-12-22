import 'dart:convert';
import 'dart:io';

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
  static File get _file => File('.habipet_remember_me.cfg');

  static void save({required bool enabled, required String email}) {
    try {
      if (!enabled) {
        clear();
        return;
      }
      final payload = jsonEncode({
        'enabled': true,
        'email': email.trim(),
      });
      _file.writeAsStringSync(payload);
    } catch (_) {}
  }

  static RememberMeData load() {
    try {
      if (_file.existsSync()) {
        final raw = _file.readAsStringSync().trim();
        if (raw.isEmpty) return const RememberMeData();
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final enabled = decoded['enabled'] == true;
        final email = enabled ? (decoded['email'] as String? ?? '') : '';
        return RememberMeData(enabled: enabled, email: email);
      }
    } catch (_) {}
    return const RememberMeData();
  }

  static void clear() {
    try {
      if (_file.existsSync()) {
        _file.deleteSync();
      }
    } catch (_) {}
  }
}
