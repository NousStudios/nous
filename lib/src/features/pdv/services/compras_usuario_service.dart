import 'dart:convert';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/chat/services/chat_repositorio_sqlite.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';

class CarrinhoPendenteLoja {
  final String lojaId;
  final Loja? loja;
  final List<ItemVendido> itens;

  const CarrinhoPendenteLoja({
    required this.lojaId,
    required this.loja,
    required this.itens,
  });

  double get total => itens.fold(0.0, (s, i) => s + i.subtotal);
  int get quantidadeTotal => itens.fold(0, (s, i) => s + i.quantidade);
}

class RegistroCompraUsuario {
  final String lojaId;
  final String nomeLoja;
  final PedidoLoja pedido;

  const RegistroCompraUsuario({
    required this.lojaId,
    required this.nomeLoja,
    required this.pedido,
  });
}

class ComprasUsuarioService {
  ComprasUsuarioService._();

  static const String prefixoCarrinho = 'vitrine_carrinho_pendente_';

  /// Retorna o identificador isolado do dono do carrinho (CPF normalizado ou 'visitante').
  static String escopoCarrinho(String? cpfUsuario) {
    final limpo = (cpfUsuario ?? '').replaceAll(RegExp(r'\D'), '');
    return limpo.length == 11 ? limpo : 'visitante';
  }

  /// Monta a chave soberana do carrinho isolada por conta/visitante e loja.
  static String chaveCarrinho({
    required String lojaId,
    String? cpfUsuario,
  }) {
    return '$prefixoCarrinho${escopoCarrinho(cpfUsuario)}_$lojaId';
  }

  static Future<void> salvarCarrinhoPendente(
    String lojaId,
    List<ItemVendido> itens, {
    String? cpfUsuario,
  }) async {
    final chave = chaveCarrinho(lojaId: lojaId, cpfUsuario: cpfUsuario);
    if (itens.isEmpty) {
      await PreferenciasSoberanasService.salvarTexto(chave, '');
      return;
    }
    await PreferenciasSoberanasService.salvarTexto(
      chave,
      jsonEncode(itens.map((e) => e.toJson()).toList()),
    );
  }

  /// Remove todos os carrinhos pendentes pertencentes ao [cpfUsuario] (ou 'visitante').
  static Future<void> limparCarrinhosDoUsuario(String? cpfUsuario) async {
    final prefixoEscopo = '$prefixoCarrinho${escopoCarrinho(cpfUsuario)}_';
    await PreferenciasSoberanasService.removerPorPrefixo(prefixoEscopo);
  }

  /// Transfere/mescla itens adicionados no modo visitante para o CPF recém-autenticado,
  /// removendo as chaves `visitante` para nunca vazar para outra conta depois.
  static Future<int> migrarCarrinhosVisitanteParaCpf(String cpfUsuario) async {
    final cpfLimpo = cpfUsuario.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.length != 11) return 0;
    const prefixoVisitante = '${prefixoCarrinho}visitante_';
    final prefixoDestino = '$prefixoCarrinho${cpfLimpo}_';
    var migrados = 0;
    try {
      final db = await BancoDadosService.db;
      final rows = await db.query(
        'preferencias_usuario',
        columns: ['chave', 'valor'],
        where: 'chave LIKE ?',
        whereArgs: ['$prefixoVisitante%'],
      );
      for (final row in rows) {
        final chaveVis = row['chave']?.toString() ?? '';
        final rawVis = row['valor']?.toString() ?? '';
        if (!chaveVis.startsWith(prefixoVisitante) || rawVis.trim().isEmpty) {
          continue;
        }
        final lojaId = chaveVis.substring(prefixoVisitante.length);
        if (lojaId.isEmpty) continue;
        final decodedVis = jsonDecode(rawVis);
        if (decodedVis is! List || decodedVis.isEmpty) continue;
        final itensVis = decodedVis
            .whereType<Map>()
            .map((m) => ItemVendido.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        if (itensVis.isEmpty) continue;

        final chaveDest = '$prefixoDestino$lojaId';
        final rawDest = await PreferenciasSoberanasService.obterTexto(chaveDest);
        final itensDest = <ItemVendido>[];
        if (rawDest != null && rawDest.trim().isNotEmpty) {
          final decodedDest = jsonDecode(rawDest);
          if (decodedDest is List) {
            itensDest.addAll(
              decodedDest
                  .whereType<Map>()
                  .map((m) => ItemVendido.fromJson(Map<String, dynamic>.from(m))),
            );
          }
        }
        for (final iv in itensVis) {
          final idx = itensDest.indexWhere(
            (d) =>
                d.itemId == iv.itemId &&
                d.varianteNome == iv.varianteNome &&
                d.observacao == iv.observacao &&
                jsonEncode(d.acompanhamentos.map((a) => a.toJson()).toList()) ==
                    jsonEncode(
                      iv.acompanhamentos.map((a) => a.toJson()).toList(),
                    ),
          );
          if (idx == -1) {
            itensDest.add(iv);
          } else {
            itensDest[idx] = itensDest[idx].copyWith(
              quantidade: itensDest[idx].quantidade + iv.quantidade,
            );
          }
        }
        await salvarCarrinhoPendente(lojaId, itensDest, cpfUsuario: cpfLimpo);
        migrados++;
      }
      if (rows.isNotEmpty) {
        await PreferenciasSoberanasService.removerPorPrefixo(prefixoVisitante);
      }
    } catch (_) {}
    return migrados;
  }

