import 'dart:convert';
import 'dart:io';

class UiStateService {
  UiStateService() {
    _load();
  }

  final Map<String, dynamic> _state = <String, dynamic>{};

  File get _file {
    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        '.';
    final dir = Directory('$home/.openmob/data');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return File('${dir.path}/ui_state.json');
  }

  int getInt(String key, int fallback) {
    final value = _state[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }

  bool getBool(String key, bool fallback) {
    final value = _state[key];
    if (value is bool) return value;
    return fallback;
  }

  String? getString(String key) {
    final value = _state[key];
    return value is String ? value : null;
  }

  void setInt(String key, int value) {
    _state[key] = value;
    _save();
  }

  void setBool(String key, bool value) {
    _state[key] = value;
    _save();
  }

  void setString(String key, String? value) {
    if (value == null) {
      _state.remove(key);
    } else {
      _state[key] = value;
    }
    _save();
  }

  void _load() {
    try {
      final file = _file;
      if (!file.existsSync()) return;
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map<String, dynamic>) {
        _state
          ..clear()
          ..addAll(decoded);
      }
    } catch (_) {
      _state.clear();
    }
  }

  void _save() {
    try {
      _file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(_state),
      );
    } catch (_) {
      // Best-effort persistence only.
    }
  }
}
