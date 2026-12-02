import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

/// Фоновый звук природы (зацикленный) и короткие сигналы практик.
/// Один экземпляр на приложение: звук продолжает играть при переходе между вкладками.
class SoundService extends ChangeNotifier {
  SoundService() {
    _ambient.setReleaseMode(ReleaseMode.loop);
    // Сигналы не должны забирать аудиофокус у фонового звука.
    final mix = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();
    _ambient.setAudioContext(mix);
    _cue.setAudioContext(mix);
  }

  final _ambient = AudioPlayer(playerId: 'ambient');
  final _cue = AudioPlayer(playerId: 'cue');

  String? _current;
  double _volume = 0.7;

  /// Ключ звука из [ambientSounds] или null, если тишина.
  String? get current => _current;
  double get volume => _volume;

  Future<void> play(String key) async {
    if (_current == key) return;
    _current = key;
    notifyListeners();
    await _ambient.stop();
    await _ambient.setVolume(_volume);
    await _ambient.play(AssetSource('sounds/$key.ogg'));
  }

  Future<void> stop() async {
    _current = null;
    notifyListeners();
    await _ambient.stop();
  }

  Future<void> toggle(String key) => _current == key ? stop() : play(key);

  Future<void> setVolume(double v) async {
    _volume = v;
    notifyListeners();
    await _ambient.setVolume(v);
  }

  /// Короткий сигнал: 'chime' — смена фазы, 'bell' — начало и конец практики.
  Future<void> cue(String name) async {
    try {
      await _cue.stop();
      await _cue.play(AssetSource('sounds/$name.ogg'), volume: 0.9);
    } catch (e) {
      debugPrint('cue $name failed: $e');
    }
  }

  @override
  void dispose() {
    _ambient.dispose();
    _cue.dispose();
    super.dispose();
  }
}

class AmbientSound {
  const AmbientSound(this.name, this.hint, this.icon, this.color);

  final String name;
  final String hint;
  final IconData icon;
  final Color color;
}

const ambientSounds = <String, AmbientSound>{
  'rain': AmbientSound('Rain', 'Soft rain outside the window', Icons.water_drop_outlined, Color(0xFF5CC8F5)),
  'forest': AmbientSound('Forest', 'Birds and a light breeze', Icons.forest_outlined, Color(0xFF7EDC9A)),
  'waves': AmbientSound('Waves', 'Slow surf on the shore', Icons.waves, Color(0xFF8EA8FF)),
  'campfire': AmbientSound('Campfire', 'Crackling logs', Icons.local_fire_department_outlined, Color(0xFFFFBC5C)),
};
