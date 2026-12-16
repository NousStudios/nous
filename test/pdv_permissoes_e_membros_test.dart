import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_membros_cargos_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_permissoes_helper.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Loja _criarLojaBase({
  String id = 'loja_teste_1',
  String cpfDono = '11122233344',
  String nome = 'Padaria Popular',
  List<MembroLoja> membros = const [],
  List<CargoLoja> cargos = const [],
  Map<String, Map<String, bool>> permissoesNativas = const {},
}) {
  return Loja(
    id: id,
    cpfDonoOriginal: cpfDono,
    nome: nome,
    cnpj: '12.345.678/0001-90',
    telefone: '11999999999',
    endereco: 'Rua Central',
    numero: '100',
    email: 'contato@padaria.org',
    categorias: 'Padaria',
    tags: 'pão, café',
    membros: membros,
    cargosPersonalizados: cargos,
    permissoesCargosNativos: permissoesNativas,
  );
}

MembroLoja _membro(
  String cpf,
  String nome,
  PapelMembro papel, {
  String? cargoId,
}) {
  return MembroLoja(
    cpf: cpf,
    nome: nome,
    papel: papel,
    desde: DateTime(2026, 1, 10),
    cargoPersonalizadoId: cargoId,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_pdv_permissoes_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    SharedPreferences.setMockInitialValues({});
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PdvPermissoesHelper', () {
    const cpfDono = '111.222.333-44';
    const cpfSocio = '222.333.444-55';
    const cpfAdmin = '333.444.555-66';
    const cpfFunc = '444.555.666-77';
    const cpfExterno = '999.888.777-66';

    final loja = _criarLojaBase(
      cpfDono: '11122233344',
      membros: [
        _membro('11122233344', 'Dono', PapelMembro.dono),
        _membro('22233344455', 'Sócio', PapelMembro.socio),
        _membro('33344455566', 'Admin', PapelMembro.admin),
        _membro('44455566677', 'Funcionário', PapelMembro.funcionario),
      ],
    );

    test('Hierarquia nativa: dono e sócio têm acesso total', () {
      for (final cpf in [cpfDono, cpfSocio]) {
        expect(PdvPermissoesHelper.podeEditarAbaLoja(loja, cpf), isTrue);
        expect(PdvPermissoesHelper.podeUsarImpressora(loja, cpf), isTrue);
        expect(PdvPermissoesHelper.podeEditarDadosLoja(loja, cpf), isTrue);
        expect(PdvPermissoesHelper.podeEditarLocalizacaoMapa(loja, cpf), isTrue);
        expect(PdvPermissoesHelper.podeUsarFinanceiro(loja, cpf), isTrue);
        expect(PdvPermissoesHelper.podeRegistrarPagamento(loja, cpf), isTrue);
        expect(PdvPermissoesHelper.podeGerenciarMembros(loja, cpf), isTrue);
        expect(PdvPermissoesHelper.podeResetarTransacoes(loja, cpf), isTrue);
        expect(PdvPermissoesHelper.podeExcluirLoja(loja, cpf), isTrue);
      }
    });

    test('Hierarquia nativa: admin vs funcionário seguem permissões padrão', () {
      // Admin: catálogo, impressora, financeiro e pagamento liberados; gestão crítica bloqueada
      expect(PdvPermissoesHelper.podeEditarAbaLoja(loja, cpfAdmin), isTrue);
      expect(PdvPermissoesHelper.podeUsarImpressora(loja, cpfAdmin), isTrue);
      expect(PdvPermissoesHelper.podeUsarFinanceiro(loja, cpfAdmin), isTrue);
      expect(PdvPermissoesHelper.podeRegistrarPagamento(loja, cpfAdmin), isTrue);
      expect(PdvPermissoesHelper.podeEditarDadosLoja(loja, cpfAdmin), isFalse);
      expect(PdvPermissoesHelper.podeEditarLocalizacaoMapa(loja, cpfAdmin), isFalse);
      expect(PdvPermissoesHelper.podeGerenciarMembros(loja, cpfAdmin), isFalse);
      expect(PdvPermissoesHelper.podeResetarTransacoes(loja, cpfAdmin), isFalse);
      expect(PdvPermissoesHelper.podeExcluirLoja(loja, cpfAdmin), isFalse);

      // Funcionário: apenas financeiro liberado por padrão
      expect(PdvPermissoesHelper.podeUsarFinanceiro(loja, cpfFunc), isTrue);
      expect(PdvPermissoesHelper.podeEditarAbaLoja(loja, cpfFunc), isFalse);
      expect(PdvPermissoesHelper.podeUsarImpressora(loja, cpfFunc), isFalse);
      expect(PdvPermissoesHelper.podeEditarDadosLoja(loja, cpfFunc), isFalse);
      expect(PdvPermissoesHelper.podeRegistrarPagamento(loja, cpfFunc), isFalse);
      expect(PdvPermissoesHelper.podeGerenciarMembros(loja, cpfFunc), isFalse);
      expect(PdvPermissoesHelper.podeExcluirLoja(loja, cpfFunc), isFalse);
    });

    test('Cargo personalizado sobrepõe permissão nativa para funcionário e admin', () {
      final cargoCaixa = CargoLoja(
        id: 'cargo_caixa',
        nome: 'Caixa Avançado',
        permissoes: {
          PermissaoLojaConst.editarAbaLoja: true,
          PermissaoLojaConst.usarImpressora: true,
          PermissaoLojaConst.usarFinanceiro: false, // bloqueia mesmo sendo padrão true
        },
      );

      final lojaComCargo = _criarLojaBase(
        cpfDono: '11122233344',
        cargos: [cargoCaixa],
        membros: [
          _membro('11122233344', 'Dono', PapelMembro.dono, cargoId: 'cargo_caixa'),
          _membro('33344455566', 'Admin', PapelMembro.admin, cargoId: 'cargo_caixa'),
          _membro('44455566677', 'Func', PapelMembro.funcionario, cargoId: 'cargo_caixa'),
        ],
      );

      // Funcionário ganha editarAbaLoja/usarImpressora e perde usarFinanceiro
      expect(PdvPermissoesHelper.podeEditarAbaLoja(lojaComCargo, cpfFunc), isTrue);
      expect(PdvPermissoesHelper.podeUsarImpressora(lojaComCargo, cpfFunc), isTrue);
      expect(PdvPermissoesHelper.podeUsarFinanceiro(lojaComCargo, cpfFunc), isFalse);
      expect(PdvPermissoesHelper.podeRegistrarPagamento(lojaComCargo, cpfFunc), isFalse);

      // Admin também obedece ao cargo personalizado
      expect(PdvPermissoesHelper.podeUsarFinanceiro(lojaComCargo, cpfAdmin), isFalse);
      expect(PdvPermissoesHelper.podeRegistrarPagamento(lojaComCargo, cpfAdmin), isFalse);

      // Dono mantém poder soberano mesmo se vinculado a cargo restritivo
      expect(PdvPermissoesHelper.podeUsarFinanceiro(lojaComCargo, cpfDono), isTrue);
      expect(PdvPermissoesHelper.podeExcluirLoja(lojaComCargo, cpfDono), isTrue);
    });

    test('Restrições quando não há loja ativa, CPF nulo ou usuário externo', () {
      for (final par in <(Loja?, String?)>[
        (null, cpfDono),
        (loja, null),
        (loja, cpfExterno),
      ]) {
        final l = par.$1;
        final c = par.$2;
        expect(PdvPermissoesHelper.resolverMeuMembro(l, c), isNull);
        expect(PdvPermissoesHelper.podeEditarAbaLoja(l, c), isFalse);
        expect(PdvPermissoesHelper.podeUsarImpressora(l, c), isFalse);
        expect(PdvPermissoesHelper.podeEditarDadosLoja(l, c), isFalse);
        expect(PdvPermissoesHelper.podeEditarLocalizacaoMapa(l, c), isFalse);
        expect(PdvPermissoesHelper.podeUsarFinanceiro(l, c), isFalse);
        expect(PdvPermissoesHelper.podeRegistrarPagamento(l, c), isFalse);
        expect(PdvPermissoesHelper.podeGerenciarMembros(l, c), isFalse);
        expect(PdvPermissoesHelper.podeResetarTransacoes(l, c), isFalse);
        expect(PdvPermissoesHelper.podeExcluirLoja(l, c), isFalse);
      }
    });

    test('Dono original sem entrada explícita em membros é resolvido como dono', () {
      final lojaSemMembros = _criarLojaBase(cpfDono: '11122233344', membros: []);
      final resolvido = PdvPermissoesHelper.resolverMeuMembro(lojaSemMembros, cpfDono);

      expect(resolvido, isNotNull);
      expect(resolvido!.papel, PapelMembro.dono);
      expect(PdvPermissoesHelper.podeExcluirLoja(lojaSemMembros, cpfDono), isTrue);
    });
  });

  group('PdvMembrosCargosHelper', () {
    test('garantirDono preenche cpfDonoOriginal e/ou lista de membros quando ausentes', () {
      final lojaVazia = _criarLojaBase(cpfDono: '', membros: []);
      final corrigida = PdvMembrosCargosHelper.garantirDono(
        lojaVazia,
        cpf: '11122233344',
        nome: 'Ana Dona',
      );

      expect(corrigida, isNotNull);
      expect(corrigida!.cpfDonoOriginal, '11122233344');
      expect(corrigida.membros.length, 1);
      expect(corrigida.membros.first.papel, PapelMembro.dono);
      expect(corrigida.membros.first.nome, 'Ana Dona');

      // Segunda chamada quando já está íntegra retorna null
      final redundante = PdvMembrosCargosHelper.garantirDono(
        corrigida,
        cpf: '11122233344',
        nome: 'Ana Dona',
      );
      expect(redundante, isNull);

      // Loja com cpfDonoOriginal definido mas membros vazios adiciona o dono
      final semMembros = _criarLojaBase(cpfDono: '11122233344', membros: []);
      final comMembro = PdvMembrosCargosHelper.garantirDono(
        semMembros,
        cpf: '11122233344',
        nome: 'Ana Dona',
      );
      expect(comMembro, isNotNull);
      expect(comMembro!.membros.length, 1);
      expect(comMembro.cpfDonoOriginal, '11122233344');
    });

    test('Adição, vínculo e remoção de cargo personalizado desvincula membros afetados', () {
      final lojaInicial = _criarLojaBase(
        cpfDono: '11122233344',
        membros: [
          _membro('11122233344', 'Dono', PapelMembro.dono),
          _membro('22233344455', 'João', PapelMembro.funcionario),
          _membro('33344455566', 'Maria', PapelMembro.funcionario),
        ],
      );

      final cargoA = CargoLoja(
        id: 'cargo_a',
        nome: 'Cozinha',
        permissoes: {PermissaoLojaConst.editarAbaLoja: true},
      );
      final cargoB = CargoLoja(
        id: 'cargo_b',
        nome: 'Caixa',
        permissoes: {PermissaoLojaConst.usarImpressora: true},
      );

      var loja = PdvMembrosCargosHelper.adicionarCargoLoja(lojaInicial, cargoA);
      loja = PdvMembrosCargosHelper.adicionarCargoLoja(loja, cargoB);
      loja = PdvMembrosCargosHelper.vincularCargoAoMembro(loja, '22233344455', 'cargo_a');
      loja = PdvMembrosCargosHelper.vincularCargoAoMembro(loja, '33344455566', 'cargo_b');

      expect(loja.cargosPersonalizados.length, 2);
      expect(
        loja.membros.firstWhere((m) => m.cpf == '22233344455').cargoPersonalizadoId,
        'cargo_a',
      );

      // Remove cargo_a e garante que apenas João perde o vínculo; Maria mantém cargo_b
      loja = PdvMembrosCargosHelper.removerCargoLoja(loja, 'cargo_a');

      expect(loja.cargosAtivos.map((c) => c.id), ['cargo_b']);
      expect(
        loja.cargosPersonalizados.firstWhere((c) => c.id == 'cargo_a').excluido,
        isTrue,
      );
      final joao = loja.membros.firstWhere((m) => m.cpf == '22233344455');
      final maria = loja.membros.firstWhere((m) => m.cpf == '33344455566');
      expect(joao.cargoPersonalizadoId, isNull);
      expect(maria.cargoPersonalizadoId, 'cargo_b');
    });

    test('adicionarMembro impede CPF duplicado com máscara diferente e pesoPapel ordena papéis', () {
      final loja = _criarLojaBase(
        membros: [_membro('11122233344', 'Dono', PapelMembro.dono)],
      );

      final duplicado = PdvMembrosCargosHelper.adicionarMembro(
        loja,
        _membro('111.222.333-44', 'Duplicado', PapelMembro.admin),
      );
      expect(duplicado, isNull);

      final comNovo = PdvMembrosCargosHelper.adicionarMembro(
        loja,
        _membro('55566677788', 'Novo Admin', PapelMembro.admin),
      );
      expect(comNovo, isNotNull);
      expect(comNovo!.membros.length, 2);

      expect(
        PdvMembrosCargosHelper.pesoPapel(PapelMembro.socio) <
            PdvMembrosCargosHelper.pesoPapel(PapelMembro.admin),
        isTrue,
      );
      expect(
        PdvMembrosCargosHelper.pesoPapel(PapelMembro.admin) <
            PdvMembrosCargosHelper.pesoPapel(PapelMembro.funcionario),
        isTrue,
      );
    });
  });

  group('PdvProvider (entrarComCpf e entrarComoVisitante com SQLite FFI)', () {
    test('entrarComCpf carrega lojas do cofre do CPF e isola entre usuários', () async {
      const cpfA = '77788899900';
      const cpfB = '88899900011';

      final lojaA = _criarLojaBase(
        id: 'loja_cpf_a',
        cpfDono: cpfA,
        nome: 'Quitanda do A',
        membros: [_membro(cpfA, 'Dono A', PapelMembro.dono)],
      ).copyWith(
        pedidosLoja: [
          PedidoLoja(
            id: 'ped_privado_a',
            lojaId: 'loja_cpf_a',
            numero: 1,
            clienteNome: 'Cliente Privado',
            produtoNome: 'Cesta Orgânica',
            valor: 45.0,
            dataHora: DateTime(2026, 11, 10, 10, 0),
          ),
        ],
        movimentosEstoque: [
          MovimentoEstoque(
            id: 'mov_a1',
            itemId: 'item_1',
            tipo: TipoMovimentoEstoque.entrada,
            quantidade: 10,
            custoUnitario: 12.0,
            dataHora: DateTime(2026, 11, 10, 9, 0),
          ),
        ],
      );

      final lojaB = _criarLojaBase(
        id: 'loja_cpf_b',
        cpfDono: cpfB,
        nome: 'Oficina do B',
        membros: [_membro(cpfB, 'Dono B', PapelMembro.dono)],
      );

      await LojasService.salvarLojaIndividual(lojaA);
      await LojasService.salvarLojaIndividual(lojaB);

      final provider = PdvProvider();
      await provider.entrarComCpf(cpfA);

      expect(provider.modoVisitante, isFalse);
      expect(provider.cpfAtual, cpfA);
      expect(provider.lojas.any((l) => l.id == 'loja_cpf_a'), isTrue);
      expect(provider.lojas.any((l) => l.id == 'loja_cpf_b'), isFalse);

      final carregadaA = provider.buscarPorId('loja_cpf_a')!;
      expect(carregadaA.pedidosLoja.length, 1);
      expect(carregadaA.movimentosEstoque.length, 1);

      // Troca para CPF B: substitui o estado anterior
      await provider.entrarComCpf(cpfB);
      expect(provider.cpfAtual, cpfB);
      expect(provider.lojas.any((l) => l.id == 'loja_cpf_b'), isTrue);
      expect(provider.lojas.any((l) => l.id == 'loja_cpf_a'), isFalse);
    });

    test('entrarComoVisitante limpa CPF e expõe apenas visão pública das lojas', () async {
      final provider = PdvProvider();
      await provider.entrarComCpf('77788899900');
      expect(provider.cpfAtual, '77788899900');

      await provider.entrarComoVisitante();

      expect(provider.modoVisitante, isTrue);
      expect(provider.cpfAtual, isNull);
      expect(provider.lojas.any((l) => l.id == 'loja_cpf_a'), isTrue);

      final publicaA = provider.buscarPorId('loja_cpf_a')!;
      expect(publicaA.nome, 'Quitanda do A');
      // Dados privados não devem ser expostos na visão pública do visitante
      expect(publicaA.pedidosLoja, isEmpty);
      expect(publicaA.movimentosEstoque, isEmpty);
      expect(publicaA.membros, isEmpty);
    });
  });
}
