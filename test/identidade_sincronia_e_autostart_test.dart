import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/helpers/auth_emails_helper.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_emails_usuario.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_sincronizacao_dados_helper.dart';
import 'package:nous/src/features/pdv/services/backup_merge_helper.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/gerenciador_dispositivo_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/servidor_auto_start_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_usuarios_mesclagem_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('UsuarioNous — telefones, endereços e mesclagem', () {
    test('serializa e desserializa novos campos com fallback seguro', () {
      const legado = {'cpf': '12345678901', 'nome': 'Maria'};
      final uLegado = UsuarioNous.fromJson(legado);
      expect(uLegado.telefone, '');
      expect(uLegado.telefonesAdicionais, isEmpty);
      expect(uLegado.enderecosAdicionais, isEmpty);

      final completo = uLegado.copyWith(
        telefone: '(11) 99999-0001',
        telefonesAdicionais: const ['(11) 98888-0002', '(11) 99999-0001'],
        cepResidencial: '01001-000',
        enderecoResidencial: 'Praça da Sé',
        numeroResidencial: '10',
        enderecosAdicionais: const [
          EnderecoCliente(
            id: 'end_trab',
            rotulo: 'Trabalho',
            cep: '01310-100',
            endereco: 'Av. Paulista',
            numero: '1000',
            complemento: 'Sala 5',
          ),
        ],
      );

      final restaurado = UsuarioNous.fromJson(completo.toJson());
      expect(restaurado.telefone, '(11) 99999-0001');
      expect(restaurado.todosTelefones.length, 2);
      expect(restaurado.todosEnderecos.length, 2);
      expect(restaurado.enderecosAdicionais.first.rotulo, 'Trabalho');
      expect(restaurado.enderecosAdicionais.first.complemento, 'Sala 5');
    });

    test('mesclarCom une telefones, endereços e e-mails sem perder adições', () {
      final a = UsuarioNous(
        cpf: '12345678901',
        nome: 'Ana',
        dataNascimento: '',
        emails: const ['ana@um.com'],
        telefone: '(11) 91111-1111',
        telefonesAdicionais: const ['(11) 92222-2222'],
        enderecosAdicionais: const [
          EnderecoCliente(id: 'e1', endereco: 'Rua A', numero: '1'),
        ],
        atualizadoEm: '2026-12-30T10:00:00Z',
      );
      final b = UsuarioNous(
        cpf: '12345678901',
        nome: 'Ana',
        dataNascimento: '',
        emails: const ['ana@dois.com'],
        telefone: '(11) 91111-1111',
        telefonesAdicionais: const ['(11) 93333-3333'],
        enderecosAdicionais: const [
          EnderecoCliente(id: 'e2', endereco: 'Rua B', numero: '2'),
        ],
        atualizadoEm: '2026-12-30T09:00:00Z',
      );

      final m = a.mesclarCom(b);
      expect(m.emails, containsAll(['ana@um.com', 'ana@dois.com']));
      expect(m.todosTelefones.length, 3);
      expect(m.enderecosAdicionais.length, 2);
    });

    test('contaLocalPrecisaEnvio detecta mudanças em conteúdo de emails, telefones e endereços', () {
      const base = UsuarioNous(
        cpf: '12345678901',
        nome: 'Carlos',
        dataNascimento: '',
        emails: ['a@x.com'],
        telefone: '(11) 90000-0001',
      );
      expect(
        SincronizadorUsuariosMesclagemHelper.contaLocalPrecisaEnvio(base, base),
        isFalse,
      );
      expect(
        SincronizadorUsuariosMesclagemHelper.contaLocalPrecisaEnvio(
          base.copyWith(emails: const ['b@x.com']),
          base,
        ),
        isTrue,
      );
      expect(
        SincronizadorUsuariosMesclagemHelper.contaLocalPrecisaEnvio(
          base.copyWith(telefonesAdicionais: const ['(11) 90000-0002']),
          base,
        ),
        isTrue,
      );
      expect(
        SincronizadorUsuariosMesclagemHelper.contaLocalPrecisaEnvio(
          base.copyWith(enderecoResidencial: 'Rua Nova'),
          base,
        ),
        isTrue,
      );
    });
  });

  group('Sincronia UsuarioNous <-> Cliente / LWW / Backup', () {
    test('sincronizarDadosUsuarioEmLojas propaga e-mails, telefones e endereços com atualizadaEm', () async {
      final loja = Loja(
        id: 'l1',
        nome: 'Padaria',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        redesSociais: '',
        categorias: '',
        tags: '',
        clientesLoja: [
          Cliente(
            id: 'c1',
            nome: 'Antigo',
            cnpj: '123.456.789-01',
            telefone: '(11) 91111-0001',
            endereco: 'Rua Antiga',
            numero: '10',
          ),
        ],
      );
      final usuario = UsuarioNous(
        cpf: '12345678901',
        nome: 'João Silva',
        dataNascimento: '',
        emails: const ['joao@um.com', 'joao@dois.com'],
        telefone: '(11) 92222-0002',
        enderecoResidencial: 'Rua Nova',
        numeroResidencial: '55',
      );
      final lojas = [loja];
      Loja? salva;
      final alterou = await PdvSincronizacaoDadosHelper.sincronizarDadosUsuarioEmLojas(
        lojas: lojas,
        usuario: usuario,
        salvarNoCofre: (l) async => salva = l,
      );

      expect(alterou, isTrue);
      expect(salva, isNotNull);
      final cli = salva!.clientesLoja.first;
      expect(cli.nome, 'João Silva');
      expect(cli.todosEmails, containsAll(['joao@um.com', 'joao@dois.com']));
      expect(cli.todosTelefones.length, 2);
      expect(cli.todosEnderecos.length, 2);
      expect(cli.atualizadaEm, isNotNull);
    });

    test('mesclarDoisClientes une listas adicionais em edições concorrentes', () {
      final t1 = DateTime.utc(2026, 12, 30, 10, 0);
      final t2 = DateTime.utc(2026, 12, 30, 11, 0);
      final a = Cliente(
        id: 'c1',
        nome: 'Ana',
        telefone: '(11) 91111-1111',
        telefonesAdicionais: const ['(11) 92222-2222'],
        email: 'ana1@x.com',
        emailsAdicionais: const ['ana2@x.com'],
        endereco: 'Rua A',
        numero: '1',
        enderecosAdicionais: const [
          EnderecoCliente(id: 'e1', endereco: 'Rua Extra A', numero: '9'),
        ],
        atualizadaEm: t1,
      );
      final b = Cliente(
        id: 'c1',
        nome: 'Ana Atualizada',
        telefone: '(11) 91111-1111',
        telefonesAdicionais: const ['(11) 93333-3333'],
        email: 'ana1@x.com',
        emailsAdicionais: const ['ana3@x.com'],
        endereco: 'Rua B',
        numero: '2',
        enderecosAdicionais: const [
          EnderecoCliente(id: 'e2', endereco: 'Rua Extra B', numero: '8'),
        ],
        atualizadaEm: t2,
      );

      final m = ConsolidadorLwwEMidias.mesclarDoisClientes(a, b);
      expect(m.nome, 'Ana Atualizada');
      expect(m.todosTelefones.length, 3);
      expect(m.todosEmails, containsAll(['ana1@x.com', 'ana2@x.com', 'ana3@x.com']));
      expect(m.todosEnderecos.length, 4);
    });

    test('BackupMergeHelper preserva listas adicionais e regras de frete/comanda', () {
      final existente = Loja(
        id: 'l1',
        nome: 'Loja',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        redesSociais: '',
        categorias: '',
        tags: '',
        clientesLoja: [
          Cliente(
            id: 'c1',
            nome: 'Pedro',
            cnpj: '12345678901',
            telefone: '(11) 91111-1111',
          ),
        ],
      );
      final importada = existente.copyWith(
        clientesLoja: [
          Cliente(
            id: 'c1',
            nome: 'Pedro',
            cnpj: '12345678901',
            telefone: '(11) 91111-1111',
            telefonesAdicionais: const ['(11) 94444-4444'],
            emailsAdicionais: const ['pedro2@x.com'],
            enderecosAdicionais: const [
              EnderecoCliente(id: 'e_bkp', endereco: 'Av. Backup', numero: '7'),
            ],
            fretePadrao: 12.5,
            isentoFrete: true,
            camposClienteComanda: const ['nome', 'telefone'],
          ),
        ],
      );

      final mesclada = BackupMergeHelper.mesclarLojas(
        existente: existente,
        importada: importada,
      );
      final cli = mesclada.clientesLoja.first;
      expect(cli.telefonesAdicionais, contains('(11) 94444-4444'));
      expect(cli.todosEmails, contains('pedro2@x.com'));
      expect(cli.todosEnderecos.length, 1);
      expect(cli.fretePadrao, 12.5);
      expect(cli.isentoFrete, isTrue);
      expect(cli.camposClienteComanda, const ['nome', 'telefone']);
    });
  });

  group('Regra de mínimo 1 e-mail associado ao CPF', () {
    test('AuthEmailsHelper bloqueia remoção quando há somente 1 e-mail', () async {
      const conta = UsuarioNous(
        cpf: '12345678901',
        nome: 'Lucas',
        dataNascimento: '',
        emails: ['unico@x.com'],
        emailsVerificados: ['unico@x.com'],
      );
      final res = await AuthEmailsHelper.removerEmail(
        conta: conta,
        email: 'unico@x.com',
        emailAtivoAtual: 'unico@x.com',
        exigirMinimoUm: true,
        propagarUsuarioAtualizado: (_) {},
      );
      expect(res.erro, isNotNull);
      expect(res.contaAtualizada.emails, ['unico@x.com']);
    });

    testWidgets('BlocoEmailsUsuario desabilita exclusão com 1 e-mail e habilita com 2+', (tester) async {
      final theme = ThemeController.currentTheme.value;
      const contaUmEmail = UsuarioNous(
        cpf: '12345678901',
        nome: 'Lucas',
        dataNascimento: '',
        emails: ['unico@x.com'],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocoEmailsUsuario(
              theme: theme,
              usuario: contaUmEmail,
              emailAtivo: 'unico@x.com',
              ehProprioUsuario: true,
              ocultarDados: false,
              decoracao: const BoxDecoration(),
              onAdicionarEmail: () {},
              onRemoverEmail: (_) {},
            ),
          ),
        ),
      );
      final btnUnico = tester.widget<IconButton>(find.byType(IconButton));
      expect(btnUnico.onPressed, isNull);
      expect(
        find.text('O único e-mail associado ao CPF não pode ser removido.'),
        findsOneWidget,
      );

      const contaDoisEmails = UsuarioNous(
        cpf: '12345678901',
        nome: 'Lucas',
        dataNascimento: '',
        emails: ['um@x.com', 'dois@x.com'],
      );
      String? removido;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocoEmailsUsuario(
              theme: theme,
              usuario: contaDoisEmails,
              emailAtivo: 'um@x.com',
              ehProprioUsuario: true,
              ocultarDados: false,
              decoracao: const BoxDecoration(),
              onAdicionarEmail: () {},
              onRemoverEmail: (e) => removido = e,
            ),
          ),
        ),
      );
      final botoes = tester.widgetList<IconButton>(find.byType(IconButton)).toList();
      expect(botoes.length, 2);
      expect(botoes.first.onPressed, isNotNull);
      await tester.tap(find.byType(IconButton).last);
      expect(removido, 'dois@x.com');
    });
  });

  group('Rede local conhecida e auto-start Desktop', () {
    test('GerenciadorDispositivoLocal reconhece servidor por lojaId, ip:porta e legado', () async {
      expect(
        await GerenciadorDispositivoLocal.ehServidorConhecido(
          lojaId: 'loja_a',
          ip: '192.168.0.10',
          porta: 8080,
        ),
        isFalse,
      );
      await GerenciadorDispositivoLocal.registrarServidorConhecido(
        lojaId: 'loja_a',
        ip: '192.168.0.10',
        porta: 8080,
      );
      expect(
        await GerenciadorDispositivoLocal.ehServidorConhecido(
          lojaId: 'loja_a',
          ip: '192.168.0.99',
          porta: 8080,
        ),
        isTrue,
      );
      expect(
        await GerenciadorDispositivoLocal.ehServidorConhecido(
          lojaId: 'outra',
          ip: '192.168.0.10',
          porta: 8080,
        ),
        isTrue,
      );
    });

    test('ServidorAutoStartService preserva intenção no logout e zera ao desligar manualmente', () async {
      await ServidorAutoStartService.registrarServidorLocal(
        ativo: true,
        lojaId: 'loja_padaria',
      );
      await ServidorAutoStartService.registrarCloudflare(ativo: true);
      await ServidorAutoStartService.registrarLogoutExplicito(true);

      final aposLogout = await ServidorAutoStartService.lerPreferencias();
      expect(aposLogout.servidorAtivo, isTrue);
      expect(aposLogout.lojaId, 'loja_padaria');
      expect(aposLogout.cloudflareAtivo, isTrue);
      expect(await ServidorAutoStartService.usuarioSaiuExplicitamente(), isTrue);

      await ServidorAutoStartService.registrarServidorLocal(ativo: false);
      await ServidorAutoStartService.registrarCloudflare(ativo: false);
      final aposDesligar = await ServidorAutoStartService.lerPreferencias();
      expect(aposDesligar.servidorAtivo, isFalse);
      expect(aposDesligar.cloudflareAtivo, isFalse);
    });

    test('mesmoTelefone não confunde DDDs diferentes (11 vs 21) e normaliza DDI 55', () {
      const a = UsuarioNous(
        cpf: '12345678901',
        nome: 'Teste',
        dataNascimento: '',
        telefone: '(11) 98888-7777',
        telefonesAdicionais: ['(21) 98888-7777', '+55 11 98888-7777'],
      );
      expect(a.todosTelefones.length, 2);
      expect(a.todosTelefones, contains('(11) 98888-7777'));
      expect(a.todosTelefones, contains('(21) 98888-7777'));

      final cli = Cliente(
        id: 'c1',
        nome: 'Teste',
        telefone: '(11) 98888-7777',
        telefonesAdicionais: const ['(21) 98888-7777', '+55 11 98888-7777'],
        endereco: 'Rua A',
        numero: '10',
        enderecosAdicionais: const [
          EnderecoCliente(id: 'e1', endereco: 'Rua A', numero: '10'),
          EnderecoCliente(id: 'e2', endereco: 'Rua B', numero: '20'),
        ],
      );
      expect(cli.todosTelefones.length, 2);
      expect(cli.todosEnderecos.length, 2);
    });
  });
}
