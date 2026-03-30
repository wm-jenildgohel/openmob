import 'dart:convert';
import 'dart:io';

import 'package:rxdart/rxdart.dart';

import '../models/test_result.dart';
import '../models/test_script.dart';
import 'action_service.dart';
import 'device_manager.dart';
import 'log_service.dart';
import 'recording_service.dart';
import 'screenshot_service.dart';
import 'ui_tree_service.dart';

class TestRunnerService {
  final ActionService _actionService;
  final ScreenshotService _screenshotService;
  final DeviceManager _deviceManager;
  final LogService _logService;
  final RecordingService _recordingService;
  final UiTreeService? _uiTree;

  TestRunnerService(
    this._actionService,
    this._screenshotService,
    this._deviceManager,
    this._logService, {
    required RecordingService recordingService,
    UiTreeService? uiTree,
  })  : _recordingService = recordingService,
        _uiTree = uiTree {
    _loadScriptsFromDisk();
    _loadResultsFromDisk();
  }

  final _scripts = BehaviorSubject<List<TestScript>>.seeded([]);
  final _results = BehaviorSubject<List<TestResult>>.seeded([]);
  final _currentRun = BehaviorSubject<TestResult?>.seeded(null);

  ValueStream<List<TestScript>> get scripts$ => _scripts.stream;
  ValueStream<List<TestResult>> get results$ => _results.stream;
  ValueStream<TestResult?> get currentRun$ => _currentRun.stream;

  void addScript(TestScript script) {
    _scripts.add([..._scripts.value, script]);
    _saveScriptsToDisk();
  }

  void removeScript(String id) {
    _scripts.add(_scripts.value.where((s) => s.id != id).toList());
    _saveScriptsToDisk();
  }

