import 'dart:convert';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous_mesclagem_helper.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

class DadosAutopreenchimento {
  final String nome;
  final String apelido;
  final String dataNascimento;
  final String telefone;
  final List<String> telefonesAdicionais;
  final String endereco;
  final String numero;
  final List<EnderecoCliente> enderecosAdicionais;
  final String email;
  final List<String> emailsAdicionais;
  final String redesSociais;
  final String descricao;
  final String foto;
  final String origem;

  const DadosAutopreenchimento({
    required this.nome,
    this.apelido = '',
    this.dataNascimento = '',
    this.telefone = '',
    this.telefonesAdicionais = const [],
    this.endereco = '',
    this.numero = '',
    this.enderecosAdicionais = const [],
    this.email = '',
    this.emailsAdicionais = const [],
    this.redesSociais = '',
    this.descricao = '',
    this.foto = '',
    required this.origem,
  });
}

class DadosLocaisService {
  DadosLocaisService._();

  static Future<DadosAutopreenchimento?> buscarPorDocumento(
    String documento,
  ) async {
    final digitos = documento.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.length != 11 && digitos.length != 14) return null;

    final conta = digitos.length == 11
        ? await ContasNousService.buscarPorCpf(digitos)
        : null;

    final emailsConta = conta?.emails
            .map((e) => e.trim().toLowerCase())
            .where((e) => e.isNotEmpty)
            .toList() ??
        [];
    final nomeConta = conta?.nome.trim().toLowerCase() ?? '';

    String nome = conta?.nome ?? '';
    String dataNascimento = conta?.dataNascimento ?? '';
    String email =
        (conta != null && conta.emails.isNotEmpty) ? conta.emails.first : '';
    final emailsAdicionais = <String>[
      if (conta != null && conta.emails.length > 1)
        ...conta.emails.skip(1),
    ];
    String foto = conta?.foto ?? '';
    String telefone = conta?.telefone ?? '';
    final telefonesAdicionais = <String>[
      if (conta != null) ...conta.telefonesAdicionais,
    ];
    String endereco = conta?.enderecoResidencial ?? '';
    String numero = conta?.numeroResidencial ?? '';
    final enderecosAdicionais = <EnderecoCliente>[
      if (conta != null) ...conta.enderecosAdicionais,
    ];
    String redesSociais = '';
    String descricao = '';
    String origem = conta != null ? 'Conta Nous (${conta.nome})' : '';

    final db = await BancoDadosService.db;
    final rowsLojas = await db.query('lojas');

    void processarCliente(Cliente c) {
      if (c.excluido) return;
      final cDoc = c.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
      final cEmail = c.email.trim().toLowerCase();
      final cNome = c.nome.trim().toLowerCase();

      final mesmoDoc = cDoc.isNotEmpty && cDoc == digitos;
      final semDocConflitante = cDoc.isEmpty || cDoc == digitos;
      final mesmoEmail = semDocConflitante &&
          ((cEmail.isNotEmpty && emailsConta.contains(cEmail)) ||
              c.emailsAdicionais.any(
                (e) => emailsConta.contains(e.trim().toLowerCase()),
              ));
      final mesmoNome =
          semDocConflitante && nomeConta.isNotEmpty && cNome == nomeConta;

      if (mesmoDoc || mesmoEmail || mesmoNome) {
        if (nome.isEmpty && c.nome.isNotEmpty) nome = c.nome;
        if (email.isEmpty && c.email.isNotEmpty) email = c.email;
        for (final e in c.todosEmails) {
          final limpo = e.trim();
          if (limpo.isEmpty) continue;
          if (limpo.toLowerCase() == email.trim().toLowerCase()) continue;
          if (!emailsAdicionais
              .any((x) => x.trim().toLowerCase() == limpo.toLowerCase())) {
            emailsAdicionais.add(limpo);
          }
        }
        if (telefone.isEmpty && c.telefone.isNotEmpty) {
          telefone = c.telefone;
        }
        for (final t in c.todosTelefones) {
          final limpo = t.trim();
          if (limpo.isEmpty) continue;
          if (telefone.isNotEmpty &&
              UsuarioNousMesclagemHelper.mesmoTelefone(telefone, limpo)) {
            continue;
          }
          if (!telefonesAdicionais
              .any((x) => UsuarioNousMesclagemHelper.mesmoTelefone(x, limpo))) {
            telefonesAdicionais.add(limpo);
          }
        }
        if (endereco.isEmpty && c.endereco.isNotEmpty) {
          endereco = c.endereco;
        }
        if (numero.isEmpty && c.numero.isNotEmpty) {
          numero = c.numero;
        }
        final chavePrincipal = EnderecoCliente.gerarChaveNormalizada(
          endereco: endereco,
          numero: numero,
        );
        final chavesEnd = enderecosAdicionais
            .map((x) => x.chaveNormalizada)
            .toSet();
        for (final end in c.todosEnderecos) {
          if (end.vazio) continue;
          if (chavePrincipal.isNotEmpty &&
              end.chaveNormalizada == chavePrincipal) {
            continue;
          }
          if (chavesEnd.add(end.chaveNormalizada)) {
            enderecosAdicionais.add(end);
          }
        }
        if (redesSociais.isEmpty && c.redesSociais.isNotEmpty) {
          redesSociais = c.redesSociais;
        }
        if (descricao.isEmpty && c.descricao.isNotEmpty) {
          descricao = c.descricao;
        }
        if (foto.isEmpty && c.foto.isNotEmpty) {
          foto = c.foto;
        }
        if (origem.isEmpty) origem = 'Cadastro prévio de cliente';
      }
    }

