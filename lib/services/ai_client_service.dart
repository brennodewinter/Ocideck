import 'package:ai_client/ai_client.dart';
import 'package:network_guard/network_guard.dart';

import '../models/ai_settings.dart';
import '../platform/platform_features.dart';
import 'ai_request.dart';
import 'ai_security_gate.dart';

export 'package:network_guard/network_guard.dart'
    show
        AiHttpResult,
        AiHttpTransport,
        AiRequestException,
        PinnedAiHttpTransport;

/// The shared AI client. Given [settings], the consent facts, and an optional
/// API key, it gates every request through [AiSecurityGate] and only then hands
/// it to the (injectable) transport. Consumers call [suggest]; the settings UI
/// calls [testConnection].
class AiClientService {
  AiClientService({
    required this.settings,
    required this.hasOutboundConsent,
    this.apiKey,
    AiHttpTransport? transport,
    bool? isWeb,
  }) : _client = OpenAiClient(
         transport: transport ?? const PinnedAiHttpTransport(),
       ),
       _isWeb = isWeb ?? isWebPlatform;

  final AiSettings settings;
  final bool hasOutboundConsent;
  final String? apiKey;
  final OpenAiClient _client;
  final bool _isWeb;

  /// The gate decision for the current settings/consent — exposed so the UI can
  /// explain why a test is unavailable without sending anything.
  AiGateDecision gate() => AiSecurityGate.evaluate(
    settings,
    hasOutboundConsent: hasOutboundConsent,
    cloudConfirmed: settings.cloudConfirmed,
    isWeb: _isWeb,
  );

  /// POST a chat completion. Throws [AiGateException] when the gate refuses
  /// (never touching the network) or [AiRequestException] on a transport error.
  Future<AiChatResponse> chat(AiChatRequest request) async {
    final allow = _allowOrThrow();
    try {
      return await _client.completeChat(
        allow: allow,
        request: request,
        headers: _headers(),
      );
    } on OpenAiStatusException catch (error) {
      throw AiRequestException(error.message);
    } on OpenAiResponseException catch (error) {
      throw AiRequestException(error.message);
    }
  }

  /// Grounded, per-field suggestion scaffolding (AI_ASSIST §4). A consumer
  /// passes its own [context] (its user's facts) and a per-field [instruction];
  /// this frames both with the shared guardrails at low temperature and returns
  /// the draft text (possibly empty — meaning "no suggestion").
  Future<String> suggest({
    required String context,
    required String instruction,
    int maxTokens = 400,
  }) async {
    final request = AiChatRequest(
      model: settings.model,
      maxTokens: maxTokens,
      messages: [
        AiMessage.text(AiRole.system, AiPrompts.systemGuardrail),
        AiMessage.text(
          AiRole.user,
          '${AiPrompts.groundedContext(context)}\n\n$instruction\n\n'
          '${AiPrompts.blankIfUnknown}',
        ),
      ],
    );
    return (await chat(request)).text;
  }

  Future<List<String>> listModelNames() async {
    final allow = _allowOrThrow();
    final result = await _client.listModels(allow: allow, headers: _headers());
    if (result.statusCode < 200 || result.statusCode >= 300) {
      throw AiRequestException('HTTP ${result.statusCode}');
    }
    try {
      return decodeAiModelCatalogue(
        result.body,
      ).map((model) => model.id).toList();
    } on FormatException {
      throw const AiRequestException('Invalid model catalogue');
    }
  }

  /// Lightweight connection test: GET `<base>/models`. Exercises the full
  /// gate + resolve + pin path without generating tokens.
  Future<void> testConnection() async {
    final allow = _allowOrThrow();
    final result = await _client.listModels(allow: allow, headers: _headers());
    if (result.statusCode < 200 || result.statusCode >= 300) {
      throw AiRequestException('HTTP ${result.statusCode}');
    }
  }

  AiGateAllow _allowOrThrow() {
    final decision = gate();
    if (decision is AiGateDeny) throw AiGateException(decision.reason);
    final allow = decision as AiGateAllow;
    if (allow.uri.userInfo.isNotEmpty ||
        (allow.uri.scheme != 'https' &&
            !NetGuard.isLiteralLoopbackHost(allow.uri.host))) {
      throw const AiGateException(AiGateDenial.notConfigured);
    }
    return allow;
  }

  Map<String, String> _headers() {
    final key = apiKey?.trim() ?? '';
    return {
      'content-type': 'application/json',
      if (key.isNotEmpty) 'authorization': 'Bearer $key',
    };
  }
}
