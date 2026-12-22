import 'dart:io';

import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/services/som_service.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_frete_cliente_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_html_template.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_pedidos_chat_helper.dart';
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

  /// Atende `/`, `/cardapio`, `/api/web/catalogo`, `/api/web/calcular-frete` e `/api/web/pedido`.
  static Future<bool> atender(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final path = request.uri.path;
    final method = request.method;

    if ((path == '/' || path == '/catalogo' || path == '/cardapio') &&
        method == 'GET') {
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

      // Mapeia categoria principal por itemId a partir de CategoriaLoja.itemIds.
      // Se um item estiver em mais de uma categoria, prioriza a que possui preço > 0
      // para que "Destaques" sempre reflita o preço da categoria vinculada.
      final categoriaObjPorItem = <String, CategoriaLoja>{};
      final gruposPorItem = <String, Set<String>>{};
      for (final cat in categorias) {
        final catTemPreco = _parsePreco(cat.preco) > 0;
        for (final itId in cat.itemIds) {
          final atual = categoriaObjPorItem[itId];
          if (atual == null) {
            categoriaObjPorItem[itId] = cat;
          } else if (_parsePreco(atual.preco) <= 0 && catTemPreco) {
            categoriaObjPorItem[itId] = cat;
          }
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
          .where(
            (i) =>
                !i.oculto &&
                i.ativoEfetivo &&
                categoriaObjPorItem.containsKey(i.id),
          )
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
          'permitirAgendamentoWeb': publica.permitirAgendamentoWeb,
          'tempoConclusaoMinutos': publica.tempoConclusaoMinutos,
          'pedidoMinimoEntrega': publica.pedidoMinimoEntrega,
          'temCoordenadasLoja':
              publica.latitude != null && publica.longitude != null,
          'faixasFreteKm': publica.faixasFreteKm
              .map((f) => f.toJson())
              .toList(),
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
            .map(
              (c) => {
                'id': c.id,
                'nome': c.nome,
                'preco': _parsePreco(c.preco),
                'foto': c.foto,
                'itemIds': c.itemIds,
              },
            )
            .toList(),
        'banners': publica.bannersAtivos
            .map(
              (b) => {
                'id': b.id,
                'titulo': b.titulo,
                'texto': b.texto,
                'imagem': b.imagem,
              },
            )
            .toList(),
        'gruposComponentes': gruposJson,
        'itens': itens
            .map(
              (i) {
                final cat = categoriaObjPorItem[i.id];
                return {
                  'id': i.id,
                  'nome': i.nome,
                  'descricao': i.descricao,
                  'preco': _parsePreco(i.preco),
                  'precoCategoria': cat != null ? _parsePreco(cat.preco) : 0.0,
                  'categoriaId': cat?.id ?? '',
                  'categoria': cat?.nome ?? '',
                  'destaque': i.destaque,
                  'foto': i.imagens.isNotEmpty ? i.imagens.first : '',
                  'gruposIds':
                      (gruposPorItem[i.id] ?? const <String>{}).toList(),
                };
              },
            )
            .toList(),
      });
      return true;
    }

    if (path == '/api/web/calcular-frete' && method == 'POST') {
      return _atenderCalcularFrete(request, servidor: servidor);
    }

    if (path == '/api/web/cliente-por-cpf' && method == 'POST') {
      return _atenderBuscarClientePorCpf(request, servidor: servidor);
    }

    if (path == '/api/web/pedido' && method == 'POST') {
      return _atenderPostPedidoWeb(request, servidor: servidor);
    }

    if (path == '/api/web/pedido/status' && method == 'GET') {
      return CardapioWebPedidosChatHelper.atenderStatusPedido(
        request,
        loja: _resolverLojaAlvo(request, servidor),
      );
    }

    if (path == '/api/web/pedidos/historico' && method == 'POST') {
      return CardapioWebPedidosChatHelper.atenderHistoricoPedidos(
        request,
        loja: _resolverLojaAlvo(request, servidor),
      );
    }

    if (path == '/api/web/pedido/mensagens' && method == 'GET') {
      return CardapioWebPedidosChatHelper.atenderListarMensagens(
        request,
        loja: _resolverLojaAlvo(request, servidor),
      );
    }

    if (path == '/api/web/pedido/mensagem' && method == 'POST') {
      return CardapioWebPedidosChatHelper.atenderEnviarMensagem(
        request,
        loja: _resolverLojaAlvo(request, servidor),
        servidor: servidor,
      );
    }

    return false;
  }

  static Future<bool> _atenderCalcularFrete(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);

      final loja = _resolverLojaAlvo(request, servidor);
      if (loja == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Loja indisponível.'},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      final cpf = (dados['cpf']?.toString() ?? '').trim();
      final telefone = (dados['telefone']?.toString() ?? '').trim();
      final endereco = (dados['endereco']?.toString() ?? '').trim();
      final cep = (dados['cep']?.toString() ?? '').trim();
      final tipoEntrega =
          (dados['tipoEntrega']?.toString() ?? 'entrega').trim();
      final lat = (dados['latitude'] as num?)?.toDouble();
      final lng = (dados['longitude'] as num?)?.toDouble();

      final idx = CardapioWebFreteClienteHelper.buscarIndiceClienteNaLoja(
        loja.clientesLoja,
        cpf: cpf,
        telefone: telefone,
        endereco: endereco,
      );
      final clienteLoja = idx != -1 ? loja.clientesLoja[idx] : null;
      final incluirRota = dados['incluirRota'] == true;
      final coords = (tipoEntrega == 'entrega' &&
              (incluirRota ||
                  (!(clienteLoja != null && clienteLoja.fretePadrao > 0) &&
                      loja.faixasFreteKm.isNotEmpty)))
          ? await CardapioWebFreteClienteHelper.resolverCoordenadas(
              loja: loja,
              tipoEntrega: tipoEntrega,
              enderecoCliente: endereco,
              cepCliente: cep,
              latitudeCliente: lat,
              longitudeCliente: lng,
            )
          : (loja: null, cliente: null);
      final res = await CardapioWebFreteClienteHelper.calcularFreteComRota(
        loja: loja,
        clienteNaLoja: clienteLoja,
        tipoEntrega: tipoEntrega,
        latitudeLoja: coords.loja?.latitude,
        longitudeLoja: coords.loja?.longitude,
        latitudeCliente: coords.cliente?.latitude ?? lat,
        longitudeCliente: coords.cliente?.longitude ?? lng,
        incluirGeometria: incluirRota,
      );

      // Por privacidade, nunca devolvemos nome/endereço/telefone da ficha.
      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        ...res.toJson(),
      });
      return true;
    } catch (e) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'mensagem': 'Erro ao calcular frete: $e'},
        statusCode: HttpStatus.badRequest,
      );
      return true;
    }
  }

  static Future<bool> _atenderBuscarClientePorCpf(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);

      final loja = _resolverLojaAlvo(request, servidor);
      if (loja == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'encontrado': false},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      final cpf = (dados['cpf']?.toString() ?? '').trim();
      final perfil =
          await CardapioWebFreteClienteHelper.buscarPerfilAutopreenchimentoPorCpf(
        loja: loja,
        todasLojas: servidor.pdvProvider?.lojas ?? [loja],
        cpfBruto: cpf,
      );

      if (perfil == null) {
        ServidorRedeLocal.responderJson(request, {
          'sucesso': true,
          'encontrado': false,
        });
        return true;
      }

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        ...perfil,
      });
      return true;
    } catch (e) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'encontrado': false, 'mensagem': '$e'},
        statusCode: HttpStatus.badRequest,
      );
      return true;
    }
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

      final cliMap = dados['cliente'] as Map<String, dynamic>? ?? const {};
      final nomeCli = (cliMap['nome']?.toString() ?? '').trim();
      final cpfCli = (cliMap['cpf']?.toString() ?? '').trim();
      final cpfLimpo = CardapioWebFreteClienteHelper.somenteDigitos(cpfCli);
      final telefoneCli = (cliMap['telefone']?.toString() ?? '').trim();
      final telLimpo = CardapioWebFreteClienteHelper.somenteDigitos(telefoneCli);
      final tipoEntrega =
          (cliMap['tipoEntrega']?.toString() ?? 'entrega').trim();
      final enderecoCli = (cliMap['endereco']?.toString() ?? '').trim();
      final cepCli = (cliMap['cep']?.toString() ?? '').trim();
      final latCli = (cliMap['latitude'] as num?)?.toDouble();
      final lngCli = (cliMap['longitude'] as num?)?.toDouble();
      final formaPag =
          (dados['formaPagamento']?.toString() ?? 'A combinar').trim();
      final trocoPara = (dados['trocoPara'] as num?)?.toDouble() ?? 0.0;
      final comentarioGeral = (dados['comentario']?.toString() ?? '').trim();
      final agendadoParaStr = (dados['agendadoPara']?.toString() ?? '').trim();
      final DateTime? agendadoPara = agendadoParaStr.isNotEmpty
          ? DateTime.tryParse(agendadoParaStr)
          : null;
      final ehAgendado = agendadoPara != null &&
          agendadoPara.isAfter(RelogioRedeService.agora());

      if (!lojaBase.aberta &&
          !(lojaBase.permitirAgendamentoWeb && ehAgendado)) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem': lojaBase.permitirAgendamentoWeb
                ? 'A loja está fechada no momento. Escolha uma data/hora futura para agendar.'
                : 'A loja está fechada no momento.',
          },
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      if (agendadoParaStr.isNotEmpty && !lojaBase.permitirAgendamentoWeb) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem': 'Esta loja não aceita pedidos agendados pelo catálogo web.',
          },
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      if (!CardapioWebFreteClienteHelper.validarCpf(cpfCli)) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Informe um CPF válido.'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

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
      String? erroPedidoMinimo;
      await _enfileirarPorLoja(lojaBase.id, () async {
        final loja = _resolverLojaAlvo(request, servidor) ?? lojaBase;
        final mapaItens = <String, ItemLoja>{
          for (final it in loja.itensLoja) it.id: it,
        };
        final categoriasAtivas = loja.categoriasLoja
            .where((c) => c.ativo && !c.excluido)
            .toList();

        const duplo = '========================================';
        const simples = '----------------------------------------';
        String linhaFmt(String esq, String dir) {
          const col = 40;
          final espaco = col - dir.length;
          if (esq.length >= espaco) {
            return '${esq.substring(0, (espaco - 1).clamp(1, esq.length))} $dir';
          }
          return '${esq.padRight(espaco)}$dir';
        }
        String moeda(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

        final itensPedido = <ItemVendido>[];
        double total = 0.0;
        final itensBuffer = StringBuffer();

        for (final raw in itensRaw) {
          if (raw is! Map) continue;
          final itemId = raw['itemId']?.toString() ?? '';
          final categoriaIdReq = (raw['categoriaId']?.toString() ?? '').trim();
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

          CategoriaLoja? catSelecionada;
          if (categoriaIdReq.isNotEmpty) {
            for (final c in categoriasAtivas) {
              if (c.id == categoriaIdReq && c.itemIds.contains(itemId)) {
                catSelecionada = c;
                break;
              }
            }
          }
          catSelecionada ??= categoriasAtivas.cast<CategoriaLoja?>().firstWhere(
                (c) => c!.itemIds.contains(itemId),
                orElse: () => null,
              );

          final precoItemBase = _parsePreco(itemCatalogo.preco);
          final precoCategoria =
              catSelecionada != null ? _parsePreco(catSelecionada.preco) : 0.0;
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

          final precoUnit = precoItemBase + precoCategoria + adicional;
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
              categoriaId: catSelecionada?.id,
              nomeCategoria: catSelecionada?.nome,
              precoCategoria: precoCategoria,
              quantidade: qtd,
              acompanhamentos: acompanhamentos,
              observacao: obsItem,
            ),
          );

          final subBase = (precoItemBase + precoCategoria) * qtd;
          itensBuffer.writeln(
            linhaFmt('${qtd}x ${itemCatalogo.nome}', moeda(subBase)),
          );
          for (final ac in acompanhamentos) {
            itensBuffer.writeln(
              linhaFmt(
                '   ${ac.quantidadePorUnidade}x ${ac.nomeItem} por unidade',
                moeda(ac.precoItem * ac.quantidadePorUnidade * qtd),
              ),
            );
          }
          if (obsItem.isNotEmpty) {
            itensBuffer.writeln('   Obs: $obsItem');
          }
          itensBuffer.writeln();
        }

        if (itensPedido.isEmpty) {
          return;
        }
        if (tipoEntrega == 'entrega' &&
            loja.pedidoMinimoEntrega > 0 &&
            total < loja.pedidoMinimoEntrega) {
          final minFmt =
              loja.pedidoMinimoEntrega.toStringAsFixed(2).replaceAll('.', ',');
          erroPedidoMinimo =
              'O pedido mínimo para entrega nesta loja é R\$ $minFmt.';
          return;
        }

        final agora = RelogioRedeService.agora();
        final enderecoCompleto = cepCli.isNotEmpty && enderecoCli.isNotEmpty
            ? '$enderecoCli (CEP $cepCli)'
            : enderecoCli;

        // Localiza cliente existente (CPF → telefone → endereço) sem duplicar.
        // Se não estiver nesta loja, verifica se o CPF já existe em outra loja do balcão.
        final clientes = List<Cliente>.from(loja.clientesLoja);
        final idxCli = CardapioWebFreteClienteHelper.buscarIndiceClienteNaLoja(
          clientes,
          cpf: cpfLimpo,
          telefone: telLimpo,
          endereco: enderecoCompleto,
        );
        final String clienteId;
        Cliente? clienteNaLoja;
        if (idxCli != -1) {
          final antigo = clientes[idxCli];
          clienteId = antigo.id;
          final atualizado = antigo.copyWith(
            nome: nomeCli,
            cnpj: antigo.cnpj.trim().isNotEmpty ? antigo.cnpj : cpfCli,
            telefone: telefoneCli,
            endereco:
                enderecoCompleto.isNotEmpty ? enderecoCompleto : antigo.endereco,
            descricao: cepCli.isNotEmpty ? 'CEP: $cepCli' : antigo.descricao,
            atualizadaEm: agora.toUtc(),
          );
          clientes[idxCli] = atualizado;
          clienteNaLoja = atualizado;
        } else {
          final outro =
              CardapioWebFreteClienteHelper.buscarClientePorCpfEmOutrasLojas(
            servidor.pdvProvider!.lojas,
            lojaAtualId: loja.id,
            cpf: cpfLimpo,
          );
          clienteId = outro?.id ?? 'cli_${gerarIdUnico()}';
          final novoCli = Cliente(
            id: clienteId,
            nome: nomeCli,
            cnpj: cpfCli,
            telefone: telefoneCli,
            endereco: enderecoCompleto,
            descricao: cepCli.isNotEmpty ? 'CEP: $cepCli' : '',
            atualizadaEm: agora.toUtc(),
          );
          clientes.add(novoCli);
          clienteNaLoja = novoCli;
        }

        final coords = (tipoEntrega == 'entrega' &&
                !(clienteNaLoja.fretePadrao > 0) &&
                loja.faixasFreteKm.isNotEmpty)
            ? await CardapioWebFreteClienteHelper.resolverCoordenadas(
                loja: loja,
                tipoEntrega: tipoEntrega,
                enderecoCliente: enderecoCli,
                cepCliente: cepCli,
                latitudeCliente: latCli,
                longitudeCliente: lngCli,
              )
            : (loja: null, cliente: null);
        final resFrete =
            await CardapioWebFreteClienteHelper.calcularFreteComRota(
          loja: loja,
          clienteNaLoja: clienteNaLoja,
          tipoEntrega: tipoEntrega,
          latitudeLoja: coords.loja?.latitude,
          longitudeLoja: coords.loja?.longitude,
          latitudeCliente: coords.cliente?.latitude ?? latCli,
          longitudeCliente: coords.cliente?.longitude ?? lngCli,
          incluirGeometria: false,
        );
        final valorFrete = resFrete.valor;
        final totalFinal = total + valorFrete;
        final ehDinheiro = formaPag.toLowerCase().contains('dinheiro');
        final troco = (ehDinheiro && trocoPara > totalFinal)
            ? (trocoPara - totalFinal)
            : 0.0;
        final valorRecebido =
            (ehDinheiro && trocoPara > totalFinal) ? trocoPara : 0.0;

        final pedidos = List<PedidoLoja>.from(loja.pedidosLoja);
        var maiorNum = 0;
        for (final p in pedidos) {
          if (p.numero > maiorNum) maiorNum = p.numero;
        }
        final proximoNumero = maiorNum + 1;
        final resumo = itensPedido.length > 1
            ? '${itensPedido.first.nomeItem} +${itensPedido.length - 1}'
            : itensPedido.first.nomeItem;

        String dd(int n) => n.toString().padLeft(2, '0');
        final dataFmt =
            '${dd(agora.day)}/${dd(agora.month)}/${agora.year} ${dd(agora.hour)}:${dd(agora.minute)}';
        final agendadoFmt = ehAgendado
            ? '${dd(agendadoPara.day)}/${dd(agendadoPara.month)}/${agendadoPara.year} ${dd(agendadoPara.hour)}:${dd(agendadoPara.minute)}'
            : '';
        final comentarioComAgendamento = ehAgendado
            ? 'Agendado para $agendadoFmt${comentarioGeral.isNotEmpty ? ' • $comentarioGeral' : ''}'
            : comentarioGeral;
        final rotuloFrete = resFrete.origem == 'a_combinar'
            ? 'A combinar'
            : (resFrete.origem == 'fora_da_area'
                ? 'Fora da area'
                : moeda(valorFrete));
        final comandaBuffer = StringBuffer()
          ..writeln(duplo)
          ..writeln(loja.nome.isEmpty ? 'Loja' : loja.nome)
          ..writeln('CNPJ: ${loja.cnpj}')
          ..writeln(duplo)
          ..writeln('Pedido #${proximoNumero.toString().padLeft(4, '0')}')
          ..writeln('Data: $dataFmt');
        if (ehAgendado) {
          comandaBuffer.writeln('AGENDADO PARA: $agendadoFmt');
        }
        comandaBuffer
          ..writeln(simples)
          ..writeln('Cliente: $nomeCli')
          ..writeln('CPF: $cpfCli')
          ..writeln('Telefone: $telefoneCli')
          ..writeln(
            tipoEntrega == 'entrega'
                ? 'Endereco: $enderecoCompleto'
                : 'Endereco: Retirada no balcao',
          )
          ..writeln(simples)
          ..writeln('ITENS')
          ..writeln()
          ..write(itensBuffer.toString())
          ..writeln(simples)
          ..writeln(linhaFmt('Subtotal', moeda(total)))
          ..writeln(linhaFmt('Frete', rotuloFrete))
          ..writeln(linhaFmt('TOTAL', moeda(totalFinal)))
          ..writeln('Pagamentos:')
          ..writeln(linhaFmt('  $formaPag', moeda(totalFinal)));
        if (troco > 0) {
          comandaBuffer
            ..writeln(linhaFmt('Troco para', moeda(valorRecebido)))
            ..writeln(linhaFmt('Troco', moeda(troco)));
        }
        if (comentarioComAgendamento.isNotEmpty) {
          comandaBuffer.writeln('Obs: $comentarioComAgendamento');
        }
        comandaBuffer
          ..writeln(duplo)
          ..writeln('nousstudios.com.br')
          ..write(duplo);

        final tokenWeb = 'tok_${gerarIdUnico()}_${gerarIdUnico()}';
        final novoPedido = PedidoLoja(
          id: '${agora.millisecondsSinceEpoch}_${gerarIdUnico()}',
          numero: proximoNumero,
          clienteId: clienteId,
          clienteNome: nomeCli,
          produtoNome: resumo,
          dataHora: ehAgendado ? agendadoPara : agora,
          valor: totalFinal,
          frete: valorFrete,
          troco: troco,
          valorPago: valorRecebido,
          status: StatusPedido.novo,
          comanda: comandaBuffer.toString().trim(),
          comentario: comentarioComAgendamento,
          formaPagamento: formaPag,
          itens: itensPedido,
          nomeVendedor: loja.nome,
          cnpjVendedor: loja.cnpj,
          lojaId: loja.id,
          tokenWeb: tokenWeb,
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

      if (erroPedidoMinimo != null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': erroPedidoMinimo},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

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
        'token': pedidoCriado!.tokenWeb,
        'numero': pedidoCriado!.numero,
        'status': pedidoCriado!.status.name,
        'valor': pedidoCriado!.valor,
        'frete': pedidoCriado!.frete,
        'comanda': pedidoCriado!.comanda,
        'pedido': CardapioWebPedidosChatHelper.serializarResumoPedido(
          pedidoCriado!,
        ),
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
