import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/theme/fontes_app.dart';

/// Modelo de dados para armazenar tanto cores sólidas quanto gradientes nas seleções rápidas
class ColorOption {
  final Color color;
  final Gradient? gradient;

  const ColorOption({required this.color, this.gradient});
}

/// Transforma um Gradient (só tratamos LinearGradient, que é o único tipo usado no app)
/// em um Map simples, que pode ser convertido em texto (JSON) para ser salvo.
Map<String, dynamic>? _gradientToJson(Gradient? gradient) {
  if (gradient == null) return null;
  if (gradient is LinearGradient) {
    return {
      'colors': gradient.colors.map((c) => c.toARGB32()).toList(),
    };
  }
  return null;
}

/// Faz o caminho inverso: recebe o Map salvo e reconstrói o LinearGradient.
Gradient? _gradientFromJson(Map<String, dynamic>? json) {
  if (json == null) return null;
  final colorsList = (json['colors'] as List)
      .map((value) => Color(value as int))
      .toList();
  return LinearGradient(
    colors: colorsList,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Modelo de dados para o Tema do aplicativo
class AppTheme {
  final Color backgroundColor;
  final Gradient? backgroundGradient;
  final Color cardBackgroundColor;
  final Gradient? cardGradient;
  final Color textColor;
  final Color secondaryTextColor;
  final Color buttonColor;
  final Gradient? buttonGradient;
  final Color buttonTextColor;
  final Color borderColor;
  final Color dangerColor;
  final String fontName;
  final double fontScale;

  const AppTheme({
    this.backgroundColor = const Color(0xFF030303),
    this.backgroundGradient,
    this.cardBackgroundColor = const Color(0xFF1E1E1E),
    this.cardGradient,
    this.textColor = Colors.white,
    this.secondaryTextColor = Colors.white70,
    this.buttonColor = Colors.blue,
    this.buttonGradient,
    this.buttonTextColor = Colors.white,
    this.borderColor = const Color(0xFF333333),
    this.dangerColor = const Color(0xFFFF5252),
    this.fontName = 'Belleza',
    this.fontScale = 1.0,
  });

  /// Instância predefinida para Tema Escuro
  static AppTheme get dark => const AppTheme(
        backgroundColor: Color(0xFF030303),
        cardBackgroundColor: Color(0xFF030303),
        textColor: Colors.white,
        secondaryTextColor: Colors.white,
        buttonColor: Colors.transparent,
        buttonTextColor: Colors.white,
        borderColor: Colors.white,
        dangerColor: Color(0xFFFF5252),
        fontName: 'Belleza',
      );

  /// Instância predefinida para Tema Claro
  /// Cor dos Botões agora é branca, e Cor do Texto dos Botões, preta.
  static AppTheme get light => const AppTheme(
        backgroundColor: Color(0xFFF8F9FA),
        cardBackgroundColor: Colors.white,
        textColor: Colors.black,
        secondaryTextColor: Colors.black,
        buttonColor: Colors.white,
        buttonTextColor: Colors.black,
        borderColor: Colors.black,
        dangerColor: Color(0xFFFF5252),
        fontName: 'Belleza',
      );

  /// Método copyWith atualizado para permitir a substituição ou remoção dos gradientes
  AppTheme copyWith({
    Color? backgroundColor,
    Gradient? backgroundGradient,
    bool clearBackgroundGradient = false,
    Color? cardBackgroundColor,
    Gradient? cardGradient,
    bool clearCardGradient = false,
    Color? textColor,
    Color? secondaryTextColor,
    Color? buttonColor,
    Gradient? buttonGradient,
    bool clearButtonGradient = false,
    Color? buttonTextColor,
    Color? borderColor,
    Color? dangerColor,
    String? fontName,
    double? fontScale,
  }) {
    return AppTheme(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      backgroundGradient: clearBackgroundGradient
          ? null
          : (backgroundGradient ?? this.backgroundGradient),
      cardBackgroundColor: cardBackgroundColor ?? this.cardBackgroundColor,
      cardGradient:
          clearCardGradient ? null : (cardGradient ?? this.cardGradient),
      textColor: textColor ?? this.textColor,
      secondaryTextColor: secondaryTextColor ?? this.secondaryTextColor,
      buttonColor: buttonColor ?? this.buttonColor,
      buttonGradient:
          clearButtonGradient ? null : (buttonGradient ?? this.buttonGradient),
      buttonTextColor: buttonTextColor ?? this.buttonTextColor,
      borderColor: borderColor ?? this.borderColor,
      dangerColor: dangerColor ?? this.dangerColor,
      fontName: fontName ?? this.fontName,
      fontScale: fontScale ?? this.fontScale,
    );
  }

  TextStyle getTextStyle({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.normal,
    Color? color,
  }) {
    final baseMultiplier = ThemeController.isLoginScreen ? 1.0 : 1.2;
    return FontesApp.criarTextStyle(
      fontName: fontName,
      fontSize: fontSize * baseMultiplier * fontScale,
      fontWeight: fontWeight,
      color: color ?? secondaryTextColor,
    );
  }

  /// Transforma esse tema em um Map simples (chave-valor), que dá pra converter em texto (JSON)
  /// e guardar no armazenamento do aparelho.
  Map<String, dynamic> toJson() {
    return {
      'backgroundColor': backgroundColor.toARGB32(),
      'backgroundGradient': _gradientToJson(backgroundGradient),
      'cardBackgroundColor': cardBackgroundColor.toARGB32(),
      'cardGradient': _gradientToJson(cardGradient),
      'textColor': textColor.toARGB32(),
      'secondaryTextColor': secondaryTextColor.toARGB32(),
      'buttonColor': buttonColor.toARGB32(),
      'buttonGradient': _gradientToJson(buttonGradient),
      'buttonTextColor': buttonTextColor.toARGB32(),
      'borderColor': borderColor.toARGB32(),
      'dangerColor': dangerColor.toARGB32(),
      'fontName': fontName,
      'fontScale': fontScale,
    };
  }

  /// Faz o caminho inverso do toJson(): recebe o Map salvo e reconstrói um AppTheme de verdade.
  factory AppTheme.fromJson(Map<String, dynamic> json) {
    return AppTheme(
      backgroundColor: Color(json['backgroundColor'] as int),
      backgroundGradient:
          _gradientFromJson(json['backgroundGradient'] as Map<String, dynamic>?),
      cardBackgroundColor: Color(json['cardBackgroundColor'] as int),
      cardGradient: _gradientFromJson(json['cardGradient'] as Map<String, dynamic>?),
      textColor: Color(json['textColor'] as int),
      secondaryTextColor: Color(json['secondaryTextColor'] as int),
      buttonColor: Color(json['buttonColor'] as int),
      buttonGradient: _gradientFromJson(json['buttonGradient'] as Map<String, dynamic>?),
      buttonTextColor: Color(json['buttonTextColor'] as int),
      borderColor: Color(json['borderColor'] as int),
      dangerColor: json['dangerColor'] != null
          ? Color(json['dangerColor'] as int)
          : const Color(0xFFFF5252),
      fontName: json['fontName'] as String,
      fontScale: (json['fontScale'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

/// Representa um tema personalizado que o usuário salvou, com um nome escolhido por ele.
class SavedTheme {
  final String name;
  final AppTheme theme;

  const SavedTheme({required this.name, required this.theme});

  Map<String, dynamic> toJson() => {
        'name': name,
        'theme': theme.toJson(),
      };

  factory SavedTheme.fromJson(Map<String, dynamic> json) {
    return SavedTheme(
      name: json['name'] as String,
      theme: AppTheme.fromJson(json['theme'] as Map<String, dynamic>),
    );
  }
}

/// Gerenciador de estado do Tema (ThemeController)
class ThemeController {
  static final ValueNotifier<AppTheme> currentTheme =
      ValueNotifier<AppTheme>(AppTheme.dark);

  /// Controla se o usuário está no fluxo de login, mantendo a escala base 1.0 (antigo 100%).
  /// Usa contador para evitar oscilação durante transições Navigator.pushReplacement.
  static int _loginScreenDepth = 0;
  static bool get isLoginScreen => _loginScreenDepth > 0;
  static set isLoginScreen(bool value) {
    _loginScreenDepth = value ? 1 : 0;
  }

  static void entrarTelaLogin() {
    _loginScreenDepth++;
  }

  static void sairTelaLogin() {
    if (_loginScreenDepth > 0) _loginScreenDepth--;
  }

  static final ValueNotifier<List<SavedTheme>> savedThemes =
      ValueNotifier<List<SavedTheme>>([]);

  static const String _savedThemesPrefsKey = 'nous_saved_themes';
  static const String _currentThemePrefsKey = 'nous_current_theme';

  static String? _cpfAtivo;
  static String? get cpfAtivo => _cpfAtivo;
  static StreamSubscription<Set<String>>? _inscricaoPrefsRemotas;

  static String _normalizarCpf(String? cpf) =>
      (cpf ?? '').replaceAll(RegExp(r'\D'), '');

  static String _keyTemaAtual([String? cpf]) {
    final alvo = _normalizarCpf(cpf ?? _cpfAtivo);
    return alvo.isNotEmpty ? '${_currentThemePrefsKey}_$alvo' : _currentThemePrefsKey;
  }

  static String _keyTemasSalvos([String? cpf]) {
    final alvo = _normalizarCpf(cpf ?? _cpfAtivo);
    return alvo.isNotEmpty ? '${_savedThemesPrefsKey}_$alvo' : _savedThemesPrefsKey;
  }

  static void _garantirEscutaRemota() {
    _inscricaoPrefsRemotas ??=
        PreferenciasSoberanasService.aoAtualizarRemotas.listen((chaves) {
      final cpf = _cpfAtivo;
      if (cpf == null || cpf.isEmpty) return;
      final alterouTema = chaves.any(
        (c) =>
            c == _keyTemaAtual(cpf) ||
            c == _keyTemasSalvos(cpf) ||
            c.startsWith('${_currentThemePrefsKey}_$cpf') ||
            c.startsWith('${_savedThemesPrefsKey}_$cpf'),
      );
      if (alterouTema) {
        carregarTemaDoUsuario(cpf);
      }
    });
  }

  static const double minFontScale = 0.7;
  static const double maxFontScale = 1.5;
  static const double fontScaleStep = 0.1;

  static List<ColorOption> recentBackgroundColors = [
    const ColorOption(color: Color(0xFF030303)),
    const ColorOption(color: Color(0xFF1A1A2E)),
    const ColorOption(color: Color(0xFF0F172A)),
    const ColorOption(color: Colors.white),
  ];

  static List<ColorOption> recentCardColors = [
    const ColorOption(color: Color(0xFF1E1E1E)),
    const ColorOption(color: Color(0xFF16213E)),
    const ColorOption(color: Color(0xFF1E293B)),
    const ColorOption(color: Color(0xFFF1F5F9)),
  ];

  static List<ColorOption> recentTextColors = [
    const ColorOption(color: Colors.white),
    const ColorOption(color: Colors.black),
    const ColorOption(color: Color(0xFFE2E8F0)),
    const ColorOption(color: Color(0xFF94A3B8)),
  ];

  static List<ColorOption> recentSecondaryTextColors = [
    const ColorOption(color: Colors.white70),
    const ColorOption(color: Color(0xFF6C757D)),
    const ColorOption(color: Color(0xFF94A3B8)),
    const ColorOption(color: Color(0xFFB0B0B0)),
  ];

  static List<ColorOption> recentButtonColors = [
    const ColorOption(color: Colors.blue),
    const ColorOption(color: Colors.deepPurple),
    const ColorOption(color: Colors.teal),
    const ColorOption(color: Colors.orange),
  ];

  static List<ColorOption> recentButtonTextColors = [
    const ColorOption(color: Colors.white),
    const ColorOption(color: Colors.black),
    const ColorOption(color: Color(0xFFE2E8F0)),
    const ColorOption(color: Color(0xFF1A1A1A)),
  ];

  static List<ColorOption> recentBorderColors = [
    const ColorOption(color: Color(0xFF333333)),
    const ColorOption(color: Color(0xFF475569)),
    const ColorOption(color: Colors.grey),
    const ColorOption(color: Colors.transparent),
  ];

  static List<ColorOption> recentDangerColors = [
    const ColorOption(color: Color(0xFFFF5252)),
    const ColorOption(color: Color(0xFFE53935)),
    const ColorOption(color: Color(0xFFF97316)),
    const ColorOption(color: Color(0xFFE11D48)),
  ];

  static void updateTheme(AppTheme newTheme) {
    currentTheme.value = newTheme;
    _persistirTemaAtivo();
  }

  static void _addRecent(List<ColorOption> list, Color color, Gradient? gradient) {
    list.removeWhere(
        (opt) => opt.color.toARGB32() == color.toARGB32() && opt.gradient == gradient);
    list.insert(0, ColorOption(color: color, gradient: gradient));
    if (list.length > 4) {
      list.removeLast();
    }
  }

  static void updateBackgroundColor(Color color, {Gradient? gradient}) {
    currentTheme.value = currentTheme.value.copyWith(
      backgroundColor: color,
      backgroundGradient: gradient,
      clearBackgroundGradient: gradient == null,
    );
    _addRecent(recentBackgroundColors, color, gradient);
    _persistirTemaAtivo();
  }

  static void updateCardColor(Color color, {Gradient? gradient}) {
    currentTheme.value = currentTheme.value.copyWith(
      cardBackgroundColor: color,
      cardGradient: gradient,
      clearCardGradient: gradient == null,
    );
    _addRecent(recentCardColors, color, gradient);
    _persistirTemaAtivo();
  }

  static void updateTextColor(Color color) {
    currentTheme.value = currentTheme.value.copyWith(textColor: color);
    _addRecent(recentTextColors, color, null);
    _persistirTemaAtivo();
  }

  static void updateSecondaryTextColor(Color color) {
    currentTheme.value = currentTheme.value.copyWith(secondaryTextColor: color);
    _addRecent(recentSecondaryTextColors, color, null);
    _persistirTemaAtivo();
  }

  static void updateButtonColor(Color color, {Gradient? gradient}) {
    currentTheme.value = currentTheme.value.copyWith(
      buttonColor: color,
      buttonGradient: gradient,
      clearButtonGradient: gradient == null,
    );
    _addRecent(recentButtonColors, color, gradient);
    _persistirTemaAtivo();
  }

  static void updateButtonTextColor(Color color) {
    currentTheme.value = currentTheme.value.copyWith(buttonTextColor: color);
    _addRecent(recentButtonTextColors, color, null);
    _persistirTemaAtivo();
  }

  static void updateBorderColor(Color color) {
    currentTheme.value = currentTheme.value.copyWith(borderColor: color);
    _addRecent(recentBorderColors, color, null);
    _persistirTemaAtivo();
  }

  static void updateDangerColor(Color color) {
    currentTheme.value = currentTheme.value.copyWith(dangerColor: color);
    _addRecent(recentDangerColors, color, null);
    _persistirTemaAtivo();
  }

  static void updateFont(String fontName) {
    currentTheme.value = currentTheme.value.copyWith(fontName: fontName);
    _persistirTemaAtivo();
  }

  static void increaseFontScale() {
    final next = currentTheme.value.fontScale + fontScaleStep;
    currentTheme.value = currentTheme.value.copyWith(
      fontScale: next > maxFontScale ? maxFontScale : next,
    );
    _persistirTemaAtivo();
  }

  static void decreaseFontScale() {
    final next = currentTheme.value.fontScale - fontScaleStep;
    currentTheme.value = currentTheme.value.copyWith(
      fontScale: next < minFontScale ? minFontScale : next,
    );
    _persistirTemaAtivo();
  }

  static Future<void> _persistirTemaAtivo() async {
    final jsonText = jsonEncode(currentTheme.value.toJson());
    await PreferenciasSoberanasService.salvarTexto(_keyTemaAtual(), jsonText);
    if (_cpfAtivo == null || _cpfAtivo!.isEmpty) {
      await PreferenciasSoberanasService.salvarTexto(
        _currentThemePrefsKey,
        jsonText,
      );
    }
  }

  static Future<void> carregarTemaDoUsuario(String cpf) async {
    _garantirEscutaRemota();
    final cpfLimpo = _normalizarCpf(cpf);
    if (cpfLimpo.isEmpty) return;
    _cpfAtivo = cpfLimpo;

    final chaveUsuario = _keyTemaAtual(cpfLimpo);
    var rawThemeJson =
        await PreferenciasSoberanasService.obterTexto(chaveUsuario);
    if ((rawThemeJson == null || rawThemeJson.isEmpty) &&
        cpf.trim() != cpfLimpo) {
      rawThemeJson = await PreferenciasSoberanasService.obterTexto(
        '${_currentThemePrefsKey}_${cpf.trim()}',
      );
    }

    if (rawThemeJson != null && rawThemeJson.isNotEmpty) {
      try {
        final map = jsonDecode(rawThemeJson) as Map<String, dynamic>;
        currentTheme.value = AppTheme.fromJson(map);
      } catch (_) {
        currentTheme.value = AppTheme.dark;
      }
    } else {
      final globalRaw = await PreferenciasSoberanasService.obterTexto(
        _currentThemePrefsKey,
      );
      if (globalRaw != null && globalRaw.isNotEmpty) {
        try {
          currentTheme.value = AppTheme.fromJson(
            jsonDecode(globalRaw) as Map<String, dynamic>,
          );
        } catch (_) {
          currentTheme.value = AppTheme.dark;
        }
      } else {
        currentTheme.value = AppTheme.dark;
      }
    }

    final chaveSalvos = _keyTemasSalvos(cpfLimpo);
    var rawSavedList =
        await PreferenciasSoberanasService.obterLista(chaveSalvos);
    if (rawSavedList.isEmpty) {
      rawSavedList = await PreferenciasSoberanasService.obterLista(
        _savedThemesPrefsKey,
      );
    }

    final salvos = <SavedTheme>[];
    for (final jsonText in rawSavedList) {
      try {
        salvos.add(
          SavedTheme.fromJson(jsonDecode(jsonText) as Map<String, dynamic>),
        );
      } catch (_) {}
    }
    savedThemes.value = salvos;
  }

  static Future<void> desvincularUsuario() async {
    _cpfAtivo = null;
    recentBackgroundColors = [
      const ColorOption(color: Color(0xFF1A1A2E)),
      const ColorOption(color: Color(0xFF0F172A)),
      const ColorOption(color: Colors.white),
    ];
    recentCardColors = [
      const ColorOption(color: Color(0xFF1E1E1E)),
      const ColorOption(color: Color(0xFF16213E)),
      const ColorOption(color: Color(0xFF1E293B)),
      const ColorOption(color: Color(0xFFF1F5F9)),
    ];
    recentTextColors = [
      const ColorOption(color: Colors.white),
      const ColorOption(color: Colors.black),
      const ColorOption(color: Color(0xFFE2E8F0)),
      const ColorOption(color: Color(0xFF94A3B8)),
    ];
    recentSecondaryTextColors = [
      const ColorOption(color: Colors.white70),
      const ColorOption(color: Color(0xFF6C757D)),
      const ColorOption(color: Color(0xFF94A3B8)),
      const ColorOption(color: Color(0xFFB0B0B0)),
    ];
    recentButtonColors = [
      const ColorOption(color: Colors.blue),
      const ColorOption(color: Colors.deepPurple),
      const ColorOption(color: Colors.teal),
      const ColorOption(color: Colors.orange),
    ];
    recentButtonTextColors = [
      const ColorOption(color: Colors.white),
      const ColorOption(color: Colors.black),
      const ColorOption(color: Color(0xFFE2E8F0)),
      const ColorOption(color: Color(0xFF1A1A1A)),
    ];
    recentBorderColors = [
      const ColorOption(color: Color(0xFF333333)),
      const ColorOption(color: Color(0xFF475569)),
      const ColorOption(color: Colors.grey),
      const ColorOption(color: Colors.transparent),
    ];
    recentDangerColors = [
      const ColorOption(color: Color(0xFFFF5252)),
      const ColorOption(color: Color(0xFFE53935)),
      const ColorOption(color: Color(0xFFF97316)),
      const ColorOption(color: Color(0xFFE11D48)),
    ];
    final prefs = await SharedPreferences.getInstance();
    // Evita corrida se uma nova conta entrou em sessão enquanto o logout lia prefs.
    if (_cpfAtivo != null) return;
    final rawThemeJson = prefs.getString(_currentThemePrefsKey);
    if (rawThemeJson != null && rawThemeJson.isNotEmpty) {
      try {
        final map = jsonDecode(rawThemeJson) as Map<String, dynamic>;
        currentTheme.value = AppTheme.fromJson(map);
      } catch (_) {
        currentTheme.value = AppTheme.dark;
      }
    } else {
      currentTheme.value = AppTheme.dark;
    }

    final rawList = prefs.getStringList(_savedThemesPrefsKey);
    if (_cpfAtivo != null) return;
    if (rawList != null) {
      savedThemes.value = rawList
          .map((jsonText) => SavedTheme.fromJson(
              jsonDecode(jsonText) as Map<String, dynamic>))
          .toList();
    } else {
      savedThemes.value = [];
    }
  }

  static Future<void> init() async {
    _garantirEscutaRemota();
    final prefs = await SharedPreferences.getInstance();

    final rawTheme = prefs.getString(_currentThemePrefsKey);
    if (rawTheme != null && rawTheme.isNotEmpty) {
      try {
        final map = jsonDecode(rawTheme) as Map<String, dynamic>;
        currentTheme.value = AppTheme.fromJson(map);
      } catch (_) {}
    }

    final rawList = prefs.getStringList(_savedThemesPrefsKey);
    if (rawList == null) return;

    savedThemes.value = rawList
        .map((jsonText) => SavedTheme.fromJson(
            jsonDecode(jsonText) as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveCurrentThemeAs(String name) async {
    final newSavedTheme = SavedTheme(name: name, theme: currentTheme.value);

    final updatedList =
        savedThemes.value.where((saved) => saved.name != name).toList();
    updatedList.add(newSavedTheme);

    savedThemes.value = updatedList;
    await _persistSavedThemes();
  }

  static Future<void> deleteSavedTheme(String name) async {
    savedThemes.value =
        savedThemes.value.where((saved) => saved.name != name).toList();
    await _persistSavedThemes();
  }

  static Future<void> _persistSavedThemes() async {
    final rawList =
        savedThemes.value.map((saved) => jsonEncode(saved.toJson())).toList();
    await PreferenciasSoberanasService.salvarLista(_keyTemasSalvos(), rawList);
    if (_cpfAtivo == null || _cpfAtivo!.isEmpty) {
      await PreferenciasSoberanasService.salvarLista(
        _savedThemesPrefsKey,
        rawList,
      );
    }
  }
}