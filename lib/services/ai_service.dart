/// دور رسالة في سجل المحادثة المرسل للذكاء الاصطناعي.
class AiChatTurn {
  final String role; // 'user' أو 'model'
  final String text;

  const AiChatTurn({
    required this.role,
    required this.text,
  });
}

/// واجهة مجردة لخدمة الذكاء الاصطناعي تتيح حقن الاعتماديات والاختبار بالـ Mocks.
abstract class AiService {
  bool get isConfigured;

  Stream<String> streamChat({
    required String systemInstruction,
    required List<AiChatTurn> history,
  });

  Future<String> generateContent({
    required String systemInstruction,
    required String prompt,
  });
}
