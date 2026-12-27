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

  factory PresenceRecord.fromJson(String login, Map<String, dynamic> json) {
    return PresenceRecord(
      login: login,
      file: (json['file'] ?? '') as String,
      editing: (json['editing'] ?? false) as bool,
      tsEpochSec: (json['ts'] ?? 0) as int,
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
  })  : _tokenProvider = tokenProvider,
        _client = client ?? http.Client();

  final String Function() _tokenProvider;
  final http.Client _client;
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

  Future<GitHubFileContent> readFile({
    required String owner,
    required String repo,
    required String path,
    String ref = 'main',
  }) async {
    final uri = Uri.https('api.github.com', '/repos/$owner/$repo/contents/$path', {'ref': ref});
    final res = await _client.get(uri, headers: _headers());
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
    final res = await _client.put(
      uri,
      headers: {..._headers(), 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode == 409) {
      throw GitHubConflictException(path, sha ?? 'none');
    }
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('GitHub writeFile failed (${res.statusCode}): $path');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data['content'] as Map<String, dynamic>)['sha'] as String;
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
    final res = await _client.get(uri, headers: _headers(ifNoneMatch: _etags[key]));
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
}
