import 'dart:io';

import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_frete_cliente_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_pedidos_chat_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Helper modular para resolução/atualização protegida de clientes no pedido web
/// e consulta segura do último pedido mediante confirmação dos 4 últimos dígitos.
class CardapioWebClienteSyncHelper {
  const CardapioWebClienteSyncHelper._();

  /// Endpoint `POST /api/web/ultimo-pedido`: exige CPF/CNPJ válido e os 4 últimos
  /// dígitos de algum telefone cadastrado na ficha antes de devolver o último pedido.
  static Future<bool> atenderUltimoPedidoCliente(
    HttpRequest request, {
    required Loja? loja,
  }) async {
    try {
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);
      if (loja == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'encontrado': false},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      final doc = (dados['cpf']?.toString() ?? '').trim();
      final ultimos4 = (dados['ultimos4Digitos']?.toString() ?? '').trim();
      final docLimpo = CardapioWebFreteClienteHelper.somenteDigitos(doc);
      if (!CardapioWebFreteClienteHelper.validarCpfOuCnpj(doc)) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'encontrado': false,
            'mensagem': 'CPF ou CNPJ inválido.',
          },
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      final cli = loja.clientesLoja
          .where((c) =>
              !c.excluido &&
              CardapioWebFreteClienteHelper.somenteDigitos(c.cnpj) == docLimpo)
          .firstOrNull;
      if (cli == null ||
          !CardapioWebFreteClienteHelper.ultimos4DigitosBatem(cli, ultimos4)) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'encontrado': false,
            'mensagem':
                'Os 4 últimos dígitos não conferem com o telefone cadastrado.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return true;
      }

      final pedidosCli = loja.pedidosLoja
          .where((p) =>
              !p.excluido &&
              p.status != StatusPedido.cancelado &&
              p.pertenceAoCliente(cli.id, clienteNomeAlvo: cli.nome))
          .toList()
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
      if (pedidosCli.isEmpty) {
        ServidorRedeLocal.responderJson(request, {
          'sucesso': true,
          'encontrado': false,
        });
        return true;
      }

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'encontrado': true,
        'pedido': CardapioWebPedidosChatHelper.serializarResumoPedido(
          pedidosCli.first,
        ),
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

  /// Localiza ou cria o [Cliente] do pedido web preservando dados principais
  /// contra sobrescrita silenciosa (salvo confirmação dos 4 últimos dígitos) e
  /// acrescentando novos endereços, telefones e e-mails sem duplicar.
  static ({List<Cliente> clientes, Cliente cliente, String clienteId})
      mesclarOuCriarClientePedidoWeb({
    required Loja loja,
    required List<Loja> todasLojas,
    required DateTime agora,
    required String nomeCli,
    required String cpfCli,
    required String cpfLimpo,
    required String telefoneCli,
    required String telLimpo,
    required String emailCli,
    required String tipoEntrega,
    required String enderecoBaseCli,
    required String enderecoCompleto,
    required String numeroCli,
    required String complementoCli,
    required String cepCli,
    required bool atualizarDadosPrincipais,
    required String confirmacaoUlt4,
  }) {
    final clientes = List<Cliente>.from(loja.clientesLoja);
    final idxCli = CardapioWebFreteClienteHelper.buscarIndiceClienteNaLoja(
      clientes,
      cpf: cpfLimpo,
      telefone: telLimpo,
      endereco:
          enderecoBaseCli.isNotEmpty ? enderecoBaseCli : enderecoCompleto,
    );

    if (idxCli != -1) {
      final antigo = clientes[idxCli];
      final confirmado = CardapioWebFreteClienteHelper.ultimos4DigitosBatem(
        antigo,
        confirmacaoUlt4,
      );
      final podeAtualizarPrincipais = atualizarDadosPrincipais && confirmado;
      var comDados = antigo.copyWith(
        nome: (antigo.nome.trim().isEmpty || podeAtualizarPrincipais)
            ? nomeCli
            : antigo.nome,
        cnpj: antigo.cnpj.trim().isNotEmpty ? antigo.cnpj : cpfCli,
        telefone: (antigo.telefone.trim().isEmpty || podeAtualizarPrincipais) &&
                telefoneCli.isNotEmpty
            ? telefoneCli
            : antigo.telefone,
        descricao: antigo.descricao.trim().isEmpty && cepCli.isNotEmpty
            ? 'CEP: $cepCli'
            : antigo.descricao,
        atualizadaEm: agora.toUtc(),
      );
      // Só muta contatos/endereços da ficha existente após confirmar os 4 últimos dígitos,
      // impedindo sequestro de ficha para passar na validação de /api/web/ultimo-pedido.
      if (confirmado) {
        if (telefoneCli.isNotEmpty) {
          comDados = comDados.adicionarTelefoneSeNovo(
            telefoneCli,
            atualizadaEm: agora.toUtc(),
          );
        }
        if (emailCli.isNotEmpty) {
          comDados = comDados.adicionarEmailSeNovo(
            emailCli,
            atualizadaEm: agora.toUtc(),
          );
        }
        comDados = tipoEntrega == 'entrega'
            ? comDados.adicionarEnderecoSeNovo(
                endereco: enderecoBaseCli,
                numero: numeroCli,
                complemento: complementoCli,
                cep: cepCli,
                atualizadaEm: agora.toUtc(),
              )
            : comDados;
      }
      clientes[idxCli] = comDados;
      return (clientes: clientes, cliente: comDados, clienteId: antigo.id);
    }

    final outro =
        CardapioWebFreteClienteHelper.buscarClientePorCpfEmOutrasLojas(
      todasLojas,
      lojaAtualId: loja.id,
      cpf: cpfLimpo,
    );
    final clienteId = outro?.id ?? 'cli_${gerarIdUnico()}';
    final descPartes = [
      if (complementoCli.isNotEmpty) 'Comp.: $complementoCli',
      if (cepCli.isNotEmpty) 'CEP: $cepCli',
    ].join(' • ');
    final novoCli = Cliente(
      id: clienteId,
      nome: nomeCli,
      cnpj: cpfCli,
      telefone: telefoneCli,
      email: emailCli,
      endereco: enderecoBaseCli,
      numero: numeroCli,
      descricao: descPartes,
      atualizadaEm: agora.toUtc(),
    );
    clientes.add(novoCli);
    return (clientes: clientes, cliente: novoCli, clienteId: clienteId);
  }
}
