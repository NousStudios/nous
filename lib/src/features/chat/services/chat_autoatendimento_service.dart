import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/services/som_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/controllers/mensageria_controller.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Serviço desacoplado responsável pela orquestração do Autoatendimento no Chat:
/// catálogo, pedidos diretos para o balcão da loja e gestão de ficha do cliente.
class ChatAutoatendimentoService {
  ChatAutoatendimentoService._();

  /// Resolve a Loja alvo do autoatendimento localizando no PdvProvider,
  /// na loja sincronizada da rede local, no SQLite local ou via HTTP no Balcão.
  static Future<Loja?> obterLojaCatalogo({
    required String lojaIdBruto,
    required PdvProvider pdv,
  }) async {
    final idLimpo = PdvProvider.normalizarIdLoja(lojaIdBruto);
    Loja? loja = pdv.buscarPorId(idLimpo);

    final clienteRede = ClienteRedeLocal();
    if (loja == null &&
        clienteRede.lojaSincronizada != null &&
        PdvProvider.normalizarIdLoja(clienteRede.lojaSincronizada!.id) == idLimpo) {
      loja = clienteRede.lojaSincronizada;
    }

    loja ??= await LojasService.carregarLojaPorId(idLimpo);

    // Se conectado na rede local (ou com IP conhecido do balcão), busca versão fresca do catálogo se necessário
    if (loja == null || (loja.itensLoja.isEmpty && loja.categoriasLoja.isEmpty)) {
      String? ip = clienteRede.ipServidor;
      int porta = clienteRede.portaServidor ?? ServidorRedeLocal.portaPadraoHttp;
      if (ip == null && clienteRede.lojasEncontradas.value.isNotEmpty) {
        final daLoja = clienteRede.lojasEncontradas.value
            .where((d) => PdvProvider.normalizarIdLoja(d.lojaId) == idLimpo)
            .firstOrNull;
        final alvo = daLoja ?? clienteRede.lojasEncontradas.value.first;
        ip = alvo.ip;
        porta = alvo.porta;
      }
      if (ip == null) {
        try {
          final prefs = await SharedPreferences.getInstance();
          ip = prefs.getString('nous_ultimo_ip_balcao');
          porta = prefs.getInt('nous_ultima_porta_balcao') ??
              ServidorRedeLocal.portaPadraoHttp;
        } catch (_) {}
      }
      if (ip != null && ip.isNotEmpty) {
        HttpClient? client;
        try {
          client = HttpClient()
            ..connectionTimeout = const Duration(seconds: 4);
          final uri = ResolvedorUrlRede.montarUriHttp(
            hostOuIp: ip,
            porta: porta,
            path: '/api/loja',
            queryParameters: {'lojaId': idLimpo},
          );
          final req =
              await client.getUrl(uri).timeout(const Duration(seconds: 5));
          final resp = await req.close().timeout(const Duration(seconds: 5));
          if (resp.statusCode == HttpStatus.ok) {
            final body = await utf8
                .decodeStream(resp)
                .timeout(const Duration(seconds: 6));
            final dados = jsonDecode(body) as Map<String, dynamic>;
            if (dados['loja'] is Map<String, dynamic>) {
              final lojaRemota = Loja.fromJson(
                dados['loja'] as Map<String, dynamic>,
              );
              await LojasService.salvarLojaIndividual(lojaRemota);
              await pdv.adicionarOuAtualizarLoja(lojaRemota);
              loja = lojaRemota;
            }
          }
        } catch (e) {
          debugPrint('[ChatAutoatendimento] Falha ao buscar catálogo remoto: $e');
        } finally {
          client?.close(force: true);
        }
      }
    }

    return loja;
  }

