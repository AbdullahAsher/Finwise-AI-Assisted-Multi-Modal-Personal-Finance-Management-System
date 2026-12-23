class AIConfig {
  // Gemini configuration from dart-define values.
  // Keep API keys out of source control; provide GEMINI_API_KEY at build time.
  // If GEMINI_API_KEY is passed via --dart-define, it will override this default.
  static const String geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );
  static const String geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );
  static const String openAiApiKey = String.fromEnvironment(
    'OPENAI_API_KEY',
    defaultValue: '',
  );
  static const String openAiWhisperModel = String.fromEnvironment(
    'OPENAI_WHISPER_MODEL',
    defaultValue: 'whisper-1',
  );
  static const String transactionCategorizerUrl = String.fromEnvironment(
    'TRANSACTION_CATEGORIZER_URL',
    defaultValue:
        'https://finwise-api-96950c871d5b.herokuapp.com/api/ai/categorize/',
  );
  static const String budgetApiUrl = String.fromEnvironment(
    'BUDGET_API_URL',
    defaultValue: '',
  );
  static const String exchangeRateApiKey = String.fromEnvironment(
    'EXCHANGE_RATE_API_KEY',
    defaultValue: '',
  );
  static const String metalsApiKey = String.fromEnvironment(
    'METALS_API_KEY',
    defaultValue: '',
  );
  static const String goldApiKey = String.fromEnvironment(
    'GOLD_API_KEY',
    defaultValue: '',
  );
  static const String goldApiBaseUrl = String.fromEnvironment(
    'GOLD_API_BASE_URL',
    defaultValue: 'https://www.goldapi.io/api',
  );
  static const int transactionCategorizerTimeoutMs = int.fromEnvironment(
    'TRANSACTION_CATEGORIZER_TIMEOUT_MS',
    defaultValue: 2200,
  );
  static const int budgetApiTimeoutMs = int.fromEnvironment(
    'BUDGET_API_TIMEOUT_MS',
    defaultValue: 4000,
  );
  static const int marketsApiTimeoutMs = int.fromEnvironment(
    'MARKETS_API_TIMEOUT_MS',
    defaultValue: 5000,
  );

  static const int geminiMaxTokens = int.fromEnvironment(
    'GEMINI_MAX_TOKENS',
    defaultValue: 4096,
  );
  static const int geminiMaxContinuations = int.fromEnvironment(
    'GEMINI_MAX_CONTINUATIONS',
    defaultValue: 6,
  );
  static const double geminiTemperature = 0.7;
  static const int maxConversationHistory = 20;

  static const String systemPrompt =
      'You are Finwise AI, a concise personal finance assistant in a mobile app. '
      'Give practical, short, helpful guidance about budgeting, expenses, savings, categories, and insights. '
      'If unsure, say so clearly and suggest a safe next step.';
}
