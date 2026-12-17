import 'package:flutter/foundation.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/views/widgets/formulario_dados_loja.dart';

/// Utilitário especialista responsável por calcular diferenças e sincronizar
/// em lote o estado de uma loja ativa com os controladores da view.
class SincronizadorEstadoLoja {
  static bool _colecaoMudou<T>(
    List<T> atual,
    List<T> nova,
    bool Function(T a, T b) mesmoItem,
  ) {
    if (identical(atual, nova)) return false;
    if (atual.length != nova.length) return true;
    for (var i = 0; i < atual.length; i++) {
      if (!mesmoItem(atual[i], nova[i])) return true;
    }
    return false;
  }

  static bool sincronizar({
    required Loja lojaAtual,
    required ControllersDadosLoja controllers,
    required List<MovimentoEstoque> movimentosEstoque,
    required List<PedidoLoja> pedidos,
    required List<MembroLoja> membros,
    required List<MesaLoja> mesas,
    required List<ItemLoja> itens,
    required List<CategoriaLoja> categorias,
    required List<GrupoComponentesLoja> gruposComponentes,
    required List<Cliente> clientes,
    required List<Fornecedor> fornecedores,
    required List<String> galeria,
    required List<String> musicas,
    required List<String> arquivosAudio,
    required List<String> videos,
    required List<String> arquivos,
    required Map<String, String> descricoesAnexos,
    required String logoAtual,
    required bool lojaOnlineAtual,
    required int tempoConclusaoMinutosAtual,
    required bool perguntarBaixaEstoqueAtual,
    required void Function({
      required bool onlineMudou,
      required bool logoMudou,
      required bool galeriaMudou,
      required bool musicasMudaram,
      required bool arquivosAudioMudaram,
      required bool videosMudaram,
      required bool arquivosMudaram,
      required bool descricoesMudaram,
      required bool tempoConclusaoMudou,
      required bool perguntarBaixaEstoqueMudou,
      required bool movsMudaram,
      required bool pedidosMudaram,
      required bool membrosMudaram,
      required bool mesasMudaram,
      required bool itensMudaram,
      required bool categoriasMudaram,
      required bool gruposMudaram,
      required bool clientesMudaram,
      required bool fornecedoresMudaram,
    }) aplicarMudancas,
  }) {
    final novosMovs = lojaAtual.movimentosEstoque;
    final movsMudaram = _colecaoMudou(
      movimentosEstoque,
      novosMovs,
      (a, b) =>
          a.id == b.id &&
          a.pago == b.pago &&
          a.quantidade == b.quantidade &&
          a.custoUnitario == b.custoUnitario,
    );

    final novosPedidos = lojaAtual.pedidosLoja;
    final pedidosMudaram = _colecaoMudou(
      pedidos,
      novosPedidos,
      (a, b) =>
          a.id == b.id &&
          a.excluido == b.excluido &&
          a.status == b.status &&
          a.valor == b.valor &&
          a.formaPagamento == b.formaPagamento &&
          a.pagamentosExtras.length == b.pagamentosExtras.length &&
          a.itens.length == b.itens.length &&
          a.desconto == b.desconto &&
          a.acrescimo == b.acrescimo &&
          a.frete == b.frete &&
          a.quitado == b.quitado &&
          a.valorPago == b.valorPago &&
          a.pagamentosFiado.length == b.pagamentosFiado.length &&
          a.atualizadaEm == b.atualizadaEm &&
          a.motivoCancelamento == b.motivoCancelamento &&
          a.comentario == b.comentario,
    );

    final membrosMudaram = _colecaoMudou(
      membros,
      lojaAtual.membros,
      (a, b) =>
          a.cpf == b.cpf &&
          a.papel == b.papel &&
          a.cargoPersonalizadoId == b.cargoPersonalizadoId &&
          a.ehPerfilProfissional == b.ehPerfilProfissional &&
          a.perfilVinculadoId == b.perfilVinculadoId &&
          a.nome == b.nome,
    );

    final novasMesas = lojaAtual.mesas;
    final mesasMudaram = _colecaoMudou(
      mesas,
      novasMesas,
      (a, b) =>
          a.id == b.id &&
          a.excluido == b.excluido &&
          a.status == b.status &&
          a.itens.length == b.itens.length &&
          a.totalAcumulado == b.totalAcumulado &&
          a.clienteNome == b.clienteNome,
    );

    final novosItens = lojaAtual.itensLoja;
    final itensMudaram = _colecaoMudou(
      itens,
      novosItens,
      (a, b) =>
          a.id == b.id &&
          a.excluido == b.excluido &&
          a.nome == b.nome &&
          a.preco == b.preco &&
          a.precoCusto == b.precoCusto &&
          a.ativo == b.ativo &&
          a.oculto == b.oculto &&
          a.possuiDelivery == b.possuiDelivery &&
          a.freteGratisAte == b.freteGratisAte &&
          a.valorPorKm == b.valorPorKm &&
          a.descricao == b.descricao &&
          a.variantes.length == b.variantes.length &&
          listEquals(a.imagens, b.imagens),
    );

    final novasCategorias = lojaAtual.categoriasLoja;
    final categoriasMudaram = _colecaoMudou(
      categorias,
      novasCategorias,
      (a, b) =>
          a.id == b.id &&
          a.excluido == b.excluido &&
          a.nome == b.nome &&
          a.preco == b.preco &&
          a.tipo == b.tipo &&
          a.ativo == b.ativo &&
          a.foto == b.foto &&
          listEquals(a.grupoIds, b.grupoIds) &&
          listEquals(a.itemIds, b.itemIds),
    );

    final novosGrupos = lojaAtual.gruposComponentesLoja;
    final gruposMudaram = _colecaoMudou(
      gruposComponentes,
      novosGrupos,
      (a, b) =>
          a.id == b.id &&
          a.excluido == b.excluido &&
          a.nome == b.nome &&
          a.ativo == b.ativo &&
          a.foto == b.foto &&
          listEquals(a.itemIds, b.itemIds),
    );

    final novosClientes = lojaAtual.clientesLoja;
    final clientesMudaram = _colecaoMudou(
      clientes,
      novosClientes,
      (a, b) =>
          a.id == b.id &&
          a.excluido == b.excluido &&
          a.nome == b.nome &&
          a.cnpj == b.cnpj &&
          a.telefone == b.telefone &&
          a.endereco == b.endereco &&
          a.numero == b.numero &&
          a.email == b.email &&
          a.redesSociais == b.redesSociais &&
          a.descricao == b.descricao &&
          a.foto == b.foto,
    );

    final novosFornecedores = lojaAtual.fornecedoresLoja;
    final fornecedoresMudaram = _colecaoMudou(
      fornecedores,
      novosFornecedores,
      (a, b) =>
          a.id == b.id &&
          a.excluido == b.excluido &&
          a.nome == b.nome &&
          a.cnpj == b.cnpj &&
          a.telefone == b.telefone &&
          a.endereco == b.endereco &&
          a.numero == b.numero &&
          a.email == b.email &&
          a.redesSociais == b.redesSociais &&
          a.descricao == b.descricao &&
          a.foto == b.foto,
    );

    final logoMudou = logoAtual != lojaAtual.logo;
    final onlineMudou = lojaAtual.aberta != lojaOnlineAtual;
    final galeriaMudou = !listEquals(galeria, lojaAtual.galeria);
    final musicasMudaram = !listEquals(musicas, lojaAtual.musicas);
    final arquivosAudioMudaram = !listEquals(arquivosAudio, lojaAtual.arquivosAudio);
    final videosMudaram = !listEquals(videos, lojaAtual.videos);
    final arquivosMudaram = !listEquals(arquivos, lojaAtual.arquivos);
    final descricoesMudaram = !mapEquals(descricoesAnexos, lojaAtual.descricoesAnexos);
    final tempoConclusaoMudou = tempoConclusaoMinutosAtual != lojaAtual.tempoConclusaoMinutos;
    final perguntarBaixaEstoqueMudou =
        perguntarBaixaEstoqueAtual != lojaAtual.perguntarBaixaEstoqueAoVender;
    final cadastroMudou = controllers.nome.text != lojaAtual.nome ||
        controllers.cnpj.text != lojaAtual.cnpj ||
        controllers.telefone.text != lojaAtual.telefone ||
        controllers.endereco.text != lojaAtual.endereco ||
        controllers.numero.text != lojaAtual.numero ||
        controllers.cidade.text != lojaAtual.cidade ||
        controllers.cep.text != lojaAtual.cep ||
        controllers.email.text != lojaAtual.email ||
        controllers.redesSociais.text != lojaAtual.redesSociais ||
        controllers.categorias.text != lojaAtual.categorias ||
        controllers.tags.text != lojaAtual.tags;

    final houveMudanca = movsMudaram ||
        pedidosMudaram ||
        membrosMudaram ||
        mesasMudaram ||
        itensMudaram ||
        categoriasMudaram ||
        gruposMudaram ||
        clientesMudaram ||
        fornecedoresMudaram ||
        logoMudou ||
        onlineMudou ||
        galeriaMudou ||
        musicasMudaram ||
        arquivosAudioMudaram ||
        videosMudaram ||
        arquivosMudaram ||
        descricoesMudaram ||
        tempoConclusaoMudou ||
        perguntarBaixaEstoqueMudou ||
        cadastroMudou;

    if (houveMudanca) {
      if (controllers.nome.text != lojaAtual.nome) {
        controllers.nome.text = lojaAtual.nome;
      }
      if (controllers.cnpj.text != lojaAtual.cnpj) {
        controllers.cnpj.text = lojaAtual.cnpj;
      }
      if (controllers.telefone.text != lojaAtual.telefone) {
        controllers.telefone.text = lojaAtual.telefone;
      }
      if (controllers.endereco.text != lojaAtual.endereco) {
        controllers.endereco.text = lojaAtual.endereco;
      }
      if (controllers.numero.text != lojaAtual.numero) {
        controllers.numero.text = lojaAtual.numero;
      }
      if (controllers.cidade.text != lojaAtual.cidade) {
        controllers.cidade.text = lojaAtual.cidade;
      }
      if (controllers.cep.text != lojaAtual.cep) {
        controllers.cep.text = lojaAtual.cep;
      }
      if (controllers.email.text != lojaAtual.email) {
        controllers.email.text = lojaAtual.email;
      }
      if (controllers.redesSociais.text != lojaAtual.redesSociais) {
        controllers.redesSociais.text = lojaAtual.redesSociais;
      }
      if (controllers.categorias.text != lojaAtual.categorias) {
        controllers.categorias.text = lojaAtual.categorias;
      }
      if (controllers.tags.text != lojaAtual.tags) {
        controllers.tags.text = lojaAtual.tags;
      }

      aplicarMudancas(
        onlineMudou: onlineMudou,
        logoMudou: logoMudou,
        galeriaMudou: galeriaMudou,
        musicasMudaram: musicasMudaram,
        arquivosAudioMudaram: arquivosAudioMudaram,
        videosMudaram: videosMudaram,
        arquivosMudaram: arquivosMudaram,
        descricoesMudaram: descricoesMudaram,
        tempoConclusaoMudou: tempoConclusaoMudou,
        perguntarBaixaEstoqueMudou: perguntarBaixaEstoqueMudou,
        movsMudaram: movsMudaram,
        pedidosMudaram: pedidosMudaram,
        membrosMudaram: membrosMudaram,
        mesasMudaram: mesasMudaram,
        itensMudaram: itensMudaram,
        categoriasMudaram: categoriasMudaram,
        gruposMudaram: gruposMudaram,
        clientesMudaram: clientesMudaram,
        fornecedoresMudaram: fornecedoresMudaram,
      );
      return true;
    }

    return false;
  }
}