  TestScript? getScript(String id) {
    try {
      return _scripts.value.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<TestResult> runScript(String scriptId) async {
    final script = getScript(scriptId);
    if (script == null) {
      throw Exception('Test script not found: $scriptId');
    }

    final device = _deviceManager.getDevice(script.deviceId);
    if (device == null && script.flutterTestPath == null) {
      throw Exception('Device not found: ${script.deviceId}');
    }

    _logService.addLine('test', 'Starting test: ${script.name}');

    if (script.flutterTestPath != null) {
      return _runFlutterTest(script);
    }

    return _runSteps(script);
  }

  Future<TestResult> _runSteps(TestScript script) async {
    final sw = Stopwatch()..start();
    final startedAt = DateTime.now();
    final stepResults = <StepResult>[];
    TestRecordingEvidence? recordingEvidence;

    var result = TestResult(
      scriptId: script.id,
      scriptName: script.name,
      status: TestStatus.running,
      totalDurationMs: 0,
      startedAt: startedAt,
    );
    _currentRun.add(result);

    var hasFailed = false;
    final activeRecording = await _startEvidenceRecording(script);

    try {
      for (var i = 0; i < script.steps.length; i++) {
        final step = script.steps[i];
        final stepSw = Stopwatch()..start();
        String? screenshotB64;
        Map<String, dynamic>? assertResult;
        bool success = true;
        String? stepError;
        final stepLabel = step.description ?? step.action;

        _recordingService.addEvent(
          script.deviceId,
          'step_start',
          'Step ${i + 1}: $stepLabel',
        );

        _logService.addLine(
          'test',
          'Step ${i + 1}/${script.steps.length}: $stepLabel',
        );

        try {
          final actionResult = await _executeAction(script.deviceId, step);
          if (!actionResult.success) {
            success = false;
            stepError = actionResult.error;
          }
        } catch (e) {
          success = false;
          stepError = e.toString();
        }

        // Run assertion if present and action succeeded
        if (success && step.assertion != null) {
          try {
            assertResult = await _runAssertion(script.deviceId, step.assertion!);
            if (assertResult['passed'] != true) {
              success = false;
              stepError =
                  assertResult['error'] as String? ?? 'Assertion failed';
            }
          } catch (e) {
            success = false;
            stepError = 'Assertion error: $e';
          }
        }

        // Capture screenshot on failure
        if (!success) {
          hasFailed = true;
          _recordingService.addEvent(
            script.deviceId,
            'step_failed',
            'Step ${i + 1} failed: ${stepError ?? 'Unknown error'}',
          );
          try {
            final screenshot =
                await _screenshotService.captureScreenshot(script.deviceId);
            screenshotB64 = screenshot.base64;
          } catch (_) {
            // Screenshot capture failed -- continue without it
          }
        } else {
          _recordingService.addEvent(
            script.deviceId,
            'step_passed',
            'Step ${i + 1} passed: $stepLabel',
          );
        }

        stepSw.stop();
        stepResults.add(StepResult(
          stepIndex: i,
          action: step.action,
          success: success,
          error: stepError,
          durationMs: stepSw.elapsedMilliseconds,
          screenshotBase64: screenshotB64,
          assertionResult: assertResult,
        ));

        // Update current run
        result = result.copyWith(
          steps: List.of(stepResults),
          totalDurationMs: sw.elapsedMilliseconds,
        );
        _currentRun.add(result);

        if (!success) {
          _logService.addLine(
            'test',
            'Step ${i + 1} FAILED: $stepError',
            level: LogLevel.error,
          );
          break;
        }

        _logService.addLine('test', 'Step ${i + 1} PASSED');
      }
    } finally {
      recordingEvidence = await _stopEvidenceRecording(script, activeRecording);
    }

    sw.stop();
    final finalResult = result.copyWith(
      status: hasFailed ? TestStatus.failed : TestStatus.passed,
      totalDurationMs: sw.elapsedMilliseconds,
      completedAt: DateTime.now(),
      recording: recordingEvidence,
    );

    _results.add([..._results.value, finalResult]);
    _currentRun.add(null);
    _saveResultsToDisk();

    _logService.addLine(
      'test',
      'Test "${script.name}" ${finalResult.status.name}: '
          '${finalResult.passedCount}/${finalResult.steps.length} steps passed '
          'in ${finalResult.totalDurationMs}ms',
    );

    return finalResult;
  }

  Future<({bool success, String? error})> _executeAction(
    String deviceId,
    TestStep step,
  ) async {
    final p = step.params;

    switch (step.action) {
      case 'tap':
        if (p.containsKey('index') && p['index'] != null) {
          final r = await _actionService.tapElement(
            deviceId,
            (p['index'] as num).toInt(),
          );
          return (success: r.success, error: r.error);
        }
        final x = p['x'];
        final y = p['y'];
        if (x == null || y == null) {
          return (
            success: false,
            error: 'Tap requires either index or x,y coordinates'
          );
        }
        final r = await _actionService.tap(
          deviceId,
          (x as num).toInt(),
          (y as num).toInt(),
        );
        return (success: r.success, error: r.error);

      case 'swipe':
        int x1, y1, x2, y2;
        if (p.containsKey('direction') && p['direction'] != null) {
          // Convert direction to center-screen swipe coordinates
          const cx = 540, cy = 960;
          const dist = 400;
          switch (p['direction'] as String) {
            case 'up':
              x1 = cx;
              y1 = cy + dist;
              x2 = cx;
              y2 = cy - dist;
            case 'down':
              x1 = cx;
              y1 = cy - dist;
              x2 = cx;
              y2 = cy + dist;
            case 'left':
              x1 = cx + dist;
              y1 = cy;
              x2 = cx - dist;
              y2 = cy;
            case 'right':
              x1 = cx - dist;
              y1 = cy;
              x2 = cx + dist;
              y2 = cy;
            default:
              return (
                success: false,
                error: 'Unknown direction: ${p['direction']}'
              );
          }
        } else {
          final sx1 = p['x1'], sy1 = p['y1'], sx2 = p['x2'], sy2 = p['y2'];
          if (sx1 == null || sy1 == null || sx2 == null || sy2 == null) {
            return (
              success: false,
              error: 'Swipe requires direction or x1,y1,x2,y2 coordinates'
            );
          }
          x1 = (sx1 as num).toInt();
          y1 = (sy1 as num).toInt();
          x2 = (sx2 as num).toInt();
          y2 = (sy2 as num).toInt();
        }
        final sr = await _actionService.swipe(
          deviceId,
          x1,
          y1,
          x2,
          y2,
          durationMs: (p['duration'] as num?)?.toInt() ?? 300,
        );
        return (success: sr.success, error: sr.error);

      case 'type_text':
        final text = p['text'];
        if (text == null || (text as String).isEmpty) {
          return (success: false, error: 'type_text requires a text parameter');
        }
        final submit = p['submit'] == true;
        final tr = await _actionService.typeText(
          deviceId,
          text,
          submit: submit,
        );
        return (success: tr.success, error: tr.error);

      case 'press_key':
        final keyCode = p['keyCode'] ?? p['key_code'];
        if (keyCode == null) {
          return (
            success: false,
            error: 'press_key requires a keyCode or key_code parameter',
          );
        }
        final kr = await _actionService.pressKey(
          deviceId,
          (keyCode as num).toInt(),
        );
        return (success: kr.success, error: kr.error);

      case 'launch_app':
        final r = await _actionService.launchApp(
          deviceId,
          p['package'] as String,
        );
        return (success: r.success, error: r.error);

      case 'terminate_app':
        final r = await _actionService.terminateApp(
          deviceId,
          p['package'] as String,
        );
        return (success: r.success, error: r.error);

      case 'open_url':
        final r = await _actionService.openUrl(
          deviceId,
          p['url'] as String,
        );
        return (success: r.success, error: r.error);

      case 'go_home':
        final r = await _actionService.goHome(deviceId);
        return (success: r.success, error: r.error);

      case 'gesture':
        final r = await _actionService.gesture(
          deviceId,
          p['type'] as String,
          Map<String, dynamic>.from(p)..remove('type'),
        );
        return (success: r.success, error: r.error);

      case 'wait':
        final ms = (p['duration'] as num?)?.toInt() ?? 1000;
        await Future.delayed(Duration(milliseconds: ms));
        return (success: true, error: null);

      default:
        return (success: false, error: 'Unknown action: ${step.action}');
    }
  }

  Future<Map<String, dynamic>> _runAssertion(
    String deviceId,
    Map<String, dynamic> assertion,
  ) async {
    final type = assertion['type'] as String?;

    switch (type) {
      case 'element_exists':
        if (_uiTree == null) {
          return {'passed': false, 'error': 'UiTreeService not available'};
        }
        final index = _asInt(assertion['index']);
        if (index == null) {
          final nodes = await _uiTree.getUiTree(deviceId);
          final match = _findMatchingNode(nodes, assertion);
          return {
            'passed': match != null,
            'type': 'element_exists',
            if (match != null) 'index': match.index,
            if (match == null)
              'error': 'No matching element found for assertion',
          };
        }
        final nodes = await _uiTree.getUiTree(deviceId);
        final found = nodes.any((n) => n.index == index);
        return {
          'passed': found,
          'type': 'element_exists',
          'index': index,
          if (!found) 'error': 'Element at index $index not found',
        };

      case 'element_text':
        if (_uiTree == null) {
          return {'passed': false, 'error': 'UiTreeService not available'};
        }
        final nodes = await _uiTree.getUiTree(deviceId);
        final index = _asInt(assertion['index']);
        final expected =
            (assertion['expected'] ?? assertion['text']) as String?;
        if (expected == null || expected.isEmpty) {
          return {
            'passed': false,
            'error':
                'element_text requires expected text via assertion.expected or assertion.text',
          };
        }
        final match = index != null
            ? _findNodeByIndex(nodes, index)
            : _findMatchingNode(nodes, assertion);
        if (match == null) {
          return {
            'passed': false,
            'type': 'element_text',
            'error': index != null
                ? 'Element at index $index not found'
                : 'No matching element found for text assertion',
          };
        }
        final actual = _stringValueForAssertion(match, assertion);
        final contains = assertion['contains'] == true;
        final passed =
            contains ? actual.contains(expected) : actual == expected;
        return {
          'passed': passed,
          'type': 'element_text',
          'expected': expected,
          'actual': actual,
          if (!passed)
            'error': contains
                ? 'Expected text containing "$expected" but got "$actual"'
                : 'Expected "$expected" but got "$actual"',
        };

      case 'screenshot_match':
        // Capture screenshot for comparison -- store it in result
        try {
          final screenshot =
              await _screenshotService.captureScreenshot(deviceId);
          return {
            'passed': true,
            'type': 'screenshot_match',
            'screenshot_base64': screenshot.base64,
            'note': 'Screenshot captured for visual comparison',
          };
        } catch (e) {
          return {
            'passed': false,
            'type': 'screenshot_match',
            'error': 'Screenshot capture failed: $e',
          };
        }

      case 'none':
      case null:
        return {'passed': true, 'type': 'none'};

      default:
        return {'passed': false, 'error': 'Unknown assertion type: $type'};
    }
  }

  int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  String _stringValueForAssertion(
    dynamic node,
    Map<String, dynamic> assertion,
  ) {
    final field = (assertion['field'] as String?)?.trim();
    return switch (field) {
      'resource_id' => node.resourceId,
      'content_desc' => node.contentDesc,
      'class_name' => node.className,
      _ => node.text,
    };
  }

  dynamic _findMatchingNode(
    List<dynamic> nodes,
    Map<String, dynamic> assertion,
  ) {
    final text = (assertion['text'] as String?)?.toLowerCase();
    final resourceId = (assertion['resource_id'] as String?)?.toLowerCase();
    final contentDesc = (assertion['content_desc'] as String?)?.toLowerCase();
    final className = (assertion['class_name'] as String?)?.toLowerCase();

    for (final node in nodes) {
      if (text != null &&
          text.isNotEmpty &&
          !node.text.toLowerCase().contains(text) &&
          !node.contentDesc.toLowerCase().contains(text)) {
        continue;
      }
      if (resourceId != null &&
          resourceId.isNotEmpty &&
          !node.resourceId.toLowerCase().contains(resourceId)) {
        continue;
      }
      if (contentDesc != null &&
          contentDesc.isNotEmpty &&
          !node.contentDesc.toLowerCase().contains(contentDesc)) {
        continue;
      }
      if (className != null &&
          className.isNotEmpty &&
          !node.className.toLowerCase().contains(className)) {
        continue;
      }
      return node;
    }
    return null;
  }

  dynamic _findNodeByIndex(List<dynamic> nodes, int index) {
    for (final node in nodes) {
      if (node.index == index) return node;
    }
    return null;
  }

  Future<TestResult> _runFlutterTest(TestScript script) async {
    final sw = Stopwatch()..start();
    final startedAt = DateTime.now();

    var result = TestResult(
      scriptId: script.id,
      scriptName: script.name,
      status: TestStatus.running,
      totalDurationMs: 0,
      startedAt: startedAt,
    );
    _currentRun.add(result);
    final activeRecording = await _startEvidenceRecording(script);
    TestRecordingEvidence? recordingEvidence;

    _logService.addLine(
      'test',
      'Running flutter test: ${script.flutterTestPath}',
    );

    // Resolve project root by walking up to find pubspec.yaml
    final projectRoot = _resolveProjectRoot();
    if (projectRoot == null) {
      recordingEvidence = await _stopEvidenceRecording(script, activeRecording);
      sw.stop();
      final failResult = result.copyWith(
        status: TestStatus.error,
        steps: [
          StepResult(
            stepIndex: 0,
            action: 'flutter_test',
            success: false,
            error: 'Could not find project root (no pubspec.yaml found)',
            durationMs: sw.elapsedMilliseconds,
          ),
        ],
        totalDurationMs: sw.elapsedMilliseconds,
        completedAt: DateTime.now(),
        recording: recordingEvidence,
      );
      _results.add([..._results.value, failResult]);
      _currentRun.add(null);
      _saveResultsToDisk();
      return failResult;
    }

    final testPath = script.flutterTestPath!;
    final isIntegration =
        testPath.contains('drive') || testPath.contains('integration');

    final args = <String>[];
    if (isIntegration) {
      args.addAll(['drive', '--target', testPath]);
      if (script.deviceId.isNotEmpty) {
        args.addAll(['-d', script.deviceId]);
      }
    } else {
      args.addAll(['test', testPath]);
    }

    final outputBuffer = StringBuffer();
    int exitCode = -1;

    try {
      _recordingService.addEvent(
        script.deviceId,
        'flutter_test_start',
        'Started flutter test: ${script.flutterTestPath}',
      );
      final process = await Process.start(
        'flutter',
        args,
        workingDirectory: projectRoot,
      );

      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        outputBuffer.writeln(line);
        _logService.addLine('flutter_test', line);
      });

      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        outputBuffer.writeln(line);
        _logService.addLine('flutter_test', line, level: LogLevel.error);
      });

