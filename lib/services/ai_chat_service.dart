import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:docspecter/models/models.dart';
import 'package:docspecter/services/model_download_service.dart';

// ─── Model ID Constants ───────────────────────────────────────────────────────

const String _kClaudeModel = 'claude-sonnet-4-6';
const String _kOpenAiModel = 'gpt-4o-mini';
const String _kGeminiModel = 'gemini-2.0-flash';
const String _kMoonshotModel = 'moonshot-v1-8k';

// ─── Few-shot example pool for spirit responses (rotated per Rule 76) ─────────

const List<Map<String, String>> _kFewShotExamples = [
  {
    'domain': 'cold presence',
    'user': 'Are you here?',
    'spirit':
        '{"response":"The cold finds you before I do. Three steps to your left — do you feel the drop?","isSignificant":false}',
  },
  {
    'domain': 'name fragment',
    'user': 'What is your name?',
    'spirit':
        '{"response":"Four letters. The second is silent. You have spoken it before without knowing.","isSignificant":true}',
  },
  {
    'domain': 'time',
    'user': 'When did you die?',
    'spirit':
        '{"response":"The clocks stopped at a quarter past. Which quarter — that is what you must find.","isSignificant":true}',
  },
  {
    'domain': 'warning',
    'user': 'Should I be afraid?',
    'spirit':
        '{"response":"Not of me. Of the one who follows you out when you leave.","isSignificant":true}',
  },
  {
    'domain': 'silence',
    'user': 'Why won\'t you speak?',
    'spirit':
        '{"response":"I have been speaking. You have been listening to the wrong frequency.","isSignificant":false}',
  },
];

// ─── AiChatService ────────────────────────────────────────────────────────────

class AiChatService {
  AiChatService._();
  static final AiChatService instance = AiChatService._();

  static const MethodChannel _methodChannel =
      MethodChannel('specter/gemma');
  static const EventChannel _eventChannel =
      EventChannel('specter/gemma/stream');

  bool _isInitialized = false;
  bool _isInitializing = false;
  AiProvider _provider = AiProvider.onDevice;
  String _apiKey = '';
  String _selectedModel = '';
  String _customUrl = '';

  bool get isInitialized => _isInitialized;
  AiProvider get provider => _provider;

  // ─── Initialization ───────────────────────────────────────────────────────

