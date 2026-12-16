import 'dart:io';

import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/services/som_service.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_html_template.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Roteador do Cardápio Web público ("Anota Aí" do Nous) servido direto pelo balcão.
class RoteadorCardapioWeb {
  RoteadorCardapioWeb._();

  static final Map<String, Future<void>> _filasWebPorLoja = {};

  static Future<void> _enfileirarPorLoja(
    String lojaId,
    Future<void> Function() acao,
  ) {
    final anterior = _filasWebPorLoja[lojaId] ?? Future<void>.value();
    final proxima = anterior.catchError((_) {}).then((_) => acao());
    _filasWebPorLoja[lojaId] = proxima;
    proxima.whenComplete(() {
      if (identical(_filasWebPorLoja[lojaId], proxima)) {
        _filasWebPorLoja.remove(lojaId);
      }
    });
    return proxima;
  }

  static double _parsePreco(String texto) {
    var limpo = texto.replaceAll(RegExp(r'[^0-9,.]'), '');
    if (limpo.contains(',')) {
      limpo = limpo.replaceAll('.', '').replaceAll(',', '.');
    }
    return double.tryParse(limpo) ?? 0.0;
  }

  static Loja? _resolverLojaAlvo(
    HttpRequest request,
    ServidorRedeLocal servidor,
  ) {
    final lojaIdParam = request.uri.queryParameters['lojaId']?.trim() ?? '';
    if (lojaIdParam.isNotEmpty) {
      final buscada = servidor.pdvProvider?.buscarPorId(lojaIdParam);
      if (buscada != null &&
          !LojasService.ehLojaHostFalsa(
            buscada.id,
            buscada.tags,
            buscada.nome,
          )) {
        return buscada;
      }
    }
    final ativa = servidor.lojaAtiva;
    if (ativa != null &&
        !LojasService.ehLojaHostFalsa(ativa.id, ativa.tags, ativa.nome)) {
      return ativa;
    }
    return null;
  }