      exitCode = await process.exitCode;
    } catch (e) {
      outputBuffer.writeln('Process error: $e');
      _recordingService.addEvent(
        script.deviceId,
        'flutter_test_error',
        'Flutter test process error: $e',
      );
    } finally {
      recordingEvidence = await _stopEvidenceRecording(script, activeRecording);
    }

    sw.stop();
    final success = exitCode == 0;
    final stepResult = StepResult(
      stepIndex: 0,
      action: 'flutter_test',
      success: success,
      error: success ? null : 'Flutter test exited with code $exitCode',
      durationMs: sw.elapsedMilliseconds,
    );

    final finalResult = result.copyWith(
      status: success ? TestStatus.passed : TestStatus.failed,
      steps: [stepResult],
      totalDurationMs: sw.elapsedMilliseconds,
      completedAt: DateTime.now(),
      recording: recordingEvidence,
    );

    _results.add([..._results.value, finalResult]);
    _currentRun.add(null);
    _saveResultsToDisk();

    _logService.addLine(
      'test',
      'Flutter test "${script.name}" ${finalResult.status.name} '
          'in ${finalResult.totalDurationMs}ms',
    );

    return finalResult;
  }

  String? _resolveProjectRoot() {
    var dir = Directory.current;
    for (var i = 0; i < 5; i++) {
      if (File('${dir.path}${Platform.pathSeparator}pubspec.yaml')
          .existsSync()) {
        return dir.path;
      }
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return null;
  }

  Future<Recording?> _startEvidenceRecording(TestScript script) async {
    if (script.deviceId.isEmpty) {
      return null;
    }

    try {
      final recording = await _recordingService.startRecording(
        script.deviceId,
        format: 'mp4',
        maxDurationSeconds: 180,
        includeAudio: false,
        videoBitrate: '4M',
      );
      _recordingService.addEvent(
        script.deviceId,
        'test_start',
        'Started test recording for "${script.name}"',
      );
      _logService.addLine(
        'test',
        'Recording QA evidence to ${recording.filePath}',
      );
      return recording;
    } catch (e) {
      _logService.addLine(
        'test',
        'Could not start test recording: $e',
        level: LogLevel.warning,
      );
      return null;
    }
  }

  Future<TestRecordingEvidence?> _stopEvidenceRecording(
    TestScript script,
    Recording? recording,
  ) async {
    if (recording == null) return null;

    try {
      _recordingService.addEvent(
        script.deviceId,
        'test_end',
        'Finished test recording for "${script.name}"',
      );
      final stopped = await _recordingService.stopRecording(
        script.deviceId,
        recordingId: recording.id,
      );
      return TestRecordingEvidence(
        id: stopped.id,
        filePath: stopped.filePath,
        backend: stopped.backend,
        format: stopped.format,
      );
    } catch (e) {
      _logService.addLine(
        'test',
        'Could not finalize test recording: $e',
        level: LogLevel.warning,
      );
      return TestRecordingEvidence(
        id: recording.id,
        filePath: recording.filePath,
        backend: recording.backend,
        format: recording.format,
      );
    }
  }

  // ─── Persistence ───

  String get _dataDir {
    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        '.';
    final dir = '$home/.openmob/data';
    Directory(dir).createSync(recursive: true);
    return dir;
  }

  void _loadScriptsFromDisk() {
    try {
      final f = File('$_dataDir/test_scripts.json');
      if (f.existsSync()) {
        final data = jsonDecode(f.readAsStringSync()) as List<dynamic>;
        final scripts = data
            .map((e) => TestScript.fromJson(e as Map<String, dynamic>))
            .toList();
        _scripts.add(scripts);
      }
    } catch (_) {
      // Corrupt file — start fresh
    }
  }

  void _saveScriptsToDisk() {
    try {
      final data = _scripts.value.map((s) => s.toJson()).toList();
      File('$_dataDir/test_scripts.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(data),
      );
    } catch (_) {
      // Disk write failed — non-critical
    }
  }

  void _loadResultsFromDisk() {
    try {
      final f = File('$_dataDir/test_results.json');
      if (f.existsSync()) {
        final data = jsonDecode(f.readAsStringSync()) as List<dynamic>;
        final results = data
            .map((e) => TestResult.fromJson(e as Map<String, dynamic>))
            .toList();
        _results.add(results);
      }
    } catch (_) {
      // Corrupt file — start fresh
    }
  }

  void _saveResultsToDisk() {
    try {
      // Only keep last 100 results
      final toSave = _results.value.take(100).toList();
      final data = toSave.map((r) => r.toJson()).toList();
      File('$_dataDir/test_results.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(data),
      );
    } catch (_) {
      // Disk write failed — non-critical
    }
  }

  void dispose() {
    _saveScriptsToDisk();
    _saveResultsToDisk();
    _scripts.close();
    _results.close();
    _currentRun.close();
  }
}
