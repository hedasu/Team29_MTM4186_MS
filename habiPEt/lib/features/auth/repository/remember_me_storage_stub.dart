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
  static void save({required bool enabled, required String email}) {}

  static RememberMeData load() => const RememberMeData();

  static void clear() {}
}