  static Future<List<CarrinhoPendenteLoja>> carregarCarrinhosPendentes(
    PdvProvider pdv, {
    String? cpfUsuario,
  }) async {
    final resultado = <CarrinhoPendenteLoja>[];
    final cpfEfetivo = cpfUsuario ?? pdv.cpfAtual;
    final prefixoEscopo = '$prefixoCarrinho${escopoCarrinho(cpfEfetivo)}_';
    try {
      final db = await BancoDadosService.db;
      final cacheLojas = <String, Loja?>{};
      final rows = await db.query(
        'preferencias_usuario',
        columns: ['chave', 'valor'],
        where: 'chave LIKE ?',
        whereArgs: ['$prefixoEscopo%'],
      );
      for (final row in rows) {
        final chave = row['chave']?.toString() ?? '';
        final raw = row['valor']?.toString() ?? '';
        if (!chave.startsWith(prefixoEscopo) || raw.trim().isEmpty) continue;
        final lojaId = chave.substring(prefixoEscopo.length);
        if (lojaId.isEmpty) continue;
        final decoded = jsonDecode(raw);
        if (decoded is! List || decoded.isEmpty) continue;
        final itens = decoded
            .whereType<Map>()
            .map((m) => ItemVendido.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        if (itens.isEmpty) continue;

        final loja = pdv.buscarPorId(lojaId) ??
            (cacheLojas.containsKey(lojaId)
                ? cacheLojas[lojaId]
                : (cacheLojas[lojaId] =
                    await LojasService.carregarLojaPorId(lojaId)));
        resultado.add(
          CarrinhoPendenteLoja(
            lojaId: lojaId,
            loja: loja,
            itens: itens,
          ),
        );
      }
    } catch (_) {}
    return resultado;
  }

  static Future<List<RegistroCompraUsuario>> carregarHistoricoCompras({
    required String cpfUsuario,
    required PdvProvider pdv,
  }) async {
    final cpfLimpo = cpfUsuario.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.isEmpty) return [];

    final mapaPorPedidoId = <String, RegistroCompraUsuario>{};

    // 1. Pedidos nas lojas sincronizadas onde o cliente possui este CPF
    for (final loja in pdv.lojas) {
      if (loja.id == PdvProvider.idLojaColetivaNous) continue;
      final idsClientesUsuario = loja.clientesLoja
          .where((c) => c.cnpj.replaceAll(RegExp(r'\D'), '') == cpfLimpo)
          .map((c) => c.id)
          .toSet();
      if (idsClientesUsuario.isEmpty) continue;

      for (final p in loja.pedidosLoja) {
        if (idsClientesUsuario.contains(p.clienteId)) {
          mapaPorPedidoId[p.id] = RegistroCompraUsuario(
            lojaId: loja.id,
            nomeLoja: loja.nome,
            pedido: p,
          );
        }
      }
    }

    // 2. Comandas enviadas pelo usuário nos chats com lojas
    try {
      final db = await ChatRepositorioSqlite.obterDb();
      final cacheLojas = <String, Loja?>{};
      final rows = await db.query(
        'mensagens_chat',
        where: "tipo = 'comanda' AND dados_pedido_json IS NOT NULL AND dados_pedido_json != ''",
        orderBy: 'data_hora DESC',
        limit: 100,
      );
      for (final r in rows) {
        final remNorm = (r['remetente_id']?.toString() ?? '')
            .replaceAll(RegExp(r'\D'), '');
        final convId = r['conversa_id']?.toString() ?? '';
        final pertenceAoUsuario =
            remNorm == cpfLimpo || convId.endsWith('_usuario_$cpfLimpo');
        if (!pertenceAoUsuario) continue;

        final jsonStr = r['dados_pedido_json']?.toString() ?? '';
        if (jsonStr.isEmpty) continue;
        final map = jsonDecode(jsonStr);
        if (map is! Map<String, dynamic>) continue;
        final pedidoChat = PedidoLoja.fromJson(map);
        final lid = pedidoChat.lojaId;
        final loja = lid.isNotEmpty
            ? (pdv.buscarPorId(lid) ??
                (cacheLojas.containsKey(lid)
                    ? cacheLojas[lid]
                    : (cacheLojas[lid] =
                        await LojasService.carregarLojaPorId(lid))))
            : null;

        mapaPorPedidoId.putIfAbsent(
          pedidoChat.id,
          () => RegistroCompraUsuario(
            lojaId: lid,
            nomeLoja: pedidoChat.nomeVendedor.isNotEmpty
                ? pedidoChat.nomeVendedor
                : (loja?.nome ?? 'Loja Nous'),
            pedido: pedidoChat,
          ),
        );
      }
    } catch (_) {}

    final lista = mapaPorPedidoId.values.toList()
      ..sort((a, b) => b.pedido.dataHora.compareTo(a.pedido.dataHora));
    return lista;
  }
}
