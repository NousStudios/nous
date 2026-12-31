import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuração persistida de cada moeda aceita/exibida na carteira Nous.
class MoedaCarteiraConfig {
  final String codigo;
  final String nome;
  final String simbolo;
  final String comunidade;
  final bool comunitaria;
  final bool ativa;

  const MoedaCarteiraConfig({
    required this.codigo,
    required this.nome,
    required this.simbolo,
    this.comunidade = '',
    this.comunitaria = false,
    this.ativa = true,
  });

  MoedaCarteiraConfig copyWith({bool? ativa}) => MoedaCarteiraConfig(
        codigo: codigo,
        nome: nome,
        simbolo: simbolo,
        comunidade: comunidade,
        comunitaria: comunitaria,
        ativa: ativa ?? this.ativa,
      );

  Map<String, dynamic> toJson() => {
        'codigo': codigo,
        'nome': nome,
        'simbolo': simbolo,
        'comunidade': comunidade,
        'comunitaria': comunitaria,
        'ativa': ativa,
      };

  factory MoedaCarteiraConfig.fromJson(Map<String, dynamic> json) {
    return MoedaCarteiraConfig(
      codigo: json['codigo'] as String? ?? 'BRL',
      nome: json['nome'] as String? ?? 'Real Brasileiro',
      simbolo: json['simbolo'] as String? ?? 'R\$',
      comunidade: json['comunidade'] as String? ?? '',
      comunitaria: json['comunitaria'] as bool? ?? false,
      ativa: json['ativa'] as bool? ?? true,
    );
  }
}

/// Serviço reativo e persistido que mantém a lista de moedas da carteira Nous
/// sincronizada instantaneamente entre `BancoMoedasView`, `BancoDigitalView` e
/// `SecaoCarteiraCarcacaWidget`.
class BancoMoedasService {
  BancoMoedasService._();

  static const String _chavePrefsBase = 'nous_banco_moedas_config_v1';

  static const List<MoedaCarteiraConfig> _padrao = [
    MoedaCarteiraConfig(
      codigo: 'BRL',
      nome: 'Real Brasileiro',
      simbolo: 'R\$',
      ativa: true,
    ),
    MoedaCarteiraConfig(
      codigo: 'USD',
      nome: 'Dólar Americano',
      simbolo: '\$',
      ativa: true,
    ),
    MoedaCarteiraConfig(
      codigo: 'EUR',
      nome: 'Euro',
      simbolo: '€',
      ativa: true,
    ),
  ];

  static final ValueNotifier<List<MoedaCarteiraConfig>> moedasNotifier =
      ValueNotifier<List<MoedaCarteiraConfig>>(List.of(_padrao));

  static bool _carregado = false;
  static String _cpfAtivo = '';

  static String get _chavePrefs {
    final escopo = _cpfAtivo.length == 11 ? _cpfAtivo : 'visitante';
    return '${_chavePrefsBase}_$escopo';
  }

  static void definirCpfAtivo(String? cpf) {
    final norm = (cpf ?? '').replaceAll(RegExp(r'\D'), '');
    if (_cpfAtivo != norm) {
      _cpfAtivo = norm;
      invalidarCache();
    }
  }

  static void invalidarCache() {
    _carregado = false;
    moedasNotifier.value = List.of(_padrao);
  }

  static Future<void> garantirCarregado() async {
    if (_carregado) return;
    _carregado = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_chavePrefs);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as List<dynamic>;
      final lista = decoded
          .whereType<Map<String, dynamic>>()
          .map(MoedaCarteiraConfig.fromJson)
          .toList();
      if (lista.isNotEmpty) {
        if (!lista.any((m) => m.codigo == 'BRL')) {
          lista.insert(0, _padrao.first);
        }
        moedasNotifier.value = lista;
      }
    } catch (_) {
      // Mantém padrão em memória em caso de falha de leitura.
    }
  }

  static Future<void> _salvar(List<MoedaCarteiraConfig> novaLista) async {
    moedasNotifier.value = List.unmodifiable(novaLista);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _chavePrefs,
        jsonEncode(novaLista.map((m) => m.toJson()).toList()),
      );
    } catch (_) {
      // Ignora erro de persistência pontual sem travar UI.
    }
  }

  static List<MoedaCarteiraConfig> get moedasAtivas =>
      moedasNotifier.value.where((m) => m.ativa).toList();

  static Future<void> adicionar(MoedaCarteiraConfig moeda) async {
    await garantirCarregado();
    final atual = List<MoedaCarteiraConfig>.from(moedasNotifier.value);
    if (atual.any((m) => m.codigo == moeda.codigo)) return;
    atual.add(moeda);
    await _salvar(atual);
  }

  static Future<void> alternarAtiva(String codigo, bool ativa) async {
    await garantirCarregado();
    if (codigo == 'BRL' && !ativa) return;
    final atual = moedasNotifier.value
        .map((m) => m.codigo == codigo ? m.copyWith(ativa: ativa) : m)
        .toList();
    await _salvar(atual);
  }

  static Future<void> remover(String codigo) async {
    await garantirCarregado();
    if (codigo == 'BRL') return;
    final atual =
        moedasNotifier.value.where((m) => m.codigo != codigo).toList();
    await _salvar(atual);
  }
}