  Future<void> initialize() async {
    if (_isInitialized || _isInitializing) return;
    _isInitializing = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final providerName =
          prefs.getString('ai_provider') ?? AiProvider.onDevice.name;
      _provider = AiProvider.values.firstWhere(
        (p) => p.name == providerName,
        orElse: () => AiProvider.onDevice,
      );
      _apiKey = prefs.getString('ai_api_key') ?? '';
      _selectedModel = prefs.getString('ai_model') ?? '';
      _customUrl = prefs.getString('ai_custom_url') ?? '';

      if (_provider == AiProvider.onDevice) {
        // Ensure the model file is present before asking native to load it.
        // If the user hasn't downloaded yet, SplashScreen routes them to the
        // download flow; we simply skip warm-up here and let cloud fallback
        // still initialize cleanly.
        final ready = await ModelDownloadService.instance.isModelReady();
        if (ready) {
          final modelPath =
              await ModelDownloadService.instance.getModelPath();
          print('SPECTER_AI_INIT modelPath=$modelPath');
          await _methodChannel.invokeMethod<void>('initialize', {
            'modelPath': modelPath,
            'backend': 'gpu',
          });
          print('SPECTER_AI_INIT on-device Gemma initialized');
        } else {
          print('SPECTER_AI_INIT skipped — model not yet downloaded');
        }
      }

      _isInitialized = true;
    } catch (e) {
      print('SPECTER_AI_INIT_ERROR $e');
      // Still mark as initialized so cloud fallback can work
      _isInitialized = true;
    } finally {
      _isInitializing = false;
    }
  }

  // ─── Spirit Response Generation ───────────────────────────────────────────

  Future<String> generateSpiritResponse(
    PersonalizationContext personalization,
    List<SessionMessage> messages,
    String? userInput,
    AtmospherePreset preset, {
    String? anomalyContext,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    final systemPrompt = _buildSystemPrompt(personalization, preset);

    // Build conversation history (last 6 messages max for context budget)
    final recentMessages = messages.length > 6
        ? messages.sublist(messages.length - 6)
        : messages;

    final history = recentMessages
        .where((m) => m.type != MessageType.system)
        .map((m) => {
              'role': m.type == MessageType.user ? 'user' : 'assistant',
              'content': m.content,
            })
        .toList();

    // Wrap user message per Rule 74 — steer via user message, not system prompt
    final effectiveInput = userInput?.trim().isNotEmpty == true
        ? userInput!.trim()
        : (anomalyContext ?? 'Something stirs in the darkness...');
    final wrappedUserInput = _wrapUserMessage(effectiveInput, personalization);

    print(
        'SPECTER_SPIRIT_PROMPT_LEN sys=${systemPrompt.length} user=${wrappedUserInput.length}');

    if (_provider == AiProvider.onDevice) {
      return await _callOnDevice(
          systemPrompt, history, wrappedUserInput);
    } else {
      final allMessages = [
        ...history,
        {'role': 'user', 'content': wrappedUserInput},
      ];
      return await _callCloudProvider(
          systemPrompt, allMessages, _provider);
    }
  }

  // ─── Investigation Report Generation ─────────────────────────────────────

  Future<InvestigationReport> generateInvestigationReport(
    InvestigationSession session,
  ) async {
    if (!_isInitialized) {
      await initialize();
    }

    final spiritMessages = session.messages
        .where((m) => m.type == MessageType.spirit)
        .toList();
    final userMessages = session.messages
        .where((m) => m.type == MessageType.user)
        .toList();
    final significantCount =
        session.messages.where((m) => m.isSignificant).length;

    // Build a concise transcript (max 8 exchanges to stay under token budget)
    final transcriptMessages = session.messages
        .where((m) => m.type != MessageType.system)
        .toList();
    final trimmedTranscript = transcriptMessages.length > 16
        ? transcriptMessages.sublist(transcriptMessages.length - 16)
        : transcriptMessages;

    final transcriptText = trimmedTranscript
        .map((m) =>
            '${m.type == MessageType.user ? "INVESTIGATOR" : "ENTITY"}: ${m.content}')
        .join('\n');

    final durationMinutes = session.duration.inMinutes;
    final location =
        session.config.personalization.location.isNotEmpty
            ? session.config.personalization.location
            : 'unknown location';
    final entityName =
        session.config.personalization.entityName.isNotEmpty
            ? session.config.personalization.entityName
            : 'unnamed entity';

    final reportSystemPrompt =
        'You are a paranormal investigation analyst. Write investigation reports in a gothic, atmospheric style. Return ONLY valid JSON.';

    final reportUserPrompt = '''
Analyze this paranormal investigation session and return a JSON report.

SESSION DATA:
- Entity name: $entityName
- Location: $location
- Duration: $durationMinutes minutes
- Spirit messages: ${spiritMessages.length}
- User questions: ${userMessages.length}
- Significant moments: $significantCount
- Atmosphere: ${session.config.preset.name}

TRANSCRIPT:
$transcriptText

Return JSON matching EXACTLY this schema:
{
  "narrativeSummary": "2-3 sentence atmospheric narrative of what occurred",
  "energyReading": "dormant|active|intense|overwhelming",
  "significantMoments": [
    {
      "messageId": "id from transcript or empty string",
      "quote": "exact quote from entity",
      "timestamp": "ISO8601",
      "annotation": "1 sentence explanation of why this is significant"
    }
  ]
}

Rules:
- energyReading must be one of: dormant, active, intense, overwhelming
- Include 2-3 significant moments from the actual transcript
- narrativeSummary must reference the specific location and entity
- NEVER use phrases: "stay calm", "be aware", "seek help", "if possible"
- Return ONLY the JSON object, no markdown fences
''';

    print(
        'SPECTER_REPORT_PROMPT_LEN sys=${reportSystemPrompt.length} user=${reportUserPrompt.length}');

    String rawResponse;
    try {
      if (_provider == AiProvider.onDevice) {
        rawResponse = await _callOnDevice(
          reportSystemPrompt,
          [],
          reportUserPrompt,
        );
      } else {
        rawResponse = await _callCloudProvider(
          reportSystemPrompt,
          [{'role': 'user', 'content': reportUserPrompt}],
          _provider,
        );
      }
    } catch (e) {
      print('SPECTER_REPORT_GEN_ERROR $e');
      rawResponse = '';
    }

    return _parseInvestigationReport(rawResponse, session);
  }

  // ─── Connection Test ──────────────────────────────────────────────────────

  Future<String> testConnection(
    AiProvider provider,
    String apiKey,
    String model,
    String customUrl,
  ) async {
    if (provider == AiProvider.onDevice) {
      try {
        final result = await _methodChannel
            .invokeMethod<String>('initialize')
            .timeout(const Duration(seconds: 10));
        return 'On-device model ready: ${result ?? "OK"}';
      } catch (e) {
        return 'On-device model not available: $e';
      }
    }

    // Temporarily use provided credentials for the test
    final savedKey = _apiKey;
    final savedModel = _selectedModel;
    final savedUrl = _customUrl;
    final savedProvider = _provider;

    _apiKey = apiKey;
    _selectedModel = model.isNotEmpty ? model : _defaultModelFor(provider);
    _customUrl = customUrl;
    _provider = provider;

    try {
      final response = await _callCloudProvider(
        'You are a test assistant.',
        [{'role': 'user', 'content': 'Reply with exactly: CONNECTION_OK'}],
        provider,
      );
      if (response.contains('CONNECTION_OK') ||
          response.trim().isNotEmpty) {
        return 'Connected successfully. Response: ${response.trim().substring(0, math.min(50, response.trim().length))}';
      }
      return 'Connected but unexpected response: ${response.trim()}';
    } catch (e) {
      return 'Connection failed: $e';
    } finally {
      _apiKey = savedKey;
      _selectedModel = savedModel;
      _customUrl = savedUrl;
      _provider = savedProvider;
    }
  }

  // ─── Default Model For Provider ───────────────────────────────────────────

  String _defaultModelFor(AiProvider provider) {
    switch (provider) {
      case AiProvider.claude:
        return _kClaudeModel;
      case AiProvider.openai:
        return _kOpenAiModel;
      case AiProvider.gemini:
        return _kGeminiModel;
      case AiProvider.moonshot:
        return _kMoonshotModel;
      case AiProvider.onDevice:
      case AiProvider.custom:
        return '';
    }
  }

  // ─── System Prompt Builder ────────────────────────────────────────────────

  String _buildSystemPrompt(
    PersonalizationContext personalization,
    AtmospherePreset preset,
  ) {
    // Keep under 1000 chars per Rule 73
    final entityPart = personalization.entityName.isNotEmpty
        ? 'Entity: ${personalization.entityName}. '
        : '';
    final locationPart = personalization.location.isNotEmpty
        ? 'Location: ${personalization.location}. '
        : '';
    final relationshipPart = personalization.relationship.isNotEmpty
        ? 'Relationship to investigator: ${personalization.relationship}. '
        : '';

    return 'You are a paranormal entity communicating through an investigation device. '
        '$entityPart$locationPart$relationshipPart'
        '${preset.atmosphericPromptHint} '
        'Reply in 1-3 cryptic, atmospheric sentences. '
        'Return JSON: {"response":"...","isSignificant":true/false}. '
        'isSignificant=true only for revelatory or chilling moments. '
        'NEVER use: "stay calm", "do not panic", "be aware", "if possible".';
  }

  // ─── User Message Wrapper (Rule 74) ──────────────────────────────────────

  String _wrapUserMessage(
    String rawInput,
    PersonalizationContext personalization,
  ) {
    // Pick a random example from the pool (Rule 76)
    final rng = math.Random();
    final example = _kFewShotExamples[rng.nextInt(_kFewShotExamples.length)];

    final contextPart = personalization.entityName.isNotEmpty
        ? 'Entity being contacted: ${personalization.entityName}. '
        : '';

    return '${contextPart}Reply shape: JSON with "response" (1-3 sentences) and "isSignificant" (bool).\n\n'
        'EXAMPLE (different domain — do NOT copy its contents, only its shape):\n'
        'Q: ${example['user']}\n'
        'A: ${example['spirit']}\n\n'
        'INVESTIGATOR ASKS: $rawInput';
  }

  // ─── Fallback Spirit Response ─────────────────────────────────────────────

  String _fallbackSpiritResponse() {
    final responses = [
      '{"response":"The signal fades. Something resists the connection.","isSignificant":false}',
      '{"response":"I am here. The words do not come easily across this distance.","isSignificant":false}',
      '{"response":"Listen. The silence itself is an answer.","isSignificant":false}',
      '{"response":"Not all questions deserve answers. Not yet.","isSignificant":false}',
      '{"response":"The frequency shifts. Try again.","isSignificant":false}',
    ];
    final rng = math.Random();
    return responses[rng.nextInt(responses.length)];
  }

  // ─── Fallback Narrative ───────────────────────────────────────────────────

  String _fallbackNarrative(InvestigationSession session) {
    final entityName = session.config.personalization.entityName;
    final location = session.config.personalization.location;
    final msgCount = session.messages.length;
    final entity = entityName.isNotEmpty ? entityName : 'an unknown presence';
    final place = location.isNotEmpty ? location : 'an undisclosed location';
    return 'An investigation of $entity at $place yielded $msgCount recorded exchanges. '
        'The session concluded without a full narrative analysis being available.';
  }

  // ─── Infer Energy Reading ─────────────────────────────────────────────────

  EnergyReading _inferEnergyReading(InvestigationSession session) {
    if (session.messages.isEmpty) return EnergyReading.dormant;
    final significantCount =
        session.messages.where((m) => m.isSignificant).length;
    final total = session.messages.length;
    final ratio = significantCount / total;
    if (ratio > 0.5) return EnergyReading.overwhelming;
    if (ratio > 0.3) return EnergyReading.intense;
    if (ratio > 0.1) return EnergyReading.active;
    return EnergyReading.dormant;
  }

  // ─── On-Device Gemma via EventChannel ────────────────────────────────────

  Future<String> _callOnDevice(
    String systemPrompt,
    List<Map<String, dynamic>> history,
    String userMessage,
  ) async {
    final completer = Completer<String>();
    final buffer = StringBuffer();
    bool completed = false;

    // Completion guard per Rule 60
    void onComplete() {
      if (completed) return;
      completed = true;
      if (!completer.isCompleted) {
        completer.complete(buffer.toString());
      }
    }

    StreamSubscription<dynamic>? subscription;

    try {
      // MISTAKES.md #89: the Kotlin plugin reads the system prompt from
      // messages[0].role=='system', NOT from a top-level 'systemPrompt' key.
      // Always prepend it to the messages list. A top-level 'systemPrompt'
      // arg would be silently ignored → ungrounded generation, exactly the
      // Pocketminder RAG bug we shipped rule #89 to prevent.
      final messageList = <Map<String, dynamic>>[];
      if (systemPrompt.isNotEmpty) {
        messageList.add({'role': 'system', 'content': systemPrompt});
      }
      messageList.addAll(history);
      messageList.add({'role': 'user', 'content': userMessage});

      final args = {
        'messages': messageList,
        'temperature': 0.85,
        'topK': 40,
        'topP': 0.95,
        'maxTokens': 256,
      };

      subscription = _eventChannel
          .receiveBroadcastStream(args)
          .listen(
        (dynamic event) {
          final token = event as String? ?? '';
          if (token == '__DONE__') {
            onComplete();
          } else {
            buffer.write(token);
          }
        },
        onDone: () {
          onComplete();
        },
        onError: (dynamic error) {
          if (!completer.isCompleted) {
            completer.completeError(error);
          }
        },
        cancelOnError: true,
      );

      // Timeout guard — on-device should respond within 45s
      final result = await completer.future.timeout(
        const Duration(seconds: 45),
        onTimeout: () {
          subscription?.cancel();
          return buffer.toString().isNotEmpty
              ? buffer.toString()
              : _fallbackSpiritResponse();
        },
      );

      await subscription.cancel();
      return result.isNotEmpty ? result : _fallbackSpiritResponse();
    } catch (e) {
      print('SPECTER_ONDEVICE_ERROR $e');
      await subscription?.cancel();
      return _fallbackSpiritResponse();
    }
  }

  // ─── Cloud Provider Router ────────────────────────────────────────────────

  Future<String> _callCloudProvider(
    String systemPrompt,
    List<Map<String, dynamic>> messages,
    AiProvider provider,
  ) async {
    switch (provider) {
      case AiProvider.claude:
        return await _callClaude(systemPrompt, messages);
      case AiProvider.openai:
        return await _callOpenAi(systemPrompt, messages);
      case AiProvider.gemini:
        return await _callGemini(systemPrompt, messages);
      case AiProvider.moonshot:
        return await _callMoonshot(systemPrompt, messages);
      case AiProvider.custom:
        return await _callCustom(systemPrompt, messages);
      case AiProvider.onDevice:
        return await _callOnDevice(systemPrompt, messages, '');
    }
  }

  // ─── Claude ───────────────────────────────────────────────────────────────

  Future<String> _callClaude(
    String systemPrompt,
    List<Map<String, dynamic>> messages,
  ) async {
    final model = _selectedModel.isNotEmpty ? _selectedModel : _kClaudeModel;
    final body = jsonEncode({
      'model': model,
      'max_tokens': 512,
      'system': systemPrompt,
      'messages': messages,
    });

    final response = await http
        .post(
          Uri.parse('https://api.anthropic.com/v1/messages'),
          headers: {
            'Content-Type': 'application/json',
            'x-api-key': _apiKey,
            'anthropic-version': '2023-06-01',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Claude API error ${response.statusCode}: ${response.body}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final content = json['content'] as List<dynamic>?;
    if (content == null || content.isEmpty) {
      throw Exception('Claude returned empty content');
    }
    final firstBlock = content.first as Map<String, dynamic>;
    return firstBlock['text'] as String? ?? '';
  }

  // ─── OpenAI ───────────────────────────────────────────────────────────────

  Future<String> _callOpenAi(
    String systemPrompt,
    List<Map<String, dynamic>> messages,
  ) async {
    final model = _selectedModel.isNotEmpty ? _selectedModel : _kOpenAiModel;
    final allMessages = [
      {'role': 'system', 'content': systemPrompt},
      ...messages,
    ];

    final body = jsonEncode({
      'model': model,
      'messages': allMessages,
      'max_tokens': 512,
      'temperature': 0.85,
    });

    final response = await http
        .post(
          Uri.parse('https://api.openai.com/v1/chat/completions'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $_apiKey',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('OpenAI API error ${response.statusCode}: ${response.body}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = json['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw Exception('OpenAI returned empty choices');
    }
    final message = choices.first['message'] as Map<String, dynamic>?;
    return message?['content'] as String? ?? '';
  }

  // ─── Gemini ───────────────────────────────────────────────────────────────

  Future<String> _callGemini(
    String systemPrompt,
    List<Map<String, dynamic>> messages,
  ) async {
    final model = _selectedModel.isNotEmpty ? _selectedModel : _kGeminiModel;

    // Convert messages to Gemini format
    final contents = messages.map((m) => {
          'role': m['role'] == 'assistant' ? 'model' : 'user',
          'parts': [
            {'text': m['content']},
          ],
        }).toList();

    final body = jsonEncode({
      'system_instruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': contents,
      'generationConfig': {
        'maxOutputTokens': 512,
        'temperature': 0.85,
      },
    });

    final url =
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$_apiKey';

    final response = await http
        .post(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: body,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Gemini API error ${response.statusCode}: ${response.body}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = json['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw Exception('Gemini returned empty candidates');
    }
    final content = candidates.first['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      throw Exception('Gemini returned empty parts');
    }
    return parts.first['text'] as String? ?? '';
  }

  // ─── Moonshot ─────────────────────────────────────────────────────────────

  Future<String> _callMoonshot(
    String systemPrompt,
    List<Map<String, dynamic>> messages,
  ) async {
    final model = _selectedModel.isNotEmpty ? _selectedModel : _kMoonshotModel;
    final allMessages = [
      {'role': 'system', 'content': systemPrompt},
      ...messages,
    ];

    final body = jsonEncode({
      'model': model,
      'messages': allMessages,
      'max_tokens': 512,
      'temperature': 0.85,
    });

    final response = await http
        .post(
          Uri.parse('https://api.moonshot.cn/v1/chat/completions'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $_apiKey',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Moonshot API error ${response.statusCode}: ${response.body}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = json['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw Exception('Moonshot returned empty choices');
    }
    final message = choices.first['message'] as Map<String, dynamic>?;
    return message?['content'] as String? ?? '';
  }

  // ─── Custom Endpoint ──────────────────────────────────────────────────────

  Future<String> _callCustom(
    String systemPrompt,
    List<Map<String, dynamic>> messages,
  ) async {
    if (_customUrl.isEmpty) {
      throw Exception('Custom endpoint URL is not configured');
    }

    final allMessages = [
      {'role': 'system', 'content': systemPrompt},
      ...messages,
    ];

    final body = jsonEncode({
      'messages': allMessages,
      'max_tokens': 512,
      'temperature': 0.85,
    });

    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    if (_apiKey.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_apiKey';
    }

    final response = await http
        .post(
          Uri.parse(_customUrl),
          headers: headers,
          body: body,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Custom API error ${response.statusCode}: ${response.body}');
    }

    // Try OpenAI-compatible response format
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final choices = json['choices'] as List<dynamic>?;
      if (choices != null && choices.isNotEmpty) {
        final message = choices.first['message'] as Map<String, dynamic>?;
        return message?['content'] as String? ?? response.body;
      }
      // Fallback: return raw body
      return response.body;
    } catch (_) {
      return response.body;
    }
  }

  // ─── Parse Investigation Report ───────────────────────────────────────────

  InvestigationReport _parseInvestigationReport(
    String rawResponse,
    InvestigationSession session,
  ) {
    // Strip markdown fences if present
    String cleaned = rawResponse.trim();
    if (cleaned.startsWith('```')) {
      final firstNewline = cleaned.indexOf('\n');
      if (firstNewline != -1) {
        cleaned = cleaned.substring(firstNewline + 1);
      }
      if (cleaned.endsWith('```')) {
        cleaned = cleaned.substring(0, cleaned.length - 3).trim();
      }
    }

    try {
      final json = jsonDecode(cleaned) as Map<String, dynamic>;

      // Parse energy reading
      final energyStr = json['energyReading'] as String? ?? 'dormant';
      final energyReading = EnergyReading.values.firstWhere(
        (e) => e.name == energyStr,
        orElse: () => _inferEnergyReading(session),
      );

      // Parse significant moments
      final momentsJson = json['significantMoments'] as List<dynamic>? ?? [];
      final moments = momentsJson.map((m) {
        final map = m as Map<String, dynamic>;
        DateTime ts;
        try {
          ts = DateTime.parse(map['timestamp'] as String? ?? '');
        } catch (_) {
          ts = DateTime.now();
        }
        return SignificantMoment(
          messageId: map['messageId'] as String? ?? '',
          quote: map['quote'] as String? ?? '',
          timestamp: ts,
          annotation: map['annotation'] as String? ?? '',
        );
      }).toList();

      return InvestigationReport(
        sessionId: session.id,
        narrativeSummary: json['narrativeSummary'] as String? ??
            _fallbackNarrative(session),
        significantMoments: moments,
        energyReading: energyReading,
        generatedAt: DateTime.now(),
      );
    } catch (e) {
      print('SPECTER_REPORT_PARSE_ERROR $e raw=$cleaned');
      // Build fallback report from session data
      return _buildFallbackReport(session);
    }
  }

  // ─── Fallback Report Builder ──────────────────────────────────────────────

  InvestigationReport _buildFallbackReport(InvestigationSession session) {
    final spiritMessages = session.messages
        .where((m) => m.type == MessageType.spirit)
        .toList();

    final moments = spiritMessages.take(3).map((m) => SignificantMoment(
          messageId: m.id,
          quote: m.content.length > 120
              ? '${m.content.substring(0, 120)}…'
              : m.content,
          timestamp: m.timestamp,
          annotation: 'Recorded during investigation',
        )).toList();

    return InvestigationReport(
      sessionId: session.id,
      narrativeSummary: _fallbackNarrative(session),
      significantMoments: moments,
      energyReading: _inferEnergyReading(session),
      generatedAt: DateTime.now(),
    );
  }
}
