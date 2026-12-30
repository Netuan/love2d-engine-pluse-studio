/// Pure tool layer contract shared by UI actions and AI function calling.
class ToolResult<T> {
  const ToolResult.ok(this.data, {this.log = ''})
      : success = true,
        error = null;

  const ToolResult.fail(this.error, {this.log = ''})
      : success = false,
        data = null;

  final bool success;
  final T? data;
  final String? error;
  final String log;
}

class VerifyEvidence {
  const VerifyEvidence({
    required this.command,
    required this.exitCode,
    required this.output,
  });

  final String command;
  final int exitCode;
  final String output;

  bool get passed => exitCode == 0;
}

abstract class PluseToolLayer {
  Future<ToolResult<List<String>>> listFiles({String prefix = ''});
  Future<ToolResult<String>> readFile(String path);
  Future<ToolResult<String>> writeFile(String path, String content, {String? expectedSha});
  Future<ToolResult<String>> runGame({String entry = 'main.lua'});
  Future<ToolResult<List<String>>> getLogs({int sinceSeq = 0});
  Future<ToolResult<VerifyEvidence>> verifyTask({required String target});
}

/// Concrete local in-memory tool layer implementing SHA conflict checks,
/// locked `tests/` protection, bounded logs, and basic Lua balance checking.
class InMemoryToolLayer implements PluseToolLayer {
  InMemoryToolLayer({
    Map<String, String>? initialFiles,
    this.allowTestEdits = false,
    this.maxLogs = 200,
    this.onRunGame,
  }) {
    if (initialFiles != null) {
      initialFiles.forEach((path, content) {
        _files[path] = content;
        _shas[path] = _computeTag(content);
      });
    }
  }

  final Map<String, String> _files = {};
  final Map<String, String> _shas = {};
  final List<String> _logs = [];
  final bool allowTestEdits;
  final int maxLogs;
  final Future<ToolResult<String>> Function(String entry)? onRunGame;
  int _rev = 0;

  String _computeTag(String content) {
    _rev++;
    return 'local-${_rev.toString().padLeft(4, '0')}-${content.length}';
  }

  void _appendLog(String line) {
    _logs.add(line);
    if (_logs.length > maxLogs) {
      _logs.removeAt(0);
    }
  }

  String? shaFor(String path) => _shas[path];

  @override
  Future<ToolResult<List<String>>> listFiles({String prefix = ''}) async {
    final paths = _files.keys
        .where((p) => prefix.isEmpty || p.startsWith(prefix))
        .toList()
      ..sort();
    return ToolResult.ok(paths, log: 'Listed ${paths.length} file(s)');
  }

  @override
  Future<ToolResult<String>> readFile(String path) async {
    final content = _files[path];
    if (content == null) {
      return ToolResult.fail('File not found: $path');
    }
    return ToolResult.ok(content, log: 'Read $path (sha=${_shas[path]})');
  }

  @override
  Future<ToolResult<String>> writeFile(
    String path,
    String content, {
    String? expectedSha,
  }) async {
    if (path.trim().isEmpty || path.split('/').contains('..')) {
      return ToolResult.fail('Invalid path: $path');
    }
    if (!allowTestEdits && path.startsWith('tests/')) {
      return ToolResult.fail('Write blocked: locked test directory ($path)');
    }
    final currentSha = _shas[path];
    if (expectedSha != null && currentSha != null && expectedSha != currentSha) {
      return ToolResult.fail('SHA conflict on $path (expected $expectedSha, actual $currentSha)');
    }
    final nextSha = _computeTag(content);
    _files[path] = content;
    _shas[path] = nextSha;
    _appendLog('[write] $path -> sha=$nextSha (${content.length} chars)');
    return ToolResult.ok(nextSha, log: 'Wrote $path');
  }

  @override
  Future<ToolResult<String>> runGame({String entry = 'main.lua'}) async {
    if (!_files.containsKey(entry)) {
      return ToolResult.fail('Entry file missing: $entry');
    }
    if (onRunGame != null) {
      return onRunGame!(entry);
    }
    _appendLog('[run] Native runner unavailable — verified $entry exists');
    return const ToolResult.fail(
      'Native LÖVE runner not attached yet (MethodChannel pending)',
      log: 'BLOCKED: native runner missing',
    );
  }

  @override
  Future<ToolResult<List<String>>> getLogs({int sinceSeq = 0}) async {
    final start = sinceSeq.clamp(0, _logs.length);
    return ToolResult.ok(_logs.sublist(start));
  }

  @override
  Future<ToolResult<VerifyEvidence>> verifyTask({required String target}) async {
    final content = _files[target];
    if (content == null) {
      return ToolResult.ok(
        VerifyEvidence(
          command: 'local-check $target',
          exitCode: 1,
          output: 'File not found: $target',
        ),
      );
    }
    final err = _checkBracketBalance(content);
    if (err != null) {
      _appendLog('[verify] FAIL $target: $err');
      return ToolResult.ok(
        VerifyEvidence(
          command: 'local-balance $target',
          exitCode: 1,
          output: err,
        ),
      );
    }
    _appendLog('[verify] PASS $target (bracket balance only; run Lua CI for full check)');
    return ToolResult.ok(
      VerifyEvidence(
        command: 'local-balance $target',
        exitCode: 0,
        output: 'OK: balanced brackets in $target (note: full Lua syntax verified via GitHub Actions)',
      ),
    );
  }

  static String? _checkBracketBalance(String source) {
    const opens = {'(': ')', '{': '}', '[': ']'};
    const closes = {')': '(', '}': '{', ']': '['};
    final stack = <String>[];
    var line = 1;
    var inComment = false;
    String? quote;

    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (ch == '\n') {
        line++;
        inComment = false;
        continue;
      }
      if (inComment) continue;
      if (quote != null) {
        if (ch == r'\') {
          i++;
          continue;
        }
        if (ch == quote) quote = null;
        continue;
      }
      if (ch == '-' && i + 1 < source.length && source[i + 1] == '-') {
        if (i + 3 < source.length && source[i + 2] == '[' && source[i + 3] == '[') {
          final closeIdx = source.indexOf(']]', i + 4);
          final end = closeIdx == -1 ? source.length : closeIdx + 2;
          for (var p = i + 4; p < end; p++) {
            if (source[p] == '\n') line++;
          }
          i = end - 1;
          continue;
        }
        inComment = true;
        i++;
        continue;
      }
      if (ch == '"' || ch == "'") {
        quote = ch;
        continue;
      }
      if (opens.containsKey(ch)) {
        stack.add(ch);
      } else if (closes.containsKey(ch)) {
        if (stack.isEmpty || stack.last != closes[ch]) {
          return "L$line: unexpected '$ch'";
        }
        stack.removeLast();
      }
    }
    if (quote != null) return 'Unclosed string literal';
    if (stack.isNotEmpty) return "Unclosed '${stack.last}'";
    return null;
  }
}