  /// Localiza ou cria a ficha de cliente na loja de forma inteligente sem duplicação
  static Future<Cliente> resolverOuCriarFichaCliente({
    required Loja loja,
    required UsuarioNous usuario,
    required PdvProvider pdv,
  }) async {
    final meuCpf = ChatService.normalizarCpf(usuario.cpf);
    final meuNome = usuario.nomeExibicao.trim().isNotEmpty
        ? usuario.nomeExibicao.trim()
        : (usuario.nome.trim().isNotEmpty ? usuario.nome.trim() : 'Cliente Nous');

    // 1. Busca por CPF normalizado
    if (meuCpf.isNotEmpty && meuCpf.length == 11) {
      final porCpf = loja.clientesLoja.where((c) {
        final cCpf = ChatService.normalizarCpf(c.cnpj);
        return cCpf.isNotEmpty && cCpf == meuCpf;
      }).firstOrNull;

      if (porCpf != null) {
        return porCpf;
      }
    }

    // 2. Busca por Nome idêntico apenas em fichas SEM CPF/CNPJ (evita sequestrar homônimos)
    final porNome = loja.clientesLoja.where((c) {
      return ChatService.normalizarCpf(c.cnpj).isEmpty &&
          c.nome.trim().toLowerCase() == meuNome.toLowerCase();
    }).firstOrNull;

    if (porNome != null) {
      if (meuCpf.length == 11 && ChatService.normalizarCpf(porNome.cnpj).isEmpty) {
        var atualizado = porNome.copyWith(
          cnpj: usuario.cpf,
          foto: porNome.foto.isNotEmpty ? porNome.foto : usuario.fotoExibicao,
          atualizadaEm: DateTime.now().toUtc(),
        );
        for (final tel in usuario.todosTelefones) {
          atualizado = atualizado.adicionarTelefoneSeNovo(tel);
        }
        for (final email in usuario.emails) {
          atualizado = atualizado.adicionarEmailSeNovo(email);
        }
        for (final end in usuario.todosEnderecos) {
          if (end.vazio) continue;
          atualizado = atualizado.adicionarEnderecoSeNovo(
            endereco: end.endereco,
            numero: end.numero,
            complemento: end.complemento,
            cep: end.cep,
            rotulo: end.rotulo,
          );
        }
        await atualizarFichaCliente(
          lojaId: loja.id,
          clienteAtualizado: atualizado,
          pdv: pdv,
        );
        return atualizado;
      }
      return porNome;
    }

    // 3. Se não existe, cria ficha nova automaticamente vinculada aos dados do cidadão
    var novoCliente = Cliente(
      id: gerarIdUnico(),
      nome: meuNome,
      cnpj: usuario.cpf,
      telefone: usuario.telefone,
      endereco: usuario.enderecoResidencial,
      numero: usuario.numeroResidencial,
      email: usuario.emails.isNotEmpty ? usuario.emails.first : '',
      foto: usuario.fotoExibicao,
      descricao: 'Cliente cadastrado via Autoatendimento no Chat',
      atualizadaEm: DateTime.now().toUtc(),
    );
    for (final tel in usuario.telefonesAdicionais) {
      novoCliente = novoCliente.adicionarTelefoneSeNovo(tel);
    }
    for (final email in usuario.emails.skip(1)) {
      novoCliente = novoCliente.adicionarEmailSeNovo(email);
    }
    for (final end in usuario.enderecosAdicionais) {
      if (end.vazio) continue;
      novoCliente = novoCliente.adicionarEnderecoSeNovo(
        endereco: end.endereco,
        numero: end.numero,
        complemento: end.complemento,
        cep: end.cep,
        rotulo: end.rotulo,
      );
    }

    final clientesAtualizados = List<Cliente>.from(loja.clientesLoja)
      ..add(novoCliente);
    final lojaAtualizada = loja.copyWith(clientesLoja: clientesAtualizados);
    await pdv.adicionarOuAtualizarLoja(lojaAtualizada);

    if (ClienteRedeLocal().conectado) {
      ClienteRedeLocal().enviarEventoWs({
        'tipo': 'cliente_atualizado',
        'lojaId': loja.id,
        'cliente': novoCliente.toJson(),
      });
    } else if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos({
        'tipo': 'cliente_atualizado',
        'lojaId': loja.id,
        'cliente': novoCliente.toJson(),
      });
    }

