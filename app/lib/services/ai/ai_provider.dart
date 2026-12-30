import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Chat message in OpenAI chat-completions format.
class AiMessage {
  const AiMessage({required this.role, required this.content});

  final String role;
  final String content;

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

/// Non-streaming completion response (normalized across OpenAI-compatible providers).
class AiResponse {
  const AiResponse({
    required this.content,
    required this.model,
    this.promptTokens = 0,
    this.completionTokens = 0,
    this.rateLimitRemaining,
    this.rateLimitLimit,
    this.finishReason,
  });

  final String content;
  final String model;
  final int promptTokens;
  final int completionTokens;
  final int? rateLimitRemaining;
  final int? rateLimitLimit;
  final String? finishReason;

  int get totalTokens => promptTokens + completionTokens;
}

/// One streamed delta from a chat completion (SSE `data:` frame).
class AiStreamChunk {
  const AiStreamChunk({
    required this.delta,
    this.model,
    this.done = false,
    this.promptTokens,
    this.completionTokens,
    this.finishReason,
  });

  final String delta;
  final String? model;
  final bool done;
  final int? promptTokens;
  final int? completionTokens;
  final String? finishReason;

  int? get totalTokens =>
      promptTokens == null && completionTokens == null
          ? null
          : (promptTokens ?? 0) + (completionTokens ?? 0);
}

/// Model entry returned by an OpenAI-compatible `/models` endpoint.
class AiModelInfo {
  const AiModelInfo({
    required this.id,
    this.name,
    this.contextLength,
    this.isFree = false,
  });

  final String id;
  final String? name;
  final int? contextLength;
  final bool isFree;
}

class AiProviderException implements Exception {
  const AiProviderException(this.message, {this.statusCode, this.body});

  final String message;
  final int? statusCode;
  final String? body;

  @override
  String toString() => 'AiProviderException($statusCode): $message';
}

/// Provider adapter so Pluse Studio can use OpenRouter or any OpenAI-compatible BYOK backend.
/// GitHub Models was retired on 2026-07-30 and is no longer implemented.
abstract class AiProvider {
  String get name;
  String get baseUrl;

  Future<AiResponse> chat({
    required String model,
    required List<AiMessage> messages,
    int maxTokens = 1024,
    double? temperature,
  });

  Stream<AiStreamChunk> streamChat({
    required String model,
    required List<AiMessage> messages,
    int maxTokens = 1024,
    double? temperature,
  });

  Future<List<AiModelInfo>> listModels();

  void close();
}

/// Built-in presets for the single OpenAI-compatible adapter.
/// OpenRouter is the default (chosen 27/12/2026); the rest are BYOK presets sharing the same wire protocol.
class AiPreset {
  const AiPreset({
    required this.id,
    required this.label,
    required this.baseUrl,
    this.requiresKey = true,
    this.extraHeaders = const {},
  });

  final String id;
  final String label;
  final String baseUrl;
  final bool requiresKey;
  final Map<String, String> extraHeaders;

  static const openrouter = AiPreset(
    id: 'openrouter',
    label: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
    extraHeaders: {
      'HTTP-Referer': 'https://pluse.studio',
      'X-Title': 'Pluse Studio',
    },
  );
  static const gemini = AiPreset(
    id: 'gemini',
    label: 'Google Gemini (BYOK)',
    baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai',
  );
  static const openai = AiPreset(
    id: 'openai',
    label: 'OpenAI (BYOK)',
    baseUrl: 'https://api.openai.com/v1',
  );
  static const deepseek = AiPreset(
    id: 'deepseek',
    label: 'DeepSeek (BYOK)',
    baseUrl: 'https://api.deepseek.com/v1',
  );
  static const groq = AiPreset(
    id: 'groq',
    label: 'Groq (BYOK)',
    baseUrl: 'https://api.groq.com/openai/v1',
  );
  static const ollama = AiPreset(
    id: 'ollama',
    label: 'Ollama (local)',
    baseUrl: 'http://10.0.2.2:11434/v1',
    requiresKey: false,
  );
  static const custom = AiPreset(
    id: 'custom',
    label: 'Custom (OpenAI-compatible)',
    baseUrl: '',
    requiresKey: false,
  );

  static const List<AiPreset> all = [
    openrouter,
    gemini,
    openai,
    deepseek,
    groq,
    ollama,
    custom,
  ];

  static AiPreset byId(String id) {
    return all.firstWhere((p) => p.id == id, orElse: () => custom);
  }
}

/// Single OpenAI-compatible client for OpenRouter, Gemini/OpenAI/DeepSeek/Groq (BYOK) and Ollama/custom servers.
class OpenAiCompatibleProvider implements AiProvider {
  OpenAiCompatibleProvider({
    required this.preset,
    required String Function() apiKeyProvider,
    String? baseUrlOverride,
    http.Client? client,
    this.timeout = const Duration(seconds: 90),
  })  : _apiKeyProvider = apiKeyProvider,
        _baseUrl = _normalizeBaseUrl(baseUrlOverride ?? preset.baseUrl),
        _client = client ?? http.Client();

