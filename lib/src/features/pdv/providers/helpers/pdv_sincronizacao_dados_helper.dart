import 'dart:io';

import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Helper desacoplado para busca, sincronização pan-lojas de dados de usuários/clientes
/// e cálculo de alertas de estoque baixo no PDV.
class PdvSincronizacaoDadosHelper {
  PdvSincronizacaoDadosHelper._();

  /// Calcula lista de itens com estoque baixo (< 10) em todas as lojas ou em uma específica
  static List<({ItemLoja item, double saldo, String lojaNome, String lojaId})> itensEstoqueBaixo(
    List<Loja> lojas, {
    String? lojaId,
    Map<String, Map<String, double>>? saldosReaisPorLoja,
  }) {
    final alertas = <({ItemLoja item, double saldo, String lojaNome, String lojaId})>[];
    final lojasAlvo = lojaId != null ? lojas.where((l) => l.id == lojaId) : lojas;

    for (final loja in lojasAlvo) {
      final mapaReal = saldosReaisPorLoja?[loja.id];
      final Map<String, double> mapaFallback = {};
      final Set<String> itensComMovFallback = {};
      if (mapaReal == null) {
        for (final m in loja.movimentosEstoque) {
          if (!m.excluido) {
            mapaFallback[m.itemId] =
                (mapaFallback[m.itemId] ?? 0.0) + m.quantidadeComSinal;
            itensComMovFallback.add(m.itemId);
          }
        }
      }
      for (final item in loja.itensAtivos) {
        if (item.tipo == TipoItemLoja.servico) continue;
        double saldo = 0.0;
        bool temMovimento = false;
        if (mapaReal != null) {
          if (mapaReal.containsKey(item.id)) {
            saldo = mapaReal[item.id]!;
            temMovimento = true;
          }
        } else if (itensComMovFallback.contains(item.id)) {
          saldo = mapaFallback[item.id] ?? 0.0;
          temMovimento = true;
        }
        if (temMovimento && saldo < 10) {
          alertas.add((
            item: item,
            saldo: saldo,
            lojaNome: loja.nome,
            lojaId: loja.id,
          ));
        }
      }
    }
    return alertas;
  }

