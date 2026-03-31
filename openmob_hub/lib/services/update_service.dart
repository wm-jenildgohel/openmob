import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:rxdart/rxdart.dart';

import 'log_service.dart';

const _currentVersion = '0.0.13';
const _repoOwner = 'wm-jenildgohel';
const _repoName = 'openmob';
const _apiBase = 'https://api.github.com/repos/$_repoOwner/$_repoName';
const _manifestUrl =
    'https://github.com/$_repoOwner/$_repoName/releases/latest/download/openmob-update-manifest.json';

enum UpdateStatus {
  idle,
  checking,
  available,
  downloading,
  installing,
  upToDate,
  error,
}

enum _UpdatePackageType {
  windowsInstaller,
  linuxAppImage,
  unsupported,
}

class UpdateInfo {
  final UpdateStatus status;
  final String currentVersion;
  final String? latestVersion;
  final String? downloadUrl;
  final String? releaseNotes;
  final double progress;
  final String? error;

  const UpdateInfo({
    this.status = UpdateStatus.idle,
    this.currentVersion = _currentVersion,
    this.latestVersion,
    this.downloadUrl,
    this.releaseNotes,
    this.progress = 0.0,
    this.error,
  });
}

class UpdateService {
  final LogService _logService;

  UpdateService(this._logService);

  final _status = BehaviorSubject<UpdateInfo>.seeded(const UpdateInfo());
  final _releaseTarget = BehaviorSubject<_ReleaseTarget?>();

  ValueStream<UpdateInfo> get status$ => _status.stream;
  String get currentVersion => _currentVersion;

