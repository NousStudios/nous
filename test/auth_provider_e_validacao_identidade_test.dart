import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/models/solicitacao_validacao_identidade.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_excluidas_service.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';
import 'package:nous/src/features/auth/services/validacao_identidade_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cpfValidoA = '52998224725';
  const cpfValidoB = '11144477735';
  const cpfValidador = '71428793860';
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_auth_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );

    SharedPreferences.setMockInitialValues({});
    BancoDadosService.resetDbInstanciaParaTestes();
    await BancoDadosService.db;
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CpfValidator', () {
    test('valida CPFs matematicamente válidos com e sem máscara', () {
      expect(CpfValidator.isValid(cpfValidoA), isTrue);
      expect(CpfValidator.isValid('529.982.247-25'), isTrue);
      expect(CpfValidator.isValid(cpfValidoB), isTrue);
    });

    test('rejeita dígitos repetidos, verificadores inválidos e tamanhos errados',
        () {
      expect(CpfValidator.isValid('11111111111'), isFalse);
      expect(CpfValidator.isValid('000.000.000-00'), isFalse);
      expect(CpfValidator.isValid('99999999999'), isFalse);
      expect(CpfValidator.isValid('52998224720'), isFalse);
      expect(CpfValidator.isValid('52998224715'), isFalse);
      expect(CpfValidator.isValid('123456'), isFalse);
      expect(CpfValidator.isValid(''), isFalse);
    });

    test('executa limpeza, máscara, formatação e exibição protegida', () {
      expect(CpfValidator.onlyDigits('529.982.247-25'), cpfValidoA);
      expect(CpfValidator.format(cpfValidoA), '529.982.247-25');
      expect(CpfValidator.applyMask('529982'), '529.982.');
      expect(
        CpfValidator.formatProtegido(cpfValidoA),
        '529.•••.•••-••',
      );
      expect(
        CpfValidator.formatProtegido(cpfValidoA, revelado: true),
        '529.982.247-25',
      );
    });
  });

  group('ContasExcluidasService', () {
    test('registra tombstone, verifica estaExcluido e remove por CPF',
        () async {
      const usuario = UsuarioNous(
        cpf: '529.982.247-25',
        nome: 'Ana Silva',
        apelido: 'Ana',
        localNascimento: 'Recife - PE',
        dataNascimento: '1990-01-15',
        criadoEm: '2026-01-01T10:00:00.000Z',
      );

      final registro = await ContasExcluidasService.registrarExclusao(usuario);
      expect(registro, isNotNull);
      expect(registro!.cpf, cpfValidoA);
      expect(registro.nome, 'Ana Silva');

      expect(await ContasExcluidasService.estaExcluido(cpfValidoA), isTrue);
      expect(
        await ContasExcluidasService.estaExcluido('529.982.247-25'),
        isTrue,
      );
      expect(await ContasExcluidasService.estaExcluido(cpfValidoB), isFalse);
      expect(await ContasExcluidasService.estaExcluido(''), isFalse);

      final todas = await ContasExcluidasService.carregarTodas();
      expect(todas.any((c) => c.cpf == cpfValidoA), isTrue);

      await ContasExcluidasService.removerPorCpf(cpfValidoA);
      expect(await ContasExcluidasService.estaExcluido(cpfValidoA), isFalse);
    });
  });

  group('ValidacaoIdentidadeService', () {
    test('submete solicitação, aprova com assinatura Ed25519 e lista por status',
        () async {
      final pubCandidato =
          await CriptografiaService.obterOuGerarChavePublica(cpfValidoA);
      final pubValidador =
          await CriptografiaService.obterOuGerarChavePublica(cpfValidador);

      final candidato = UsuarioNous(
        cpf: cpfValidoA,
        nome: 'Carlos Pereira',
        apelido: 'Carlinhos',
        nomeDeUsuario: 'carlinhos',
        dataNascimento: '1988-04-20',
        chavePublica: pubCandidato,
      );

      final submetida =
          await ValidacaoIdentidadeService.submeterSolicitacao(candidato);
      expect(submetida.id, startsWith('val_'));
      expect(submetida.status, StatusValidacaoIdentidade.pendente);
      expect(submetida.cpfCandidato, cpfValidoA);

      final pendentes = await ValidacaoIdentidadeService.listarSolicitacoes(
        status: StatusValidacaoIdentidade.pendente,
      );
      expect(pendentes.any((s) => s.id == submetida.id), isTrue);

      final ok = await ValidacaoIdentidadeService.aprovarIdentidade(
        solicitacao: submetida,
        cpfValidador: cpfValidador,
        nomeValidador: 'Validadora Soberana',
      );
      expect(ok, isTrue);

      final aprovadas = await ValidacaoIdentidadeService.listarSolicitacoes(
        status: StatusValidacaoIdentidade.aprovado,
      );
      final aprovada = aprovadas.firstWhere((s) => s.id == submetida.id);
      expect(aprovada.cpfValidador, cpfValidador);
      expect(aprovada.nomeValidador, 'Validadora Soberana');
      expect(aprovada.assinaturaValidador, isNotEmpty);

      final assinaturaValida = await CriptografiaService.verificarAssinatura(
        mensagem: aprovada.gerarCargaParaAssinatura(),
        assinaturaHex: aprovada.assinaturaValidador,
        chavePublicaHex: pubValidador,
      );
      expect(assinaturaValida, isTrue);
    });

    test('rejeita solicitação com justificativa e filtra rejeitadas', () async {
      const candidato = UsuarioNous(
        cpf: cpfValidoB,
        nome: 'Bruno Costa',
        apelido: 'Bruno',
        dataNascimento: '1992-07-10',
      );

      final submetida =
          await ValidacaoIdentidadeService.submeterSolicitacao(candidato);
      final ok = await ValidacaoIdentidadeService.rejeitarIdentidade(
        solicitacao: submetida,
        cpfValidador: cpfValidador,
        nomeValidador: 'Validadora Soberana',
        justificativa: 'Documento ilegível',
      );
      expect(ok, isTrue);

      final rejeitadas = await ValidacaoIdentidadeService.listarSolicitacoes(
        status: StatusValidacaoIdentidade.rejeitado,
      );
      final rejeitada = rejeitadas.firstWhere((s) => s.id == submetida.id);
      expect(rejeitada.justificativa, 'Documento ilegível');
      expect(rejeitada.estaRejeitado, isTrue);
    });
  });

  group('AuthProvider', () {
    test('fluxo de cadastro, login, logout e isolamento por CPF', () async {
      final auth = AuthProvider();
      await auth.carregarCacheContas();

      auth.updateCpf('123');
      expect(auth.isValid, isFalse);
      expect(auth.errorMessage, isNull);

      auth.updateCpf('11111111111');
      expect(auth.isValid, isFalse);
      expect(auth.errorMessage, 'CPF inválido');

      auth.updateCpf('529.982.247-25');
      expect(auth.isValid, isTrue);
      expect(auth.errorMessage, isNull);
      expect(auth.cpf, cpfValidoA);

      await auth.registrarNovaContaCompleta(
        nome: 'Alice Ferreira',
        apelido: 'Alice',
        nomeDeUsuario: 'alice.nous',
        foto: '',
        biografia: 'Produtora local',
        dadosPrivados: const ['telefone'],
      );

      expect(auth.contaAtual, isNotNull);
      expect(auth.contaAtual!.cpf, cpfValidoA);
      expect(auth.contaAtual!.nome, 'Alice Ferreira');
      expect(auth.contaAtual!.chavePublica, isNotEmpty);

      auth.sair();
      expect(auth.contaAtual, isNull);
      expect(auth.cpf, isEmpty);
      expect(auth.modoVisitante, isFalse);

      auth.updateCpf(cpfValidoB);
      expect(await auth.buscarConta(), isFalse);
      await auth.associarConta(
        nome: 'Bernardo Lima',
        dataNascimento: '1985-09-30',
      );
      expect(auth.contaAtual, isNotNull);
      expect(auth.contaAtual!.cpf, cpfValidoB);
      expect(auth.contaAtual!.nome, 'Bernardo Lima');

      auth.sair();
      auth.updateCpf(cpfValidoA);
      final encontrouA = await auth.buscarConta();
      expect(encontrouA, isTrue);
      expect(auth.contaAtual, isNotNull);
      expect(auth.contaAtual!.cpf, cpfValidoA);
      expect(auth.contaAtual!.nome, 'Alice Ferreira');

      auth.dispose();
    });
  });
}
