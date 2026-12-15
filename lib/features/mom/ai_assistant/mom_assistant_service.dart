import 'mom_assistant_models.dart';

/// Abstract service contract for the MomCare AI Assistant.
///
/// Implementations must communicate through the secure MomCare FastAPI backend
/// and must never embed Gemini API keys in the Flutter client.
abstract class MomAssistantService {
  Future<MomAssistantReply> sendMessage({
    required List<MomChatMessage> history,
    MomPregnancyContext? pregnancyContext,
  });
}

/// Default backend service adapter.
///
/// Inspects whether an authenticated AI chat endpoint is configured in the
/// FastAPI backend. Currently, `backend/app/main.py` exposes auth, users,
/// families, sharing, and pregnancy endpoints without an AI/Gemini chat route,
/// so this adapter reports the missing backend integration cleanly rather than
/// inventing an API contract or calling Gemini from the client.
class BackendMomAssistantService implements MomAssistantService {
  const BackendMomAssistantService();

  @override
  Future<MomAssistantReply> sendMessage({
    required List<MomChatMessage> history,
    MomPregnancyContext? pregnancyContext,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    final isTamil = pregnancyContext?.preferredLanguage == 'ta';
    throw MomAssistantException(
      kind: MomAssistantErrorKind.backendNotConfigured,
      message: isTamil
          ? 'AI உதவியாளர் சேவை இன்னும் இணைக்கப்படவில்லை. நேரடி பதில்களைப் பெற FastAPI Gemini சேவையை இணைக்கவும்.'
          : 'AI Assistant backend endpoint is not connected yet. Add the FastAPI Gemini chat endpoint to enable live responses.',
    );
  }
}