    return novoCliente;
  }

  /// Atualiza os dados cadastrais da ficha de cliente na loja (sem alterar dados financeiros)
  static Future<void> atualizarFichaCliente({
    required String lojaId,
    required Cliente clienteAtualizado,
    required PdvProvider pdv,
  }) async {
    final loja = await obterLojaCatalogo(lojaIdBruto: lojaId, pdv: pdv);
    if (loja == null) return;

    final clientes = List<Cliente>.from(loja.clientesLoja);
    final idx = clientes.indexWhere((c) => c.id == clienteAtualizado.id);
    final Cliente consolidado;
    if (idx != -1) {
      final antigo = clientes[idx];
      consolidado = clienteAtualizado.copyWith(
        fretePadrao: antigo.fretePadrao,
        isentoFrete: antigo.isentoFrete,
        camposClienteComanda: antigo.camposClienteComanda,
        atualizadaEm: DateTime.now().toUtc(),
      );
      clientes[idx] = consolidado;
    } else {
      consolidado = clienteAtualizado;
      clientes.add(consolidado);
    }

    final lojaSalva = loja.copyWith(clientesLoja: clientes);
    await pdv.adicionarOuAtualizarLoja(lojaSalva);

    if (ClienteRedeLocal().conectado) {
      ClienteRedeLocal().enviarEventoWs({
        'tipo': 'cliente_atualizado',
        'lojaId': loja.id,
        'cliente': consolidado.toJson(),
      });
    } else if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos({
        'tipo': 'cliente_atualizado',
        'lojaId': loja.id,
        'cliente': consolidado.toJson(),
      });
    }
  }

  static bool _usuarioOperaLojaLocal(Loja loja, PdvProvider pdv) {
    final cpfLimpo = (pdv.cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.length != 11) return false;
    final ehDono = loja.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '') == cpfLimpo;
    final ehMembro = loja.membros.any(
      (m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpfLimpo,
    );
    return ehDono || ehMembro;
  }

  static bool _balcaoHospedaEstaLoja(Loja loja, PdvProvider pdv) {
    final servidor = ServidorRedeLocal();
    if (!servidor.ativo) return false;
    final idAlvo = PdvProvider.normalizarIdLoja(loja.id);
    if (servidor.lojaAtiva != null &&
        PdvProvider.normalizarIdLoja(servidor.lojaAtiva!.id) == idAlvo) {
      return true;
    }
    return _usuarioOperaLojaLocal(loja, pdv) && pdv.buscarPorId(idAlvo) != null;
  }

  static bool _servidorConectadoHospedaLoja(String lojaId) {
    final clienteRede = ClienteRedeLocal();
    final sinc = clienteRede.lojaSincronizada;
    if (sinc == null) return false;
    return PdvProvider.normalizarIdLoja(sinc.id) ==
        PdvProvider.normalizarIdLoja(lojaId);
  }

  /// Envia um novo pedido de autoatendimento.
  /// Se [geradoPelaLoja] for true, cria uma proposta no chat em nome do cliente aguardando a aprovação dele,
  /// sem enviar diretamente para a aba "Novos" da loja.
  static Future<PedidoLoja> enviarPedidoAutoatendimento({
    required BuildContext context,
    required String lojaId,
    required List<ItemVendido> carrinho,
    required String observacaoGeral,
    required String formaPagamento,
    MensageriaController? controller,
    bool geradoPelaLoja = false,
    String? identificadorClienteConversa,
    String? nomeClienteConversa,
    String? fotoClienteConversa,
    String enderecoEntrega = '',
  }) async {
    final pdv = context.read<PdvProvider>();
    final auth = context.read<AuthProvider>();
    final loja = await obterLojaCatalogo(lojaIdBruto: lojaId, pdv: pdv);

    if (loja == null) {
      throw Exception('Loja não encontrada para envio do pedido.');
    }

    final UsuarioNous usuario;
    if (geradoPelaLoja) {
      final cpfCliente = ChatService.normalizarCpf(identificadorClienteConversa ?? '');
      final nome = (nomeClienteConversa != null &&
              nomeClienteConversa.isNotEmpty &&
              nomeClienteConversa != 'Conversa' &&
              nomeClienteConversa != 'Contato' &&
              nomeClienteConversa != 'Contato Nous')
          ? nomeClienteConversa
          : 'Cliente';
      usuario = UsuarioNous(
        cpf: cpfCliente,
        nome: nome,
        dataNascimento: '',
        foto: fotoClienteConversa ?? '',
      );
    } else {
      usuario = auth.contaAtual ??
          UsuarioNous(
            cpf: auth.cpf,
            nome: auth.contaAtual?.nome ?? 'Cliente',
            dataNascimento: '',
          );
    }

    // 1. Resolve ou cria ficha do cliente sem duplicações
    final cliente = await resolverOuCriarFichaCliente(
      loja: loja,
      usuario: usuario,
      pdv: pdv,
    );

    // 2. Calcula total e monta comanda
    final agora = RelogioRedeService.agora();
    double total = 0.0;
    final bufferComanda = StringBuffer();
    if (geradoPelaLoja) {
      bufferComanda.writeln('📋 *PROPOSTA DE PEDIDO (AGUARDANDO APROVAÇÃO DO CLIENTE)*');
    } else {
      bufferComanda.writeln('📋 *PEDIDO DE AUTOATENDIMENTO (CHAT)*');
    }
    bufferComanda.writeln(
      '⏰ Data/Hora: ${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year} ${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}',
    );
    bufferComanda.writeln('👤 Cliente: ${cliente.nome}');
    if (cliente.telefone.isNotEmpty) {
      bufferComanda.writeln('📞 Tel: ${cliente.telefone}');
    }
    final endEntregaEfetivo = enderecoEntrega.trim().isNotEmpty
        ? enderecoEntrega.trim()
        : (cliente.endereco.isNotEmpty
            ? '${cliente.endereco}${cliente.numero.isNotEmpty ? ', Nº ${cliente.numero}' : ''}'
            : '');
    if (endEntregaEfetivo.isNotEmpty) {
      bufferComanda.writeln('📍 Entrega: $endEntregaEfetivo');
    }
    bufferComanda.writeln('--------------------------------');

    for (final item in carrinho) {
      final subtotal = item.subtotal;
      total += subtotal;
      bufferComanda.writeln(
        '${item.quantidade}x ${item.nomeExibicao} - R\$ ${subtotal.toStringAsFixed(2)}',
      );
      for (final comp in item.acompanhamentos) {
        final qtdStr = comp.quantidadePorUnidade > 1
            ? '${comp.quantidadePorUnidade}x '
            : '';
        bufferComanda.writeln(
          '   + $qtdStr${comp.nomeItem}${comp.precoItem > 0 ? ' (R\$ ${(comp.precoItem * comp.quantidadePorUnidade).toStringAsFixed(2)})' : ''}',
        );
      }
      if (item.observacao.trim().isNotEmpty) {
        bufferComanda.writeln('   Obs: ${item.observacao.trim()}');
      }
    }

    bufferComanda.writeln('--------------------------------');
    bufferComanda.writeln('💰 TOTAL: R\$ ${total.toStringAsFixed(2)}');
    bufferComanda.writeln(
      '💳 Pagamento: ${formaPagamento.trim().isNotEmpty ? formaPagamento.trim() : (geradoPelaLoja ? 'A combinar' : 'A combinar no chat')}',
    );
    if (observacaoGeral.trim().isNotEmpty) {
      bufferComanda.writeln('📝 Observações: ${observacaoGeral.trim()}');
    }

    final resumoItens = carrinho
        .map((i) => '${i.quantidade}x ${i.nomeExibicao}')
        .join(', ');
    final proximoNumero = (loja.pedidosLoja.isNotEmpty
            ? loja.pedidosLoja
                .map((p) => p.numero)
                .reduce((a, b) => a > b ? a : b)
            : 0) +
        1;

    // 3. Monta entidade soberana do pedido
    final pedido = PedidoLoja(
      id: '${agora.millisecondsSinceEpoch}_${gerarIdUnico()}',
      numero: proximoNumero,
      clienteId: cliente.id,
      clienteNome: cliente.nome,
      produtoNome: resumoItens,
      dataHora: agora,
      valor: total,
      status: StatusPedido.novo,
      comanda: bufferComanda.toString(),
      formaPagamento: formaPagamento.trim().isNotEmpty
          ? formaPagamento.trim()
          : (geradoPelaLoja ? 'Balcão / A combinar' : 'Autoatendimento no Chat'),
      pagamentosExtras: const [],
      valorRecebido: 0.0,
      troco: 0.0,
      quitado: false,
      valorPago: 0.0,
      itens: List.of(carrinho),
      nomeVendedor: loja.nome,
      cnpjVendedor: loja.cnpj,
      lojaId: loja.id,
      enderecoEntrega: endEntregaEfetivo,
    );

    final payloadMap = pedido.toJson();

    // 4. Se gerado pela loja, NÃO insere na aba "Novos" da loja nem toca som ainda!
    if (geradoPelaLoja) {
      payloadMap['aguardandoAprovacaoCliente'] = true;
    } else {
      // Se gerado pelo cliente: só injeta no PDV local se este dispositivo operar a loja,
      // e só envia evento de PDV ao servidor se o servidor conectado hospedar ESTA mesma loja.
      final lojaAtual = pdv.buscarPorId(loja.id) ?? loja;
      if (_usuarioOperaLojaLocal(lojaAtual, pdv)) {
        final pedidosAtualizados = List<PedidoLoja>.from(lojaAtual.pedidosLoja)
          ..insert(0, pedido);
        await pdv.adicionarOuAtualizarLoja(
          lojaAtual.copyWith(pedidosLoja: pedidosAtualizados),
        );
      }

      if (_balcaoHospedaEstaLoja(lojaAtual, pdv)) {
        SomService.tocarEvento(SomService.eventoNovoPedido, loja: lojaAtual);
        ServidorRedeLocal().notificarTodos({
          'tipo': 'pedido_adicionado',
          'lojaId': loja.id,
          'pedido': pedido.toJson(),
        });
      } else if (_servidorConectadoHospedaLoja(loja.id)) {
        await ClienteRedeLocal().enviarPedido(pedido);
      }
    }

    // 5. Envia comanda estruturada no Chat para reflexo instantâneo no histórico
    final payloadPedidoJson = jsonEncode(payloadMap);
    final textoMsg = geradoPelaLoja
        ? 'Proposta de comanda #${pedido.numero.toString().padLeft(4, '0')} para ${cliente.nome} • R\$ ${pedido.valor.toStringAsFixed(2)}'
        : 'Novo pedido de autoatendimento #${pedido.numero.toString().padLeft(4, '0')} • R\$ ${pedido.valor.toStringAsFixed(2)}';

    if (controller != null) {
      await controller.enviarMensagem(
        texto: textoMsg,
        tipo: 'comanda',
        caminhoAnexo: '',
        nomeAnexo: 'Pedido #${pedido.numero.toString().padLeft(4, '0')}',
        tamanhoAnexo: 0,
        pedidoId: pedido.id,
        dadosPedidoJson: payloadPedidoJson,
        auth: auth,
      );
    } else {
      final cpfRem = ChatService.normalizarCpf(usuario.cpf);
      final convId = ChatService.conversaIdLojaUsuario(loja.id, cpfRem);
      await ChatService.obterOuCriarConversa(
        id: convId,
        titulo: loja.nome,
        subtitulo: 'Loja',
        foto: loja.logo,
        identificador: loja.id,
        ehLoja: true,
        lojaId: loja.id,
        cpfUsuario: cpfRem,
      );
      final msgComanda = MensagemChat(
        id: '${RelogioRedeService.agora().millisecondsSinceEpoch}_$cpfRem',
        conversaId: convId,
        remetenteId: cpfRem,
        remetenteNome: usuario.nomeExibicao.isNotEmpty
            ? usuario.nomeExibicao
            : usuario.nome,
        remetenteFoto: usuario.fotoExibicao.isNotEmpty
            ? usuario.fotoExibicao
            : usuario.foto,
        destinatarioId: 'loja_${loja.id}',
        texto: textoMsg,
        dataHora: RelogioRedeService.agora(),
        enviadaPorMim: true,
        lida: true,
        tipo: 'comanda',
        nomeAnexo: 'Pedido #${pedido.numero.toString().padLeft(4, '0')}',
        pedidoId: pedido.id,
        dadosPedidoJson: payloadPedidoJson,
      );
      await ChatService.salvarMensagem(
        msgComanda,
        notificar: true,
      );
      unawaited(ChatService.despacharMensagemParaRede(msgComanda));
    }

    return pedido;
  }

  /// Aprova uma proposta de pedido pelo cliente, inserindo na aba "Novos" da loja
  static Future<void> aprovarPedidoPeloCliente({
    required BuildContext context,
    required MensagemChat msg,
    required PedidoLoja pedido,
  }) async {
    final pdv = context.read<PdvProvider>();
    final loja = await obterLojaCatalogo(lojaIdBruto: pedido.lojaId, pdv: pdv);
    if (loja == null) return;

    final pedidoAprovado = pedido.copyWith(status: StatusPedido.novo);
    final lojaAtual = pdv.buscarPorId(loja.id) ?? loja;
    if (_usuarioOperaLojaLocal(lojaAtual, pdv)) {
      final pedidos = List<PedidoLoja>.from(lojaAtual.pedidosLoja);
      final idx = pedidos.indexWhere((p) => p.id == pedido.id);
      if (idx != -1) {
        pedidos[idx] = pedidoAprovado;
      } else {
        pedidos.insert(0, pedidoAprovado);
      }

      await pdv.adicionarOuAtualizarLoja(
        lojaAtual.copyWith(pedidosLoja: pedidos),
      );
    }

    // Dispara som apenas se este dispositivo for o balcão desta loja;
    // eventos de PDV só vão para o servidor se ele hospedar esta mesma loja.
    if (_balcaoHospedaEstaLoja(lojaAtual, pdv)) {
      SomService.tocarEvento(SomService.eventoNovoPedido, loja: lojaAtual);
      ServidorRedeLocal().notificarTodos({
        'tipo': 'pedido_adicionado',
        'lojaId': loja.id,
        'pedido': pedidoAprovado.toJson(),
      });
    } else if (_servidorConectadoHospedaLoja(loja.id)) {
      await ClienteRedeLocal().enviarPedido(pedidoAprovado);
    }

    // Atualiza a mensagem da comanda no chat
    final mapa = pedidoAprovado.toJson();
    mapa['aguardandoAprovacaoCliente'] = false;
    final dadosJson = jsonEncode(mapa);
    final texto = 'Pedido #${pedidoAprovado.numero.toString().padLeft(4, '0')} aprovado pelo cliente! • R\$ ${pedidoAprovado.valor.toStringAsFixed(2)}';

    await ChatService.atualizarDadosComandaMensagem(
      msgId: msg.id,
      dadosPedidoJson: dadosJson,
      texto: texto,
    );
  }

  /// Permite ao cliente modificar ou adicionar observação em uma comanda do chat
  static Future<void> modificarObservacaoComanda({
    required BuildContext context,
    required MensagemChat msg,
    required PedidoLoja pedido,
    required String novaObservacao,
  }) async {
    final buffer = StringBuffer(pedido.comanda);
    buffer.writeln('📝 Obs do Cliente: $novaObservacao');

    final pedidoModificado = pedido.copyWith(
      comanda: buffer.toString(),
    );

    final mapa = pedidoModificado.toJson();
    mapa['aguardandoAprovacaoCliente'] = true;
    final dadosJson = jsonEncode(mapa);
    final texto = 'Comanda #${pedido.numero.toString().padLeft(4, '0')} atualizada com observação: "$novaObservacao"';

    await ChatService.atualizarDadosComandaMensagem(
      msgId: msg.id,
      dadosPedidoJson: dadosJson,
      texto: texto,
    );
  }

  /// Permite ao cliente recusar uma proposta de pedido enviada pela loja no chat
  static Future<void> recusarPedidoPeloCliente({
    required BuildContext context,
    required MensagemChat msg,
    required PedidoLoja pedido,
    bool cancelamentoCliente = false,
  }) async {
    final pdv = context.read<PdvProvider?>();
    final pedidoCancelado = pedido.copyWith(status: StatusPedido.cancelado);

    if (pdv != null && pedido.lojaId.isNotEmpty) {
      final lojaAtual = pdv.buscarPorId(pedido.lojaId);
      if (lojaAtual != null) {
        final pedidos = List<PedidoLoja>.from(lojaAtual.pedidosLoja);
        final idx = pedidos.indexWhere((p) => p.id == pedido.id);
        if (idx != -1) {
          pedidos[idx] = pedidoCancelado;
          await pdv.adicionarOuAtualizarLoja(
            lojaAtual.copyWith(pedidosLoja: pedidos),
          );
        }
      }
    }

    if (pedido.lojaId.isNotEmpty) {
      final evento = {
        'tipo': 'pedido_atualizado',
        'lojaId': pedido.lojaId,
        'pedido': pedidoCancelado.toJson(),
      };
      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos(evento);
      } else if (ClienteRedeLocal().conectado) {
        ClienteRedeLocal().enviarEventoWs(evento);
      }
    }

    final mapa = pedidoCancelado.toJson();
    mapa['aguardandoAprovacaoCliente'] = false;
    mapa['recusadoPeloCliente'] = !cancelamentoCliente;
    final dadosJson = jsonEncode(mapa);
    final numFmt = pedido.numero.toString().padLeft(4, '0');
    final texto = cancelamentoCliente
        ? 'Pedido #$numFmt cancelado pelo cliente.'
        : 'Pedido #$numFmt recusado pelo cliente.';

    await ChatService.atualizarDadosComandaMensagem(
      msgId: msg.id,
      dadosPedidoJson: dadosJson,
      texto: texto,
    );
  }
}
