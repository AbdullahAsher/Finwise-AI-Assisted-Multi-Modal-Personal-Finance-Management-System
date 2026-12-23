import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter/foundation.dart';

import '../constants/ai_config.dart';
import 'savings_service.dart';
import 'transaction_service.dart';

class InstrumentRange {
  const InstrumentRange({
    required this.buyLow,
    required this.buyHigh,
    required this.sellLow,
    required this.sellHigh,
    required this.createdAt,
    this.source = 'heuristic',
  });

  final double buyLow;
  final double buyHigh;
  final double sellLow;
  final double sellHigh;
  final DateTime createdAt;
  final String source;

  Map<String, dynamic> toJson() => {
    'buyLow': buyLow,
    'buyHigh': buyHigh,
    'sellLow': sellLow,
    'sellHigh': sellHigh,
    'createdAt': createdAt.toIso8601String(),
    'source': source,
  };

  factory InstrumentRange.fromJson(Map<String, dynamic> json) =>
      InstrumentRange(
        buyLow: (json['buyLow'] as num).toDouble(),
        buyHigh: (json['buyHigh'] as num).toDouble(),
        sellLow: (json['sellLow'] as num).toDouble(),
        sellHigh: (json['sellHigh'] as num).toDouble(),
        createdAt: DateTime.parse(json['createdAt'] as String),
        source: json['source'] as String? ?? 'heuristic',
      );
}

class InvestmentAdvice {
  const InvestmentAdvice({
    required this.tier,
    required this.percentage,
    required this.maxInvestAmount,
    required this.message,
  });

  final String tier;
  final double percentage;
  final double maxInvestAmount;
  final String message;
}

class MarketInstrumentCardData {
  const MarketInstrumentCardData({
    required this.instrument,
    required this.label,
    required this.displayPair,
    required this.currentPrice,
    required this.previousPrice,
    required this.dayHigh,
    required this.dayLow,
    required this.signal,
    required this.signalMessage,
    required this.signalColorHex,
    required this.range,
    required this.priceHistory,
    required this.investmentAdvice,
    required this.totalSavings,
    required this.disclaimer,
    required this.rangesGeneratedAt,
    required this.dataSourceLabel,
  });

  final String instrument;
  final String label;
  final String displayPair;
  final double currentPrice;
  final double previousPrice;
  final double dayHigh;
  final double dayLow;
  final String signal;
  final String signalMessage;
  final int signalColorHex;
  final InstrumentRange range;
  final List<double> priceHistory;
  final InvestmentAdvice investmentAdvice;
  final double totalSavings;
  final String disclaimer;
  final DateTime rangesGeneratedAt;
  final String dataSourceLabel;

  bool get isUp => currentPrice >= previousPrice;
}

class MarketAdvisorSnapshot {
  const MarketAdvisorSnapshot({
    required this.cards,
    required this.disclaimerAcceptedAt,
    required this.lastUpdated,
    required this.usingFallbackData,
  });

  final List<MarketInstrumentCardData> cards;
  final DateTime? disclaimerAcceptedAt;
  final DateTime lastUpdated;
  final bool usingFallbackData;
}

class MarketPriceData {
  const MarketPriceData({
    required this.instrument,
    required this.price,
    required this.history,
    required this.dayHigh,
    required this.dayLow,
    required this.change24h,
    required this.dataSourceLabel,
  });

  final String instrument;
  final double price;
  final List<double> history;
  final double dayHigh;
  final double dayLow;
  final double change24h;
  final String dataSourceLabel;
}

class _InstrumentState {
  _InstrumentState({
    required this.instrument,
    required this.label,
    required this.displayPair,
    required this.dataSourceLabel,
    required this.currentPrice,
    required this.history,
  });

  final String instrument;
  final String label;
  final String displayPair;
  final String dataSourceLabel;
  double currentPrice;
  double? previousPrice;
  double? dayHigh;
  double? dayLow;
  List<double> history;
  InstrumentRange? range;
}

class MarketAdvisorService {
  MarketAdvisorService._();

  static final MarketAdvisorService instance = MarketAdvisorService._();
  static const String disclaimerText =
      'These ranges are AI-generated estimates based on recent price patterns only. '
      'This is not financial advice. FinWise and its AI are not responsible for any '
      'investment decisions or financial losses. Always do your own research before investing.';

