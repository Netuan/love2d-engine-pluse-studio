import 'dart:convert';
import 'package:http/http.dart' as http;

class GitHubFileContent {
  const GitHubFileContent({
    required this.path,
    required this.content,
    required this.sha,
  });

  final String path;
  final String content;
  final String sha;
}

class CheckRunSummary {
  const CheckRunSummary({
    required this.name,
    required this.status,
    required this.conclusion,
    this.htmlUrl,
  });

  final String name;
  final String status;
  final String? conclusion;
  final String? htmlUrl;

  bool get passed => status == 'completed' && conclusion == 'success';
}

class PresenceRecord {
  const PresenceRecord({
    required this.login,
    required this.file,
    required this.editing,
    required this.tsEpochSec,
  });

  final String login;
  final String file;
  final bool editing;
  final int tsEpochSec;

  bool isOnline({int nowEpochSec = 0, int timeoutSec = 40}) {
    final now = nowEpochSec == 0
        ? DateTime.now().millisecondsSinceEpoch ~/ 1000
        : nowEpochSec;
    return (now - tsEpochSec) <= timeoutSec;
  }

  Map<String, dynamic> toJson() => {
        'file': file,
        'editing': editing,
        'ts': tsEpochSec,
      };

  factory PresenceRecord.fromJson(String login, Map<String, dynamic> json) {
    final rawTs = json['ts'];
    final ts = rawTs is int
        ? rawTs
        : (rawTs is num ? rawTs.toInt() : 0);
    return PresenceRecord(
      login: login,
      file: (json['file'] ?? '') as String,
      editing: (json['editing'] ?? false) as bool,
      tsEpochSec: ts,
    );
  }
}

class GitHubConflictException implements Exception {
  const GitHubConflictException(this.path, this.expectedSha);

  final String path;
  final String expectedSha;

  @override
  String toString() => 'SHA conflict on $path (expected $expectedSha)';
}

/// GitHub-only backend client: Contents API (SHA checked), presence ETag polling, Actions check runs.
class GitHubService {
  GitHubService({
    required String Function() tokenProvider,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  })  : _tokenProvider = tokenProvider,
        _client = client ?? http.Client();

  final String Function() _tokenProvider;
  final http.Client _client;
  final Duration timeout;
  final Map<String, String> _etags = {};

  Map<String, String> _headers({String? ifNoneMatch}) {
    final token = _tokenProvider();
    return {
      'Accept': 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (ifNoneMatch != null) 'If-None-Match': ifNoneMatch,
    };
  }

  Future<List<String>> listFiles({
    required String owner,
    required String repo,
    String ref = 'main',
    String prefix = '',
  }) async {
    final uri = Uri.https(
      'api.github.com',
      '/repos/$owner/$repo/git/trees/$ref',
      {'recursive': '1'},
    );
    final res = await _client.get(uri, headers: _headers()).timeout(timeout);
    if (res.statusCode != 200) {
      throw Exception('GitHub listFiles failed (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final tree = data['tree'] as List<dynamic>? ?? const [];
    final paths = <String>[];
    for (final entry in tree) {
      if (entry is! Map) continue;
      if (entry['type'] != 'blob') continue;
      final path = entry['path'];
      if (path is String && (prefix.isEmpty || path.startsWith(prefix))) {
        paths.add(path);
      }
    }
    paths.sort();
    return paths;
  }

  Future<GitHubFileContent> readFile({
    required String owner,
    required String repo,
    required String path,
    String ref = 'main',
  }) async {
    final uri = Uri.https('api.github.com', '/repos/$owner/$repo/contents/$path', {'ref': ref});
    final res = await _client.get(uri, headers: _headers()).timeout(timeout);
    if (res.statusCode != 200) {
      throw Exception('GitHub readFile failed (${res.statusCode}): $path');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = (data['content'] as String).replaceAll('\n', '');
    return GitHubFileContent(
      path: path,
      content: utf8.decode(base64Decode(raw)),
      sha: data['sha'] as String,
    );
  }

  Future<String> writeFile({
    required String owner,
    required String repo,
    required String path,
    required String content,
    required String commitMessage,
    String? sha,
    String branch = 'main',
  }) async {
    final uri = Uri.https('api.github.com', '/repos/$owner/$repo/contents/$path');
    final body = <String, dynamic>{
      'message': commitMessage,
      'content': base64Encode(utf8.encode(content)),
      'branch': branch,
      if (sha != null) 'sha': sha,
    };
    final res = await _client
        .put(
          uri,
          headers: {..._headers(), 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(timeout);
    if (res.statusCode == 409) {
      throw GitHubConflictException(path, sha ?? 'none');
    }
    if (res.statusCode == 422) {
      throw Exception('GitHub writeFile rejected (422, missing/invalid sha?): $path');
    }
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('GitHub writeFile failed (${res.statusCode}): $path');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data['content'] as Map<String, dynamic>)['sha'] as String;
  }

  /// Publishes current editing presence to `presence/<login>.json` on branch `presence`.
  Future<String> writePresence({
    required String owner,
    required String repo,
    required PresenceRecord record,
    String? sha,
    String branch = 'presence',
  }) async {
    final path = 'presence/${record.login}.json';
    final jsonText = jsonEncode(record.toJson());
    return writeFile(
      owner: owner,
      repo: repo,
      path: path,
      content: '$jsonText\n',
      commitMessage: '[presence] ${record.login} -> ${record.file}',
      sha: sha,
      branch: branch,
    );
  }

  /// Returns null when HTTP 304 Not Modified is received (saves rate-limit quota).
  Future<PresenceRecord?> pollPresence({
    required String owner,
    required String repo,
    required String login,
    String branch = 'presence',
  }) async {
    final key = '$owner/$repo/$branch/$login';
    final uri = Uri.https(
      'api.github.com',
      '/repos/$owner/$repo/contents/presence/$login.json',
      {'ref': branch},
    );
    final res = await _client
        .get(uri, headers: _headers(ifNoneMatch: _etags[key]))
        .timeout(timeout);
    if (res.statusCode == 304) return null;
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw Exception('Presence poll failed (${res.statusCode})');
    }
    final etag = res.headers['etag'];
    if (etag != null) _etags[key] = etag;
    final wrapper = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = (wrapper['content'] as String).replaceAll('\n', '');
    final decoded = jsonDecode(utf8.decode(base64Decode(raw))) as Map<String, dynamic>;
    return PresenceRecord.fromJson(login, decoded);
  }

  Future<List<CheckRunSummary>> getCheckRuns({
    required String owner,
    required String repo,
    String ref = 'main',
  }) async {
    final uri = Uri.https('api.github.com', '/repos/$owner/$repo/commits/$ref/check-runs');
    final res = await _client.get(uri, headers: _headers()).timeout(timeout);
    if (res.statusCode != 200) {
      throw Exception('GitHub check-runs failed (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final runs = data['check_runs'] as List<dynamic>? ?? const [];
    return runs.whereType<Map<dynamic, dynamic>>().map((run) {
      return CheckRunSummary(
        name: (run['name'] ?? '') as String,
        status: (run['status'] ?? '') as String,
        conclusion: run['conclusion'] as String?,
        htmlUrl: run['html_url'] as String?,
      );
    }).toList(growable: false);
  }

  void close() {
    _client.close();
  }
}
