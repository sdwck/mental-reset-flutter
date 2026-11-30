import 'package:flutter/foundation.dart';

/// L6: переключатель «Режим без сети» (виден в Профиле).
/// ApiClient при включённом флаге отвечает так же, как при реальном обрыве связи,
/// поэтому офлайн-режим можно показать на защите, не останавливая backend.
class DebugSettings extends ChangeNotifier {
  bool _simulateFailure = false;
  bool get simulateFailure => _simulateFailure;

  void setSimulateFailure(bool value) {
    _simulateFailure = value;
    notifyListeners();
  }
}