  final StreamController<MarketAdvisorSnapshot> _controller =
      StreamController<MarketAdvisorSnapshot>.broadcast();

  SharedPreferences? _prefs;
  WebSocketChannel? _btcChannel;
  StreamSubscription? _btcSubscription;
  Timer? _btcReconnectTimer;
  Timer? _fiatTimer;
  Timer? _goldTimer;
  Timer? _staleRefreshTimer;
  Timer? _priceMoveRefreshDebounce;
  String? _activeEmail;
  bool _feedsStarted = false;
  bool _isRefreshing = false;
  bool _usingFallbackData = false;

  final Map<String, _InstrumentState> _states = {
    'BTCUSDT': _InstrumentState(
      instrument: 'BTCUSDT',
      label: 'Bitcoin',
      displayPair: 'USDT / BTC',
      dataSourceLabel: 'Binance stream',
      currentPrice: 103400,
      history: [
        99800,
        100200,
        101500,
        102900,
        103800,
        104200,
        105000,
        106200,
        107800,
        106500,
        104100,
        103400,
      ],
    ),
    'USDGBP': _InstrumentState(
      instrument: 'USDGBP',
      label: 'British Pound',
      displayPair: 'USDT / GBP',
      dataSourceLabel: 'ExchangeRate API',
      currentPrice: 0.79,
      history: [0.781, 0.783, 0.785, 0.786, 0.787, 0.789, 0.791, 0.79],
    ),
    'XAUUSD': _InstrumentState(
      instrument: 'XAUUSD',
      label: 'Gold',
      displayPair: 'Gold / USD',
      dataSourceLabel: 'Metals API',
      currentPrice: 2340,
      history: [2322, 2328, 2331, 2335, 2338, 2342, 2345, 2340],
    ),
  };

  Stream<MarketAdvisorSnapshot> watch(String email) {
    unawaited(start(email));
    return _controller.stream;
  }

  Future<void> start(String email) async {
    await _initPrefs();
    _activeEmail = email;
    await _restoreCachedState();

    await startMarketFeeds();

    await refreshIfStale();
    await _emitSnapshot();
  }

