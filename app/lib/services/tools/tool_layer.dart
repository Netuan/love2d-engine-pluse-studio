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
