import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_coletiva_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    SharedPreferences.setMockInitialValues({});
    BancoDadosService.resetDbInstanciaParaTestes();
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  group('Username Soberano e Loja Coletiva Nous', () {
    test('usernameExibicao garante rigorosamente um único @ mesmo se cadastrado com arrobas repetidas', () {
      final u1 = UsuarioNous(
        cpf: '12345678901',
        nome: 'Leonardo',
        dataNascimento: '01/01/1990',
        nomeDeUsuario: 'taddeoleonardo',
      );
      expect(u1.usernameExibicao, '@taddeoleonardo');

      final u2 = UsuarioNous(
        cpf: '12345678901',
        nome: 'Leonardo',
        dataNascimento: '01/01/1990',
        nomeDeUsuario: '@taddeoleonardo',
      );
      expect(u2.usernameExibicao, '@taddeoleonardo');

      final u3 = UsuarioNous(
        cpf: '12345678901',
        nome: 'Leonardo',
        dataNascimento: '01/01/1990',
        nomeDeUsuario: '@@@taddeoleonardo',
      );
      expect(u3.usernameExibicao, '@taddeoleonardo');

      final u4 = UsuarioNous(
        cpf: '12345678901',
        nome: 'Leonardo',
        dataNascimento: '01/01/1990',
        nomeDeUsuario: '',
      );
      expect(u4.usernameExibicao, '');
    });

    test('Loja Coletiva Nous possui ID canônico e suporta alternância da função Desenvolvedor', () async {
      final pdv = PdvProvider();
      final lojaNous = Loja(
        id: PdvProvider.idLojaColetivaNous,
        nome: 'Nous',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: 'nousstudios72@gmail.com',
        categorias: 'Autogestão, Comunidade, Software Livre',
        tags: 'Autogestão, Comunidade, Software Livre',
        membros: [
          MembroLoja(
            cpf: '12345678901',
            nome: 'Leonardo',
            papel: PapelMembro.socio,
            desde: DateTime.now(),
            cargoPersonalizadoId: null,
          ),
        ],
      );

      // Adiciona loja ao provider
      await pdv.adicionarOuAtualizarLoja(lojaNous);

      // Alterna para desenvolvedor
      await pdv.alternarFuncaoDesenvolvedorNous('12345678901');
      final lojaDepois = pdv.buscarPorId(PdvProvider.idLojaColetivaNous);
      expect(lojaDepois, isNotNull);
      final membroDev = lojaDepois!.membros.first;
      expect(membroDev.cargoPersonalizadoId, 'desenvolvedor');

      // Alterna novamente para deixar de ser desenvolvedor
      await pdv.alternarFuncaoDesenvolvedorNous('12345678901');
      final lojaDepois2 = pdv.buscarPorId(PdvProvider.idLojaColetivaNous);
      final membroComum = lojaDepois2!.membros.first;
      expect(membroComum.cargoPersonalizadoId, isNull);
    });
  });
}