  Future<void> startMarketFeeds() async {
    await _initPrefs();
    await _restoreCachedState();

    if (_feedsStarted) {
      return;
    }

    _feedsStarted = true;
    _connectBtcSocket();
    unawaited(_pollUsdGbp());
    unawaited(_pollGold());
    _fiatTimer?.cancel();
    _fiatTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => unawaited(_pollUsdGbp()),
    );
    _goldTimer?.cancel();
    _goldTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => unawaited(_pollGold()),
    );
    _staleRefreshTimer?.cancel();
    _staleRefreshTimer = Timer.periodic(
      const Duration(minutes: 10),
      (_) => unawaited(refreshIfStale()),
    );
  }

  Future<void> dispose() async {
    _btcReconnectTimer?.cancel();
    _fiatTimer?.cancel();
    _goldTimer?.cancel();
    _staleRefreshTimer?.cancel();
    _priceMoveRefreshDebounce?.cancel();
    await _btcSubscription?.cancel();
    await _btcChannel?.sink.close();
    _btcChannel = null;
    _btcSubscription = null;
    _feedsStarted = false;
  }

  Future<void> acceptDisclaimer(String email) async {
    await _initPrefs();
    await _prefs?.setString(
      'markets.disclaimerAcceptedAt.$email',
      DateTime.now().toIso8601String(),
    );
    await _emitSnapshot();
  }

  Future<void> refreshIfStale() async {
    if (_activeEmail == null) return;
    final now = DateTime.now();
    final stale = _states.values.any(
      (state) =>
          state.range == null ||
          now.difference(state.range!.createdAt) >= const Duration(hours: 4),
    );
    if (stale) {
      await refreshAnalysis(force: true);
    }
  }

  Future<void> refreshAnalysis({bool force = false}) async {
    if (_activeEmail == null || _isRefreshing) return;
    _isRefreshing = true;
    try {
      final refreshTargets = _states.values.where((state) {
        if (force) return true;
        return state.range == null ||
            DateTime.now().difference(state.range!.createdAt) >=
                const Duration(hours: 4);
      }).toList();

      await Future.wait(
        refreshTargets.map((state) async {
          state.range = await _generateRange(state);
          await _cacheRange(state);
        }),
      );
      await _emitSnapshot();
    } finally {
      _isRefreshing = false;
    }
  }

  Future<MarketAdvisorSnapshot> currentSnapshot() async {
    await startMarketFeeds();
    await _emitSnapshot();
    return _buildSnapshot();
  }

  Future<Map<String, MarketPriceData>> getCurrentPrices() async {
    await startMarketFeeds();
    return Map<String, MarketPriceData>.unmodifiable(
      _states.map((instrument, state) {
        final history = List<double>.unmodifiable(state.history);
        final first = history.isEmpty ? state.currentPrice : history.first;
        final change24h = first == 0
            ? 0.0
            : ((state.currentPrice - first) / first) * 100;
        return MapEntry(
          instrument,
          MarketPriceData(
            instrument: instrument,
            price: state.currentPrice,
            history: history,
            dayHigh: state.dayHigh ?? _maxOf(history),
            dayLow: state.dayLow ?? _minOf(history),
            change24h: change24h,
            dataSourceLabel: state.dataSourceLabel,
          ),
        );
      }),
    );
  }

  Future<MarketAdvisorSnapshot> _buildSnapshot() async {
    final email = _activeEmail;
    final acceptedRaw = email == null
        ? null
        : _prefs?.getString('markets.disclaimerAcceptedAt.$email');
    final acceptedAt = acceptedRaw == null
        ? null
        : DateTime.tryParse(acceptedRaw);
    final totalSavings = email == null
        ? 0.0
        : await _computeTotalSavings(email);
    final advice = getInvestmentAdvice(totalSavings);

    final cards = _states.values.map((state) {
      final range =
          state.range ??
          _buildHeuristicRange(state.history, state.currentPrice);
      final signal = checkSignal(
        state.currentPrice,
        range.buyLow,
        range.buyHigh,
        range.sellLow,
        range.sellHigh,
      );
      return MarketInstrumentCardData(
        instrument: state.instrument,
        label: state.label,
        displayPair: state.displayPair,
        currentPrice: state.currentPrice,
        previousPrice: state.previousPrice ?? state.currentPrice,
        dayHigh: state.dayHigh ?? _maxOf(state.history),
        dayLow: state.dayLow ?? _minOf(state.history),
        signal: signal.signal,
        signalMessage: signal.message,
        signalColorHex: signal.colorHex,
        range: range,
        priceHistory: List<double>.unmodifiable(state.history),
        investmentAdvice: advice,
        totalSavings: totalSavings,
        disclaimer: disclaimerText,
        rangesGeneratedAt: range.createdAt,
        dataSourceLabel: state.dataSourceLabel,
      );
    }).toList();

    final lastUpdated = cards
        .map((card) => card.rangesGeneratedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);

    return MarketAdvisorSnapshot(
      cards: cards,
      disclaimerAcceptedAt: acceptedAt,
      lastUpdated: lastUpdated,
      usingFallbackData: _usingFallbackData,
    );
  }

  Future<void> _emitSnapshot() async {
    if (_controller.isClosed) return;
    _controller.add(await _buildSnapshot());
  }

  Future<void> _initPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<void> _restoreCachedState() async {
    for (final state in _states.values) {
      final historyRaw = _prefs?.getString(
        'markets.history.${state.instrument}',
      );
      if (historyRaw != null && historyRaw.isNotEmpty) {
        final decoded = jsonDecode(historyRaw) as List<dynamic>;
        state.history = decoded
            .map((entry) => (entry as num).toDouble())
            .toList();
        if (state.history.isNotEmpty) {
          state.currentPrice = state.history.last;
          if (state.history.length > 1) {
            state.previousPrice = state.history[state.history.length - 2];
          }
          state.dayHigh = _maxOf(state.history);
          state.dayLow = _minOf(state.history);
        }
      }

      final rangeRaw = _prefs?.getString('markets.range.${state.instrument}');
      if (rangeRaw != null && rangeRaw.isNotEmpty) {
        state.range = InstrumentRange.fromJson(
          jsonDecode(rangeRaw) as Map<String, dynamic>,
        );
      }
    }
  }

  void _connectBtcSocket() {
    _btcReconnectTimer?.cancel();
    _btcReconnectTimer = null;

    try {
      _btcChannel = WebSocketChannel.connect(
        Uri.parse('wss://stream.binance.com:9443/ws/btcusdt@ticker'),
      );
      _btcSubscription = _btcChannel!.stream.listen(
        (dynamic event) async {
          final payload = jsonDecode(event as String) as Map<String, dynamic>;
          final current = double.tryParse(payload['c']?.toString() ?? '');
          if (current == null) return;
          _usingFallbackData = false;
          _updateState(
            'BTCUSDT',
            price: current,
            dayHigh: double.tryParse(payload['h']?.toString() ?? ''),
            dayLow: double.tryParse(payload['l']?.toString() ?? ''),
          );
          await _emitSnapshot();
        },
        onError: (_) {
          _seedFallbackTick('BTCUSDT');
          _scheduleBtcReconnect();
        },
        onDone: () {
          _seedFallbackTick('BTCUSDT');
          _scheduleBtcReconnect();
        },
        cancelOnError: false,
      );
    } catch (_) {
      _seedFallbackTick('BTCUSDT');
      _scheduleBtcReconnect();
    }
  }

  void _scheduleBtcReconnect() {
    if (_btcReconnectTimer?.isActive ?? false) return;
    _btcReconnectTimer = Timer(const Duration(seconds: 3), () async {
      await _btcSubscription?.cancel();
      await _btcChannel?.sink.close();
      _btcChannel = null;
      _btcSubscription = null;
      if (_feedsStarted) {
        _connectBtcSocket();
      }
    });
  }

  Future<void> _pollUsdGbp() async {
    final key = AIConfig.exchangeRateApiKey.trim();
    if (key.isEmpty) {
      _seedFallbackTick('USDGBP');
      return;
    }

    try {
      final uri = Uri.parse(
        'https://v6.exchangerate-api.com/v6/$key/pair/USD/GBP',
      );
      final res = await http
          .get(uri)
          .timeout(Duration(milliseconds: AIConfig.marketsApiTimeoutMs));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        _seedFallbackTick('USDGBP');
        return;
      }
      final payload = jsonDecode(res.body) as Map<String, dynamic>;
      final rate = (payload['conversion_rate'] as num?)?.toDouble();
      if (rate == null) {
        _seedFallbackTick('USDGBP');
        return;
      }
      _usingFallbackData = false;
      _updateState('USDGBP', price: rate);
      await _emitSnapshot();
    } catch (_) {
      _seedFallbackTick('USDGBP');
    }
  }

  Future<void> _pollGold() async {
    final metalsKey = AIConfig.metalsApiKey.trim();
    final goldKey = AIConfig.goldApiKey.trim();

    try {
      if (metalsKey.isNotEmpty) {
        final uri = Uri.parse(
          'https://metals-api.com/api/latest?access_key=$metalsKey&base=USD&symbols=XAU',
        );
        final res = await http
            .get(uri)
            .timeout(Duration(milliseconds: AIConfig.marketsApiTimeoutMs));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final payload = jsonDecode(res.body) as Map<String, dynamic>;
          final rates = payload['rates'] as Map<String, dynamic>?;
          final xau = (rates?['XAU'] as num?)?.toDouble();
          if (xau != null && xau > 0) {
            final price = 1 / xau;
            _usingFallbackData = false;
            _updateState('XAUUSD', price: price);
            await _emitSnapshot();
            return;
          }
        }
      }

      if (goldKey.isNotEmpty) {
        final base = AIConfig.goldApiBaseUrl.trim();
        final uri = Uri.parse('$base/XAU/USD');
        final res = await http
            .get(uri, headers: {'x-access-token': goldKey})
            .timeout(Duration(milliseconds: AIConfig.marketsApiTimeoutMs));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final payload = jsonDecode(res.body) as Map<String, dynamic>;
          final price = (payload['price'] as num?)?.toDouble();
          if (price != null) {
            _usingFallbackData = false;
            _updateState('XAUUSD', price: price);
            await _emitSnapshot();
            return;
          }
        }
      }
    } catch (_) {
      // fall through to seeded data below
    }

    _seedFallbackTick('XAUUSD');
  }

  void _seedFallbackTick(String instrument) {
    final state = _states[instrument];
    if (state == null) return;
    _usingFallbackData = true;
    final baseline = state.currentPrice;
    final wave = math.sin(DateTime.now().millisecondsSinceEpoch / 60000);
    final drift = baseline * 0.0025 * wave;
    _updateState(instrument, price: baseline + drift);
    unawaited(_emitSnapshot());
  }

  void _updateState(
    String instrument, {
    required double price,
    double? dayHigh,
    double? dayLow,
  }) {
    final state = _states[instrument];
    if (state == null) return;
    final previousPrice = state.currentPrice;
    state.previousPrice = previousPrice;
    state.currentPrice = price;
    state.dayHigh = dayHigh ?? math.max(state.dayHigh ?? price, price);
    state.dayLow = dayLow ?? math.min(state.dayLow ?? price, price);
    state.history = _appendHistory(state.history, price);
    _prefs?.setString(
      'markets.history.${state.instrument}',
      jsonEncode(state.history),
    );
    _maybeTriggerPriceMoveRefresh(state, previousPrice, price);
  }

  void _maybeTriggerPriceMoveRefresh(
    _InstrumentState state,
    double previousPrice,
    double currentPrice,
  ) {
    if (_activeEmail == null || previousPrice <= 0 || _isRefreshing) return;
    final changePercent =
        ((currentPrice - previousPrice).abs() / previousPrice) * 100;
    if (changePercent < 5) return;

    final generatedAt = state.range?.createdAt;
    if (generatedAt != null &&
        DateTime.now().difference(generatedAt) < const Duration(minutes: 30)) {
      return;
    }

    if (_priceMoveRefreshDebounce?.isActive ?? false) return;
    _priceMoveRefreshDebounce = Timer(const Duration(seconds: 2), () {
      unawaited(refreshAnalysis(force: true));
    });
  }

  Future<void> _cacheRange(_InstrumentState state) async {
    await _prefs?.setString(
      'markets.range.${state.instrument}',
      jsonEncode(state.range?.toJson()),
    );
  }

  Future<InstrumentRange> _generateRange(_InstrumentState state) async {
    try {
      final generated = await _callGeminiForRange(
        state,
      ).timeout(const Duration(seconds: 12));
      if (generated != null) {
        return generated;
      }
    } catch (_) {
      // fall back to heuristic estimate below
    }
    return _buildHeuristicRange(state.history, state.currentPrice);
  }

  Future<InstrumentRange?> _callGeminiForRange(_InstrumentState state) async {
    final apiKey = AIConfig.geminiApiKey.trim();
    if (apiKey.isEmpty) return null;

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/${AIConfig.geminiModel}:generateContent?key=$apiKey',
    );

    final prompt =
        'You are a price range estimator for a financial app. '
        'Your only job is to analyze recent price history and identify a buy zone and sell zone '
        'based on where the price has recently found support and resistance.\n\n'
        'Instrument: ${state.instrument}\n'
        'Recent price history (oldest to newest): ${jsonEncode(state.history)}\n'
        'Current price: ${state.currentPrice}\n\n'
        'Rules:\n'
        '1. Buy zone = area where price has bounced upward recently (support level) with a ±3% spread\n'
        '2. Sell zone = area where price has struggled to go higher recently (resistance level) with a ±3% spread\n'
        '3. Buy zone must be BELOW current price\n'
        '4. Sell zone must be ABOVE current price\n'
        '5. Return ONLY valid JSON, no explanation, no extra text\n\n'
        'Return this exact JSON format:\n'
        '{"buyLow": 0, "buyHigh": 0, "sellLow": 0, "sellHigh": 0}';

    final res = await http
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': prompt},
                ],
              },
            ],
            'generationConfig': {
              'temperature': 0.2,
              'responseMimeType': 'application/json',
            },
          }),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) return null;
    final content = candidates.first['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) return null;
    final text = parts.first['text']?.toString();
    if (text == null || text.trim().isEmpty) return null;
    final payload = jsonDecode(text) as Map<String, dynamic>;

    final buyLow = (payload['buyLow'] as num?)?.toDouble();
    final buyHigh = (payload['buyHigh'] as num?)?.toDouble();
    final sellLow = (payload['sellLow'] as num?)?.toDouble();
    final sellHigh = (payload['sellHigh'] as num?)?.toDouble();
    if (buyLow == null ||
        buyHigh == null ||
        sellLow == null ||
        sellHigh == null) {
      return null;
    }

    return InstrumentRange(
      buyLow: buyLow,
      buyHigh: buyHigh,
      sellLow: sellLow,
      sellHigh: sellHigh,
      createdAt: DateTime.now(),
      source: 'gemini',
    );
  }

  InstrumentRange _buildHeuristicRange(
    List<double> history,
    double currentPrice,
  ) {
    final sorted = [...history]..sort();
    final support =
        sorted[(sorted.length * 0.25).floor().clamp(0, sorted.length - 1)];
    final resistance =
        sorted[(sorted.length * 0.75).floor().clamp(0, sorted.length - 1)];

    final buyCenter = math.min(support, currentPrice * 0.985);
    final sellCenter = math.max(resistance, currentPrice * 1.015);

    return InstrumentRange(
      buyLow: buyCenter * 0.97,
      buyHigh: math.min(buyCenter * 1.03, currentPrice * 0.998),
      sellLow: math.max(sellCenter * 0.97, currentPrice * 1.002),
      sellHigh: sellCenter * 1.03,
      createdAt: DateTime.now(),
      source: 'heuristic',
    );
  }

  Future<double> _computeTotalSavings(String email) async {
    final categories = await SavingsService.instance.getAllSavingsCategories(
      email,
    );
    final savingsNames = categories
        .map((entry) => entry['name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toSet();
    final transactions = await TransactionService.instance.loadForUser(email);
    return transactions
        .where((entry) => savingsNames.contains(entry.category))
        .fold<double>(0.0, (sum, entry) => sum + entry.amount.abs());
  }

  SignalCheckResult checkSignal(
    double currentPrice,
    double buyLow,
    double buyHigh,
    double sellLow,
    double sellHigh,
  ) {
    if (currentPrice >= buyLow && currentPrice <= buyHigh) {
      return SignalCheckResult(
        signal: 'BUY',
        colorHex: 0xFF00A86B,
        message: 'Price is in the buy zone',
      );
    }

    if (currentPrice >= sellLow && currentPrice <= sellHigh) {
      return SignalCheckResult(
        signal: 'SELL',
        colorHex: 0xFFE14D2A,
        message: 'Price is in the sell zone',
      );
    }

    return const SignalCheckResult(
      signal: 'WATCH',
      colorHex: 0xFF7A7F95,
      message: 'Monitoring - price is between zones',
    );
  }

  InvestmentAdvice getInvestmentAdvice(double totalSavings) {
    late final double percentage;
    late final String tier;

    if (totalSavings < 500) {
      percentage = 0.05;
      tier = 'low';
    } else if (totalSavings < 2000) {
      percentage = 0.10;
      tier = 'low-medium';
    } else if (totalSavings < 5000) {
      percentage = 0.15;
      tier = 'medium';
    } else if (totalSavings < 20000) {
      percentage = 0.20;
      tier = 'medium-high';
    } else {
      percentage = 0.30;
      tier = 'high';
    }

    final maxAmount = totalSavings * percentage;
    return InvestmentAdvice(
      tier: tier,
      percentage: percentage * 100,
      maxInvestAmount: double.parse(maxAmount.toStringAsFixed(2)),
      message:
          'Based on your savings of Rs ${totalSavings.toStringAsFixed(2)}, consider investing up to Rs ${maxAmount.toStringAsFixed(2)} (${(percentage * 100).toStringAsFixed(0)}%).',
    );
  }

  List<double> _appendHistory(List<double> history, double next) {
    final updated = [...history, next];
    if (updated.length > 50) {
      updated.removeRange(0, updated.length - 50);
    }
    return updated;
  }

  static double _minOf(List<double> values) =>
      values.reduce((a, b) => a < b ? a : b);

  static double _maxOf(List<double> values) =>
      values.reduce((a, b) => a > b ? a : b);

  static String _displayAmount(double currentPrice, double value) {
    if (currentPrice >= 100) {
      return 'Rs ${value.toStringAsFixed(2)}';
    }
    return value.toStringAsFixed(4);
  }

  @visibleForTesting
  List<double> appendHistoryForTest(List<double> history, double next) =>
      _appendHistory(history, next);
}

class SignalCheckResult {
  const SignalCheckResult({
    required this.signal,
    required this.colorHex,
    required this.message,
  });

  final String signal;
  final int colorHex;
  final String message;
}
