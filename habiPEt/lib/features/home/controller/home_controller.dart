import 'package:flutter/material.dart';

class HomeController extends ChangeNotifier {
  bool _welcomeDialogShown = true;

  bool get welcomeDialogShown => _welcomeDialogShown;

  void markWelcomeDialogShown() {
    _welcomeDialogShown = true;
    notifyListeners();
  }

  void resetWelcomeDialog() {
    _welcomeDialogShown = false;
    notifyListeners();
  }

  /// Oturum değiştiğinde ana sayfa yerel durumunu başlangıç değerine döndürür.
  void reset() {
    _welcomeDialogShown = true;
    notifyListeners();
  }
}