  /// Busca a foto física do cliente pelo CPF em todas as lojas carregadas
  static String? buscarFotoClientePorCpf(List<Loja> lojas, String cpf) {
    final digitos = cpf.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.isEmpty) return null;
    final logosLojas = lojas
        .map((l) => l.logo.trim())
        .where((logo) => logo.isNotEmpty)
        .toSet();
    for (final loja in lojas) {
      for (final cliente in loja.clientesLoja) {
        final cDigits = cliente.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
        if (cDigits == digitos &&
            cliente.foto.isNotEmpty &&
            !logosLojas.contains(cliente.foto.trim()) &&
            File(cliente.foto).existsSync()) {
          return cliente.foto;
        }
      }
    }
    return null;
  }

  /// Busca o cliente pelo CPF em todas as lojas carregadas
  static Cliente? buscarClientePorCpf(List<Loja> lojas, String cpf) {
    final digitos = cpf.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.isEmpty) return null;
    for (final loja in lojas) {
      for (final cliente in loja.clientesLoja) {
        final cDigits = cliente.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
        if (cDigits == digitos) {
          return cliente;
        }
      }
    }
    return null;
  }

  /// Atualiza a foto do usuário em todos os cadastros de clientes/fornecedores nas lojas
  static Future<bool> sincronizarFotoUsuarioEmClientes({
    required List<Loja> lojas,
    required String cpf,
    required String novaFoto,
    required Future<void> Function(Loja) salvarNoCofre,
  }) async {
    final digitos = cpf.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.isEmpty) return false;
    var houveAlteracaoGeral = false;
    final agora = DateTime.now().toUtc();
    final idsSnapshot = lojas.map((l) => l.id).toList(growable: false);

    for (final lojaId in idsSnapshot) {
      final i = lojas.indexWhere((l) => l.id == lojaId);
      if (i == -1) continue;
      final loja = lojas[i];
      var alterou = false;
      final novosClientes = loja.clientesLoja.map((c) {
        final cDigits = c.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
        if (cDigits == digitos && c.foto != novaFoto) {
          alterou = true;
          return c.copyWith(foto: novaFoto, atualizadaEm: agora);
        }
        return c;
      }).toList();

      final novosFornecedores = loja.fornecedoresLoja.map((f) {
        final fDigits = f.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
        if (fDigits == digitos && f.foto != novaFoto) {
          alterou = true;
          return f.copyWith(foto: novaFoto, atualizadaEm: agora);
        }
        return f;
      }).toList();

      if (alterou) {
        houveAlteracaoGeral = true;
        final atualizada = loja.copyWith(
          clientesLoja: novosClientes,
          fornecedoresLoja: novosFornecedores,
        );
        final idxAtual = lojas.indexWhere((l) => l.id == lojaId);
        if (idxAtual != -1) {
          lojas[idxAtual] = atualizada;
        }
        await salvarNoCofre(atualizada);
      }
    }
    return houveAlteracaoGeral;
  }

  /// Atualiza nome, foto, e-mails, telefones e endereços do usuário em membros,
  /// clientes e fornecedores de todas as lojas (sem apagar dados locais já salvos na loja).
  static Future<bool> sincronizarDadosUsuarioEmLojas({
    required List<Loja> lojas,
    required UsuarioNous usuario,
    required Future<void> Function(Loja) salvarNoCofre,
  }) async {
    final digitos = usuario.cpf.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.isEmpty) return false;
    final nomeValido = usuario.nome.trim();
    final ehNomeSpurio = nomeValido.isEmpty ||
        nomeValido.toLowerCase() == 'blackview' ||
        nomeValido.toLowerCase() == 'celular';
    final agora = DateTime.now().toUtc();

    var houveAlteracaoGeral = false;
    final idsSnapshot = lojas.map((l) => l.id).toList(growable: false);

    for (final lojaId in idsSnapshot) {
      final i = lojas.indexWhere((l) => l.id == lojaId);
      if (i == -1) continue;
      final loja = lojas[i];
      var alterou = false;

      final novosMembros = loja.membros.map((m) {
        final mDigits = m.cpf.replaceAll(RegExp(r'[^0-9]'), '');
        if (mDigits == digitos) {
          if (!ehNomeSpurio && m.nome != nomeValido) {
            alterou = true;
            return m.copyWith(nome: nomeValido);
          }
        }
        return m;
      }).toList();

      final novosClientes = loja.clientesLoja.map((c) {
        final cDigits = c.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
        if (cDigits != digitos) return c;

        var cli = c;
        var cliAlterado = false;

        if (usuario.foto.isNotEmpty && cli.foto != usuario.foto) {
          cli = cli.copyWith(foto: usuario.foto);
          cliAlterado = true;
        }
        if (!ehNomeSpurio && cli.nome != nomeValido) {
          cli = cli.copyWith(nome: nomeValido);
          cliAlterado = true;
        }
        for (final email in usuario.emails) {
          final limpo = email.trim();
          if (limpo.isEmpty) continue;
          final res = cli.adicionarEmailSeNovo(limpo);
          if (!identical(res, cli)) {
            cli = res;
            cliAlterado = true;
          }
        }
        for (final tel in usuario.todosTelefones) {
          final limpo = tel.trim();
          if (limpo.isEmpty) continue;
          final res = cli.adicionarTelefoneSeNovo(limpo);
          if (!identical(res, cli)) {
            cli = res;
            cliAlterado = true;
          }
        }
        for (final end in usuario.todosEnderecos) {
          if (end.vazio) continue;
          final res = cli.adicionarEnderecoSeNovo(
            endereco: end.endereco,
            numero: end.numero,
            complemento: end.complemento,
            cep: end.cep,
            rotulo: end.rotulo,
          );
          if (!identical(res, cli)) {
            cli = res;
            cliAlterado = true;
          }
        }

        if (cliAlterado) {
          alterou = true;
          return cli.copyWith(atualizadaEm: agora);
        }
        return c;
      }).toList();

      final novosFornecedores = loja.fornecedoresLoja.map((f) {
        final fDigits = f.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
        if (fDigits == digitos &&
            usuario.foto.isNotEmpty &&
            f.foto != usuario.foto) {
          alterou = true;
          return f.copyWith(foto: usuario.foto, atualizadaEm: agora);
        }
        return f;
      }).toList();

      if (alterou) {
        houveAlteracaoGeral = true;
        final atualizada = loja.copyWith(
          membros: novosMembros,
          clientesLoja: novosClientes,
          fornecedoresLoja: novosFornecedores,
        );
        final idxAtual = lojas.indexWhere((l) => l.id == lojaId);
        if (idxAtual != -1) {
          lojas[idxAtual] = atualizada;
        }
        await salvarNoCofre(atualizada);
      }
    }
    return houveAlteracaoGeral;
  }
}