  /// Atende `/`, `/cardapio`, `/api/web/catalogo` e `/api/web/pedido`.
  static Future<bool> atender(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final path = request.uri.path;
    final method = request.method;

    if ((path == '/' || path == '/cardapio') && method == 'GET') {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.html;
      request.response.write(CardapioWebHtmlTemplate.html);
      await request.response.close();
      return true;
    }

    if (path == '/api/web/catalogo' && method == 'GET') {
      final loja = _resolverLojaAlvo(request, servidor);
      if (loja == null) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem': 'Nenhuma loja ativa no balcão no momento.',
          },
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      final publica = loja.toVisaoPublica();
      final categorias = publica.categoriasLoja
          .where((c) => c.ativo && !c.excluido)
          .toList();
      final mapaItens = {
        for (final it in publica.itensLoja) it.id: it,
      };

      // Mapeia categoria por itemId a partir de CategoriaLoja.itemIds
      final categoriaPorItem = <String, String>{};
      final gruposPorItem = <String, Set<String>>{};
      for (final cat in categorias) {
        for (final itId in cat.itemIds) {
          categoriaPorItem.putIfAbsent(itId, () => cat.nome);
          if (cat.grupoIds.isNotEmpty) {
            gruposPorItem.putIfAbsent(itId, () => <String>{}).addAll(cat.grupoIds);
          }
        }
      }

      final gruposJson = publica.gruposComponentesLoja
          .where((g) => g.ativo && !g.excluido)
          .map(
            (g) => {
              'id': g.id,
              'nome': g.nome,
              'obrigatorio': false,
              'maxEscolhas': 0,
              'opcoes': g.itemIds
                  .map((id) => mapaItens[id])
                  .whereType<ItemLoja>()
                  .where((o) => !o.oculto && o.ativoEfetivo)
                  .map(
                    (o) => {
                      'id': o.id,
                      'nome': o.nome,
                      'precoAdicional': _parsePreco(o.preco),
                    },
                  )
                  .toList(),
            },
          )
          .toList();

      final itens = publica.itensLoja
          .where((i) => !i.oculto && i.ativoEfetivo)
          .toList();

      final enderecoTexto = [
        publica.endereco,
        if (publica.numero.isNotEmpty) publica.numero,
        if (publica.cidade.isNotEmpty) publica.cidade,
      ].where((s) => s.trim().isNotEmpty).join(', ');

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'loja': {
          'id': publica.id,
          'nome': publica.nome,
          'segmento': publica.categorias.isNotEmpty
              ? publica.categorias
              : 'Restaurante',
          'logo': publica.logo,
          'aberta': publica.aberta,
          'horario': publica.agendamento.ativo
              ? '${publica.agendamento.horarioInicio} às ${publica.agendamento.horarioFim}'
              : '',
          'endereco': enderecoTexto,
          'cnpj': publica.cnpj,
          'telefone': publica.telefone,
        },
        'formasPagamento': const [
          'Pix',
          'Dinheiro',
          'Cartão de Débito',
          'Cartão de Crédito',
        ],
        'categorias': categorias
            .map((c) => {'id': c.id, 'nome': c.nome, 'foto': c.foto})
            .toList(),
        'gruposComponentes': gruposJson,
        'itens': itens
            .map(
              (i) => {
                'id': i.id,
                'nome': i.nome,
                'descricao': i.descricao,
                'preco': _parsePreco(i.preco),
                'categoria': categoriaPorItem[i.id] ?? '',
                'foto': i.imagens.isNotEmpty ? i.imagens.first : '',
                'gruposIds': (gruposPorItem[i.id] ?? const <String>{}).toList(),
              },
            )
            .toList(),
      });
      return true;
    }

    if (path == '/api/web/pedido' && method == 'POST') {
      return _atenderPostPedidoWeb(request, servidor: servidor);
    }

    return false;
  }

  static Future<bool> _atenderPostPedidoWeb(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);

      final lojaBase = _resolverLojaAlvo(request, servidor);
      if (lojaBase == null || servidor.pdvProvider == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Loja indisponível no balcão.'},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      if (!lojaBase.aberta) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'A loja está fechada no momento.'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      final cliMap = dados['cliente'] as Map<String, dynamic>? ?? const {};
      final nomeCli = (cliMap['nome']?.toString() ?? '').trim();
      final telefoneCli = (cliMap['telefone']?.toString() ?? '').trim();
      final telLimpo = telefoneCli.replaceAll(RegExp(r'\D'), '');
      final tipoEntrega =
          (cliMap['tipoEntrega']?.toString() ?? 'entrega').trim();
      final enderecoCli = (cliMap['endereco']?.toString() ?? '').trim();
      final cepCli = (cliMap['cep']?.toString() ?? '').trim();
      final formaPag =
          (dados['formaPagamento']?.toString() ?? 'A combinar').trim();
      final comentarioGeral = (dados['comentario']?.toString() ?? '').trim();

      if (nomeCli.isEmpty || telLimpo.length < 8) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Informe nome e telefone válidos.'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }
      if (tipoEntrega == 'entrega' && enderecoCli.isEmpty) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Informe o endereço para entrega.'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      final itensRaw = dados['itens'] as List<dynamic>? ?? const [];
      if (itensRaw.isEmpty) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Adicione ao menos um item.'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      PedidoLoja? pedidoCriado;
      await _enfileirarPorLoja(lojaBase.id, () async {
        final loja = _resolverLojaAlvo(request, servidor) ?? lojaBase;
        final mapaItens = <String, ItemLoja>{
          for (final it in loja.itensLoja) it.id: it,
        };

        final itensPedido = <ItemVendido>[];
        double total = 0.0;
        final comandaBuffer = StringBuffer();

        for (final raw in itensRaw) {
          if (raw is! Map) continue;
          final itemId = raw['itemId']?.toString() ?? '';
          final qtd = (raw['quantidade'] as num?)?.toInt() ?? 0;
          final obsItem = (raw['comentario']?.toString() ?? '').trim();
          final opcoesIds = (raw['opcoesIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList();

          final itemCatalogo = mapaItens[itemId];
          if (itemCatalogo == null ||
              !itemCatalogo.ativoEfetivo ||
              itemCatalogo.oculto ||
              qtd <= 0) {
            continue;
          }

          final precoItemBase = _parsePreco(itemCatalogo.preco);
          final acompanhamentos = <AcompanhamentoEscolhido>[];
          double adicional = 0.0;
          for (final opId in opcoesIds) {
            final opItem = mapaItens[opId];
            if (opItem != null && opItem.ativoEfetivo && !opItem.oculto) {
              final precoOp = _parsePreco(opItem.preco);
              adicional += precoOp;
              acompanhamentos.add(
                AcompanhamentoEscolhido(
                  itemId: opItem.id,
                  nomeItem: opItem.nome,
                  precoItem: precoOp,
                  quantidadePorUnidade: 1,
                ),
              );
            }
          }

          final precoUnit = precoItemBase + adicional;
          final sub = precoUnit * qtd;
          total += sub;

          itensPedido.add(
            ItemVendido(
              itemId: itemCatalogo.id,
              nomeItem: itemCatalogo.nome,
              foto: itemCatalogo.imagens.isNotEmpty
                  ? itemCatalogo.imagens.first
                  : '',
              precoItem: precoItemBase,
              quantidade: qtd,
              acompanhamentos: acompanhamentos,
              observacao: obsItem,
            ),
          );

          comandaBuffer.writeln(
            '${qtd}x ${itemCatalogo.nome} - R\$ ${sub.toStringAsFixed(2)}',
          );
          if (acompanhamentos.isNotEmpty) {
            comandaBuffer.writeln(
              '   + ${acompanhamentos.map((a) => a.nomeItem).join(', ')}',
            );
          }
          if (obsItem.isNotEmpty) {
            comandaBuffer.writeln('   Obs: $obsItem');
          }
        }

        if (itensPedido.isEmpty) {
          return;
        }

        final agora = RelogioRedeService.agora();
        final enderecoCompleto = cepCli.isNotEmpty && enderecoCli.isNotEmpty
            ? '$enderecoCli (CEP $cepCli)'
            : enderecoCli;

        // Cadastra ou atualiza cliente na lista de Clientes da loja
        final clientes = List<Cliente>.from(loja.clientesLoja);
        final idxCli = clientes.indexWhere(
          (c) => c.telefone.replaceAll(RegExp(r'\D'), '') == telLimpo,
        );
        final String clienteId;
        if (idxCli != -1) {
          final antigo = clientes[idxCli];
          clienteId = antigo.id;
          clientes[idxCli] = antigo.copyWith(
            nome: nomeCli,
            telefone: telefoneCli,
            endereco:
                enderecoCompleto.isNotEmpty ? enderecoCompleto : antigo.endereco,
            descricao: cepCli.isNotEmpty ? 'CEP: $cepCli' : antigo.descricao,
            atualizadaEm: agora.toUtc(),
          );
        } else {
          clienteId = 'cli_${gerarIdUnico()}';
          clientes.add(
            Cliente(
              id: clienteId,
              nome: nomeCli,
              telefone: telefoneCli,
              endereco: enderecoCompleto,
              descricao: cepCli.isNotEmpty ? 'CEP: $cepCli' : '',
              atualizadaEm: agora.toUtc(),
            ),
          );
        }

        comandaBuffer.writeln('----------------------------');
        comandaBuffer.writeln(
          tipoEntrega == 'entrega'
              ? 'Entrega: $enderecoCompleto'
              : 'Retirada no balcão',
        );
        comandaBuffer.writeln('Cliente: $nomeCli • $telefoneCli');
        comandaBuffer.writeln('Pagamento: $formaPag');
        if (comentarioGeral.isNotEmpty) {
          comandaBuffer.writeln('Obs: $comentarioGeral');
        }
        comandaBuffer.writeln('TOTAL: R\$ ${total.toStringAsFixed(2)}');

        final pedidos = List<PedidoLoja>.from(loja.pedidosLoja);
        var maiorNum = 0;
        for (final p in pedidos) {
          if (p.numero > maiorNum) maiorNum = p.numero;
        }
        final proximoNumero = maiorNum + 1;
        final resumo = itensPedido.length > 1
            ? '${itensPedido.first.nomeItem} +${itensPedido.length - 1}'
            : itensPedido.first.nomeItem;

        final novoPedido = PedidoLoja(
          id: '${agora.millisecondsSinceEpoch}_${gerarIdUnico()}',
          numero: proximoNumero,
          clienteId: clienteId,
          clienteNome: nomeCli,
          produtoNome: resumo,
          dataHora: agora,
          valor: total,
          status: StatusPedido.novo,
          comanda: comandaBuffer.toString().trim(),
          comentario: comentarioGeral,
          formaPagamento: formaPag,
          itens: itensPedido,
          nomeVendedor: loja.nome,
          cnpjVendedor: loja.cnpj,
          lojaId: loja.id,
          atualizadaEm: agora.toUtc(),
        );

        pedidos.insert(0, novoPedido);
        await servidor.pdvProvider!.atualizarListasLoja(
          loja.id,
          pedidos: pedidos,
          clientes: clientes,
        );
        SomService.tocarEvento(SomService.eventoNovoPedido, loja: loja);
        servidor.notificarTodos({
          'tipo': 'pedido_adicionado',
          'lojaId': loja.id,
          'pedido': novoPedido.toJson(),
        });
        pedidoCriado = novoPedido;
      });

      if (pedidoCriado == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Nenhum item válido no pedido.'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'pedidoId': pedidoCriado!.id,
        'numero': pedidoCriado!.numero,
        'valor': pedidoCriado!.valor,
        'comanda': pedidoCriado!.comanda,
      });
      return true;
    } catch (e) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'mensagem': 'Erro ao processar pedido web: $e'},
        statusCode: HttpStatus.badRequest,
      );
      return true;
    }
  }
}