    try {
      final rowsClientes = await db.query('clientes_loja');
      for (final rc in rowsClientes) {
        final raw = rc['dados_json'] as String?;
        if (raw == null || raw.isEmpty) continue;
        try {
          processarCliente(
            Cliente.fromJson(jsonDecode(raw) as Map<String, dynamic>),
          );
        } catch (_) {}
      }
    } catch (_) {}

    for (final row in rowsLojas) {
      final texto = row['dados_json'] as String?;
      if (texto == null || texto.isEmpty) continue;

      try {
        final loja = Loja.fromJson(jsonDecode(texto) as Map<String, dynamic>);
        if (loja.excluido) continue;
        final chave = 'nous_lojas_${row['cpf_dono']}';

          // 1. Vasculha cadastros de clientes da loja (fallback legado)
          for (final c in loja.clientesLoja) {
            processarCliente(c);
          }

          // 2. Vasculha fornecedores cadastrados na loja
          for (final f in loja.fornecedoresLoja) {
            final fDoc = f.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
            final fEmail = f.email.trim().toLowerCase();
            final fNome = f.nome.trim().toLowerCase();

            final mesmoDoc = fDoc.isNotEmpty && fDoc == digitos;
            final mesmoEmail = fEmail.isNotEmpty && emailsConta.contains(fEmail);
            final mesmoNome = nomeConta.isNotEmpty && fNome == nomeConta;

            if (mesmoDoc || mesmoEmail || mesmoNome) {
              if (nome.isEmpty && f.nome.isNotEmpty) nome = f.nome;
              if (email.isEmpty && f.email.isNotEmpty) email = f.email;
              if (telefone.isEmpty && f.telefone.isNotEmpty) {
                telefone = f.telefone;
              }
              if (endereco.isEmpty && f.endereco.isNotEmpty) {
                endereco = f.endereco;
              }
              if (numero.isEmpty && f.numero.isNotEmpty) {
                numero = f.numero;
              }
              if (redesSociais.isEmpty && f.redesSociais.isNotEmpty) {
                redesSociais = f.redesSociais;
              }
              if (foto.isEmpty && f.foto.isNotEmpty) {
                foto = f.foto;
              }
              if (origem.isEmpty) origem = 'Fornecedor local "${f.nome}"';
            }
          }

          // 2.5. Vasculha membros cadastrados na equipe da loja
          for (final m in loja.membros) {
            final mDoc = m.cpf.replaceAll(RegExp(r'[^0-9]'), '');
            if (mDoc.isNotEmpty && mDoc == digitos) {
              if (nome.isEmpty && m.nome.isNotEmpty) nome = m.nome;
              if (origem.isEmpty) origem = 'Equipe da loja "${loja.nome}"';
            }
          }

          // 3. Verifica dados da própria Loja (se for a loja criada por esse CPF ou coincidir o CNPJ)
          final cnpjLoja = loja.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
          final lojaDoCpf = chave.endsWith('_$digitos') ||
              loja.cpfDonoOriginal == digitos ||
              (cnpjLoja.isNotEmpty && cnpjLoja == digitos);

          if (lojaDoCpf) {
            if (nome.isEmpty && loja.nome.isNotEmpty) nome = loja.nome;
            if (email.isEmpty && loja.email.isNotEmpty) email = loja.email;
            if (telefone.isEmpty && loja.telefone.isNotEmpty) {
              telefone = loja.telefone;
            }
            if (endereco.isEmpty && loja.endereco.isNotEmpty) {
              endereco = loja.endereco;
            }
            if (numero.isEmpty && loja.numero.isNotEmpty) {
              numero = loja.numero;
            }
            if (redesSociais.isEmpty && loja.redesSociais.isNotEmpty) {
              redesSociais = loja.redesSociais;
            }
            if (digitos.length == 14 && foto.isEmpty && loja.logo.isNotEmpty) {
              foto = loja.logo;
            }
            if (origem.isEmpty) origem = 'Loja local "${loja.nome}"';
          }
        } catch (_) {}
      }

    // 4. Se a descrição ainda estiver vazia e a conta tiver dados pessoais adicionais, enriquece a descrição
    if (descricao.isEmpty && conta != null) {
      final partes = <String>[];
      if (conta.dataNascimento.isNotEmpty) {
        partes.add('Nasc: ${conta.dataNascimento}');
      }
      if (conta.localNascimento.isNotEmpty) {
        partes.add('Naturalidade: ${conta.localNascimento}');
      }
      if (conta.estadoCivil.isNotEmpty) {
        partes.add('Estado Civil: ${conta.estadoCivil}');
      }
      if (conta.tipoSanguineo.isNotEmpty) {
        partes.add('Tipo Sanguíneo: ${conta.tipoSanguineo}');
      }
      if (partes.isNotEmpty) {
        descricao = partes.join(' • ');
      }
    }

    if (nome.isEmpty && telefone.isEmpty && endereco.isEmpty && email.isEmpty) {
      return null;
    }

    return DadosAutopreenchimento(
      nome: nome,
      apelido: conta?.apelido ?? '',
      dataNascimento: dataNascimento,
      telefone: telefone,
      telefonesAdicionais: telefonesAdicionais,
      endereco: endereco,
      numero: numero,
      enderecosAdicionais: enderecosAdicionais,
      email: email,
      emailsAdicionais: emailsAdicionais,
      redesSociais: redesSociais,
      descricao: descricao,
      foto: foto,
      origem: origem.isEmpty ? 'Cadastro local' : origem,
    );
  }
}