  Future<void> checkForUpdate() async {
    _status.add(const UpdateInfo(status: UpdateStatus.checking));
    _releaseTarget.add(null);
    _log('Checking for updates...');

    try {
      final manifestResolved = await _checkViaManifest();
      if (manifestResolved) {
        return;
      }

      final response = await http
          .get(Uri.parse('$_apiBase/releases/latest'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 404) {
        _status.add(const UpdateInfo(status: UpdateStatus.upToDate));
        _log('No releases found yet');
        return;
      }

      if (response.statusCode != 200) {
        _status.add(const UpdateInfo(
          status: UpdateStatus.error,
          error: 'Could not check — try again later',
        ));
        return;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final tagName = data['tag_name'] as String? ?? '';
      final latestVersion =
          tagName.startsWith('v') ? tagName.substring(1) : tagName;
      final releaseNotes = data['body'] as String? ?? '';
      final assets = data['assets'] as List<dynamic>? ?? const [];

      if (!_isNewerVersion(latestVersion, _currentVersion)) {
        _status.add(const UpdateInfo(status: UpdateStatus.upToDate));
        _log('Up to date (v$_currentVersion)');
        return;
      }

      final target = _resolveReleaseTarget(
        assets.cast<Map<String, dynamic>>(),
        latestVersion,
      );
      _releaseTarget.add(target);

      if (target == null || target.packageType == _UpdatePackageType.unsupported) {
        _status.add(UpdateInfo(
          status: UpdateStatus.error,
          latestVersion: latestVersion,
          releaseNotes: releaseNotes,
          error: 'Release found, but no supported update package is available',
        ));
        _log('Release v$latestVersion has no supported update package',
            error: true);
        return;
      }

      _status.add(UpdateInfo(
        status: UpdateStatus.available,
        latestVersion: latestVersion,
        downloadUrl: target.downloadUrl,
        releaseNotes: releaseNotes,
      ));
      _log('Update available: v$latestVersion (current: v$_currentVersion)');
    } catch (e) {
      _status.add(const UpdateInfo(
        status: UpdateStatus.error,
        error: 'Could not check for updates',
      ));
      _log('Update check failed: $e', error: true);
    }
  }

  Future<bool> _checkViaManifest() async {
    try {
      final response = await http
          .get(Uri.parse(_manifestUrl))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        return false;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final tag = data['tag'] as String? ?? '';
      final latestVersion = (data['version'] as String?) ??
          (tag.startsWith('v') ? tag.substring(1) : tag);

      if (latestVersion.isEmpty) {
        return false;
      }

      if (!_isNewerVersion(latestVersion, _currentVersion)) {
        _status.add(const UpdateInfo(status: UpdateStatus.upToDate));
        _log('Up to date (v$_currentVersion)');
        return true;
      }

      final targetData = _platformTargetFromManifest(data);
      if (targetData == null) {
        _status.add(UpdateInfo(
          status: UpdateStatus.error,
          latestVersion: latestVersion,
          error: 'Release found, but no supported update package is available',
        ));
        _log('Release manifest missing supported package for this platform',
            error: true);
        return true;
      }

      final target = _ReleaseTarget(
        version: latestVersion,
        downloadUrl: targetData['url'] as String? ?? '',
        assetName: targetData['asset_name'] as String? ?? '',
        packageType: _packageTypeFromManifest(
          targetData['package_type'] as String? ?? '',
        ),
        sha256: targetData['sha256'] as String?,
      );

      _releaseTarget.add(target);
      _status.add(UpdateInfo(
        status: UpdateStatus.available,
        latestVersion: latestVersion,
        downloadUrl: target.downloadUrl,
      ));
      _log('Update available: v$latestVersion (current: v$_currentVersion)');
      return true;
    } catch (e) {
      _log('Manifest update check fallback: $e', error: true);
      return false;
    }
  }

  Future<void> downloadAndInstall() async {
    final info = _status.value;
    final target = _releaseTarget.valueOrNull;

    if (target == null || target.downloadUrl.isEmpty) {
      _status.add(const UpdateInfo(
        status: UpdateStatus.error,
        error: 'No supported update package is available',
      ));
      return;
    }

    _status.add(UpdateInfo(
      status: UpdateStatus.downloading,
      latestVersion: info.latestVersion,
      progress: 0.0,
    ));
    _log('Downloading v${info.latestVersion}...');

    try {
      final sep = Platform.pathSeparator;
      final home =
          Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '.';
      final updateDir = '$home${sep}.openmob${sep}updates';
      await Directory(updateDir).create(recursive: true);

      final fileName = target.downloadUrl.split('/').last;
      final packagePath = '$updateDir$sep$fileName';

      final request = http.Request('GET', Uri.parse(target.downloadUrl));
      final streamedResponse = await request.send();
      if (streamedResponse.statusCode != 200) {
        throw Exception('Download failed: HTTP ${streamedResponse.statusCode}');
      }

      final totalBytes = streamedResponse.contentLength ?? 0;
      var receivedBytes = 0;
      final packageFile = File(packagePath);
      final sink = packageFile.openWrite();

      await for (final chunk in streamedResponse.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          _status.add(UpdateInfo(
            status: UpdateStatus.downloading,
            latestVersion: info.latestVersion,
            progress: receivedBytes / totalBytes * 0.75,
          ));
        }
      }
      await sink.close();

      if (target.sha256 != null && target.sha256!.isNotEmpty) {
        final actualSha = _sha256Hex(packageFile);
        if (actualSha != target.sha256!.toLowerCase()) {
          throw Exception('Downloaded package checksum did not match manifest');
        }
      }

      final updaterBinary = _findUpdaterBinary();
      if (updaterBinary == null) {
        throw Exception('Updater helper not found in this build');
      }

      _status.add(UpdateInfo(
        status: UpdateStatus.installing,
        latestVersion: info.latestVersion,
        progress: 0.9,
      ));

      final args = _buildUpdaterArgs(target.packageType, packagePath);
      _log('Handing off update to $updaterBinary');

      await Process.start(
        updaterBinary,
        args,
        mode: ProcessStartMode.detached,
        workingDirectory: File(updaterBinary).parent.path,
      );

      exit(0);
    } catch (e) {
      _status.add(UpdateInfo(
        status: UpdateStatus.error,
        latestVersion: info.latestVersion,
        error: 'Update failed: ${_friendlyError(e.toString())}',
      ));
      _log('Update failed: $e', error: true);
    }
  }

  List<String> _buildUpdaterArgs(
    _UpdatePackageType packageType,
    String packagePath,
  ) {
    final parentPid = pid.toString();
    final currentExe = Platform.resolvedExecutable;

    switch (packageType) {
      case _UpdatePackageType.windowsInstaller:
        return [
          'apply',
          'windows-installer',
          '--package',
          packagePath,
          '--wait-pid',
          parentPid,
          '--relaunch',
          currentExe,
        ];
      case _UpdatePackageType.linuxAppImage:
        final appImagePath = Platform.environment['APPIMAGE'] ??
            Platform.environment['OPENMOB_APPIMAGE_PATH'];
        if (appImagePath == null || appImagePath.isEmpty) {
          throw Exception(
              'Linux updates are only supported for the packaged AppImage build');
        }
        return [
          'apply',
          'linux-appimage',
          '--package',
          packagePath,
          '--wait-pid',
          parentPid,
          '--target',
          appImagePath,
          '--relaunch',
          appImagePath,
        ];
      case _UpdatePackageType.unsupported:
        throw Exception('This platform does not have a supported updater yet');
    }
  }

  _ReleaseTarget? _resolveReleaseTarget(
    List<Map<String, dynamic>> assets,
    String latestVersion,
  ) {
    Map<String, dynamic>? chosen;
    _UpdatePackageType packageType = _UpdatePackageType.unsupported;

    if (Platform.isWindows) {
      chosen = _findAsset(
        assets,
        (name) => name.startsWith('OpenMob-Setup-') && name.endsWith('-x64.exe'),
      );
      packageType = chosen != null
          ? _UpdatePackageType.windowsInstaller
          : _UpdatePackageType.unsupported;
    } else if (Platform.isLinux) {
      chosen = _findAsset(
        assets,
        (name) => name.startsWith('OpenMob-') && name.endsWith('.AppImage'),
      );
      packageType = chosen != null
          ? _UpdatePackageType.linuxAppImage
          : _UpdatePackageType.unsupported;
    }

    if (chosen == null) {
      return null;
    }

    return _ReleaseTarget(
      version: latestVersion,
      downloadUrl: chosen['browser_download_url'] as String? ?? '',
      assetName: chosen['name'] as String? ?? '',
      packageType: packageType,
    );
  }

  String? _findUpdaterBinary() {
    final binaryName = Platform.isWindows ? 'openmob-updater.exe' : 'openmob-updater';
    final sep = Platform.pathSeparator;

    final exeDir = File(Platform.resolvedExecutable).parent.path;
    for (final candidate in [
      '$exeDir$sep$binaryName',
      '$exeDir${sep}tools$sep$binaryName',
    ]) {
      if (File(candidate).existsSync()) return candidate;
    }

    var dir = Directory.current;
    for (var i = 0; i < 5; i++) {
      final candidate =
          '${dir.path}${sep}openmob_updater${sep}target${sep}release$sep$binaryName';
      if (File(candidate).existsSync()) return candidate;
      dir = dir.parent;
    }

    return null;
  }

  Map<String, dynamic>? _platformTargetFromManifest(Map<String, dynamic> data) {
    if (Platform.isWindows) {
      return data['windows'] as Map<String, dynamic>?;
    }
    if (Platform.isLinux) {
      return data['linux'] as Map<String, dynamic>?;
    }
    return null;
  }

  _UpdatePackageType _packageTypeFromManifest(String packageType) {
    switch (packageType) {
      case 'windows-installer':
        return _UpdatePackageType.windowsInstaller;
      case 'linux-appimage':
        return _UpdatePackageType.linuxAppImage;
      default:
        return _UpdatePackageType.unsupported;
    }
  }

  Map<String, dynamic>? _findAsset(
    List<Map<String, dynamic>> assets,
    bool Function(String name) matcher,
  ) {
    for (final asset in assets) {
      final name = asset['name'] as String? ?? '';
      if (matcher(name)) return asset;
    }
    return null;
  }

  String _sha256Hex(File file) {
    ProcessResult result;
    if (Platform.isWindows) {
      result = Process.runSync('certutil', ['-hashfile', file.path, 'SHA256']);
      if (result.exitCode != 0) {
        throw Exception('certutil failed');
      }
      final lines = (result.stdout as String)
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      if (lines.length < 2) {
        throw Exception('certutil output malformed');
      }
      return lines[1].replaceAll(' ', '').toLowerCase();
    }

    result = Process.runSync('sha256sum', [file.path]);
    if (result.exitCode != 0) {
      throw Exception('sha256sum failed');
    }
    return (result.stdout as String).split(' ').first.trim().toLowerCase();
  }

  bool _isNewerVersion(String latest, String current) {
    try {
      final latestParts = latest.split('.').map(int.parse).toList();
      final currentParts = current.split('.').map(int.parse).toList();
      for (var i = 0; i < 3; i++) {
        final l = i < latestParts.length ? latestParts[i] : 0;
        final c = i < currentParts.length ? currentParts[i] : 0;
        if (l > c) return true;
        if (l < c) return false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  String _friendlyError(String error) {
    if (error.contains('SocketException')) return 'No internet connection';
    if (error.contains('HandshakeException')) return 'Network security error';
    if (error.contains('Updater helper not found')) {
      return 'This build does not include the updater helper yet';
    }
    if (error.contains('AppImage')) {
      return 'Linux auto-update needs the packaged AppImage build';
    }
    return 'Something went wrong — try again';
  }

  void _log(String message, {bool error = false}) {
    _logService.addLine(
      'hub',
      message,
      level: error ? LogLevel.error : LogLevel.info,
    );
  }

  void dispose() {
    _status.close();
    _releaseTarget.close();
  }
}

class _ReleaseTarget {
  final String version;
  final String downloadUrl;
  final String assetName;
  final _UpdatePackageType packageType;
  final String? sha256;

  const _ReleaseTarget({
    required this.version,
    required this.downloadUrl,
    required this.assetName,
    required this.packageType,
    this.sha256,
  });
}