  final AiPreset preset;
  final String Function() _apiKeyProvider;
  final String _baseUrl;
  final http.Client _client;
  final Duration timeout;
  bool _closed = false;

  @override
  String get name => preset.label;

  @override
  String get baseUrl => _baseUrl;

  static String _normalizeBaseUrl(String raw) {
    var url = raw.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  Map<String, String> _headers({required bool stream}) {
    final key = _apiKeyProvider().trim();
    if (preset.requiresKey && key.isEmpty) {
      throw AiProviderException('API key is required for ${preset.label}.');
    }
    return {
      'Content-Type': 'application/json',
      'Accept': stream ? 'text/event-stream' : 'application/json',
      if (key.isNotEmpty) 'Authorization': 'Bearer $key',
      ...preset.extraHeaders,
    };
  }

  Uri _uri(String path) {
    if (_baseUrl.isEmpty) {
      throw AiProviderException('Missing base URL for ${preset.label}.');
    }
    try {
      final parsed = Uri.parse('$_baseUrl$path');
      if (!parsed.hasScheme || parsed.host.isEmpty) {
        throw AiProviderException('Invalid base URL for ${preset.label}: $_baseUrl');
      }
      return parsed;
    } on FormatException catch (e) {
      throw AiProviderException('Invalid base URL for ${preset.label}: ${e.message}');
    }
  }

  Map<String, dynamic> _requestBody({
    required String model,
    required List<AiMessage> messages,
    required int maxTokens,
    double? temperature,
    bool stream = false,
  }) {
    return {
      'model': model,
      'messages': messages.map((m) => m.toJson()).toList(growable: false),
      'max_tokens': maxTokens,
      if (temperature != null) 'temperature': temperature,
      if (stream) 'stream': true,
    };
  }

  @override
  Future<AiResponse> chat({
    required String model,
    required List<AiMessage> messages,
    int maxTokens = 1024,
    double? temperature,
  }) async {
    _ensureOpen();
    final res = await _client
        .post(
          _uri('/chat/completions'),
          headers: _headers(stream: false),
          body: jsonEncode(_requestBody(
            model: model,
            messages: messages,
            maxTokens: maxTokens,
            temperature: temperature,
          )),
        )
        .timeout(timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw _errorFrom(res.statusCode, res.body);
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) {
      throw const AiProviderException('Unexpected response format from provider.');
    }
    final choices = decoded['choices'] as List<dynamic>? ?? const [];
    final first = choices.isNotEmpty && choices.first is Map<String, dynamic>
        ? choices.first as Map<String, dynamic>
        : const <String, dynamic>{};
    final message = first['message'] is Map<String, dynamic>
        ? first['message'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final usage = decoded['usage'] is Map<String, dynamic>
        ? decoded['usage'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return AiResponse(
      content: _contentText(message['content']),
      model: (decoded['model'] as String?) ?? model,
      promptTokens: _asInt(usage['prompt_tokens']),
      completionTokens: _asInt(usage['completion_tokens']),
      finishReason: first['finish_reason'] as String?,
      rateLimitRemaining: int.tryParse(
        res.headers['x-ratelimit-remaining-requests'] ??
            res.headers['x-ratelimit-remaining'] ??
            '',
      ),
      rateLimitLimit: int.tryParse(
        res.headers['x-ratelimit-limit-requests'] ??
            res.headers['x-ratelimit-limit'] ??
            '',
      ),
    );
  }

  @override
  Stream<AiStreamChunk> streamChat({
    required String model,
    required List<AiMessage> messages,
    int maxTokens = 1024,
    double? temperature,
  }) async* {
    _ensureOpen();
    final request = http.Request('POST', _uri('/chat/completions'));
    request.headers.addAll(_headers(stream: true));
    request.body = jsonEncode(_requestBody(
      model: model,
      messages: messages,
      maxTokens: maxTokens,
      temperature: temperature,
      stream: true,
    ));
    final response = await _client.send(request).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final body = await response.stream.bytesToString();
      throw _errorFrom(response.statusCode, body);
    }
    await for (final line in response.stream
        .timeout(timeout)
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith(':') || !trimmed.startsWith('data:')) {
        continue;
      }
      final payload = trimmed.substring(5).trim();
      if (payload == '[DONE]') {
        yield const AiStreamChunk(delta: '', done: true);
        return;
      }
      Object? decoded;
      try {
        decoded = jsonDecode(payload);
      } on FormatException {
        continue;
      }
      if (decoded is! Map<String, dynamic>) continue;
      final choices = decoded['choices'] as List<dynamic>? ?? const [];
      final choice = choices.isNotEmpty && choices.first is Map<String, dynamic>
          ? choices.first as Map<String, dynamic>
          : null;
      final deltaMap = choice?['delta'] is Map<String, dynamic>
          ? choice!['delta'] as Map<String, dynamic>
          : const <String, dynamic>{};
      final usage = decoded['usage'] is Map<String, dynamic>
          ? decoded['usage'] as Map<String, dynamic>
          : null;
      final content = _contentText(deltaMap['content']);
      final finishReason = choice?['finish_reason'] as String?;
      if (content.isEmpty && finishReason == null && usage == null) continue;
      yield AiStreamChunk(
        delta: content,
        model: decoded['model'] as String?,
        finishReason: finishReason,
        promptTokens: usage == null ? null : _nullableInt(usage['prompt_tokens']),
        completionTokens: usage == null ? null : _nullableInt(usage['completion_tokens']),
      );
    }
    yield const AiStreamChunk(delta: '', done: true);
  }

  @override
  Future<List<AiModelInfo>> listModels() async {
    _ensureOpen();
    final res = await _client
        .get(_uri('/models'), headers: _headers(stream: false))
        .timeout(timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw _errorFrom(res.statusCode, res.body);
    }
    final decoded = jsonDecode(res.body);
    final rawList = decoded is Map<String, dynamic> ? decoded['data'] : decoded;
    final list = rawList is List ? rawList : const [];
    final models = <AiModelInfo>[];
    for (final entry in list) {
      if (entry is! Map) continue;
      final id = entry['id'];
      if (id is! String || id.isEmpty) continue;
      int? contextLength;
      final ctxRaw = entry['context_length'] ??
          entry['context_window'] ??
          entry['max_context_length'];
      if (ctxRaw is int) {
        contextLength = ctxRaw;
      } else if (ctxRaw is num) {
        contextLength = ctxRaw.toInt();
      }
      var isFree = id.endsWith(':free');
      final pricing = entry['pricing'];
      if (pricing is Map) {
        final prompt = pricing['prompt'];
        final completion = pricing['completion'];
        final promptNum = prompt is String
            ? double.tryParse(prompt)
            : (prompt is num ? prompt.toDouble() : null);
        final completionNum = completion is String
            ? double.tryParse(completion)
            : (completion is num ? completion.toDouble() : null);
        if (promptNum != null && completionNum != null) {
          isFree = promptNum == 0 && completionNum == 0;
        }
      }
      final nameRaw = entry['name'];
      models.add(AiModelInfo(
        id: id,
        name: nameRaw is String ? nameRaw : null,
        contextLength: contextLength,
        isFree: isFree,
      ));
    }
    models.sort((a, b) => a.id.compareTo(b.id));
    return models;
  }

  void _ensureOpen() {
    if (_closed) {
      throw const AiProviderException('Provider has been closed.');
    }
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _client.close();
  }

  AiProviderException _errorFrom(int status, String body) {
    var detail = body;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map && err['message'] is String) {
          detail = err['message'] as String;
        } else if (err is String) {
          detail = err;
        } else if (decoded['message'] is String) {
          detail = decoded['message'] as String;
        }
      }
    } on FormatException {
      // Keep the raw response body.
    }
    if (detail.length > 500) detail = detail.substring(0, 500);
    return AiProviderException(
      '${preset.label} request failed ($status): $detail',
      statusCode: status,
      body: body,
    );
  }

  static int _asInt(Object? value) =>
      value is int ? value : (value is num ? value.toInt() : 0);

  static int? _nullableInt(Object? value) =>
      value is int ? value : (value is num ? value.toInt() : null);

  static String _contentText(Object? value) {
    if (value is String) return value;
    if (value is List) {
      final buf = StringBuffer();
      for (final part in value) {
        if (part is String) {
          buf.write(part);
        } else if (part is Map && part['text'] is String) {
          buf.write(part['text'] as String);
        }
      }
      return buf.toString();
    }
    return '';
  }
}

/// Factory helpers used by the app/UI layer.
class AiProviders {
  static OpenAiCompatibleProvider openAiCompatible({
    String presetId = 'openrouter',
    required String Function() apiKeyProvider,
    String? baseUrlOverride,
    http.Client? client,
  }) {
    final preset = AiPreset.byId(presetId);
    final baseUrl = baseUrlOverride ?? preset.baseUrl;
    if (baseUrl.trim().isEmpty) {
      throw AiProviderException(
        'Preset "${preset.id}" requires a custom base URL.',
      );
    }
    return OpenAiCompatibleProvider(
      preset: preset,
      apiKeyProvider: apiKeyProvider,
      baseUrlOverride: baseUrl,
      client: client,
    );
  }
}
