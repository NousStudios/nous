import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/atualizacao_service.dart';
import 'package:nous/src/core/services/changelog_service.dart';
import 'package:nous/src/core/services/sessao_retorno_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('ChangelogService - Sanitização Amigável para o Usuário', () {
    test('remove referências a arquivos .dart e links de código', () {
      const linhaBruta =
          'Implementada navegação adaptável Desktop vs Mobile ([barra_navegacao_widget.dart](file:///d:/Nous/nous/lib/barra.dart)); '
          'no Celular barra estilo WhatsApp (`BarraNavegacaoWidget`)';

      final resultado = ChangelogService.sanitizarLinhaParaUsuario(linhaBruta);

      expect(resultado, isNotNull);
      expect(resultado!.contains('.dart'), isFalse);
      expect(resultado.contains('file:///'), isFalse);
      expect(resultado.contains('`'), isFalse);
      expect(resultado.contains('Implementada navegação adaptável'), isTrue);
    });

    test('remove escopos técnicos como (`chat`, `pdv`)', () {
      const linhaBruta = '**Mensageria Estilo WhatsApp + Discord (`chat`, `pdv`):**';
      final resultado = ChangelogService.sanitizarLinhaParaUsuario(linhaBruta);

      expect(resultado, isNotNull);
      expect(resultado!.contains('chat, pdv'), isFalse);
      expect(resultado.contains('`'), isFalse);
      expect(resultado.startsWith('Mensageria Estilo WhatsApp + Discord'), isTrue);
    });

    test('descarta itens puramente técnicos de documentação interna e refatoração', () {
      const linha1 = 'Adicionada diretriz de delegação econômica para subagentes em AGENTS.md';
      const linha2 = 'Configurada a skill reatividade-e-exclusao e tabela em MAPA_DO_APP.md';
      const linha3 = 'Completados os 17 campos ausentes em PedidoLoja.copyWith';

      expect(ChangelogService.sanitizarLinhaParaUsuario(linha1), isNull);
      expect(ChangelogService.sanitizarLinhaParaUsuario(linha2), isNull);
      expect(ChangelogService.sanitizarLinhaParaUsuario(linha3), isNull);
    });

    test('remove preposições órfãs e links .md/.ps1 sem quebrar a frase', () {
      const linha1 =
          'Corrigido em [timeline_sync_repositorio.dart](file:///a.dart) e [timeline_sync_service.dart](file:///b.dart), preservando as postagens.';
      const linha2 =
          'Botão de atualização da [custom_app_bar.dart](file:///c.dart) aprimorado.';
      const linha3 =
          'Script atualizado via [gerar_instalador.ps1](file:///d.ps1).';

      final r1 = ChangelogService.sanitizarLinhaParaUsuario(linha1);
      final r2 = ChangelogService.sanitizarLinhaParaUsuario(linha2);
      final r3 = ChangelogService.sanitizarLinhaParaUsuario(linha3);

      expect(r1, 'Corrigido preservando as postagens.');
      expect(r2, 'Botão de atualização aprimorado.');
      expect(r3, 'Script atualizado.');
    });

    test('simplifica termos técnicos como PDV Provider, SQLite e WebSocket para usuário leigo', () {
      const linhaTecnica =
          'Melhorada a sincronização do PDV Provider via WebSocket e SQLite com OutboxPdvService.';
      const linhaSuiteTestes =
          'Nova Suíte de Testes de Segurança, Interações de Tela e Rede E2E (`test`, `pdv`).';

      final resultado = ChangelogService.sanitizarLinhaParaUsuario(linhaTecnica);

      expect(resultado, isNotNull);
      expect(resultado!.toLowerCase(), isNot(contains('pdv provider')));
      expect(resultado.toLowerCase(), isNot(contains('websocket')));
      expect(resultado.toLowerCase(), isNot(contains('sqlite')));
      expect(resultado.toLowerCase(), isNot(contains('outboxpdvservice')));
      expect(resultado, contains('sistema de vendas'));
      expect(resultado, contains('rede local'));
      expect(resultado, contains('memória do aparelho'));
      expect(ChangelogService.sanitizarLinhaParaUsuario(linhaSuiteTestes), isNull);
    });

    test('obterPorVersaoExata não retorna versão antiga quando a nova ainda não existe no changelog local', () {
      final exata = ChangelogService.obterPorVersaoExata('99.99.99');
      expect(exata, isNull);
    });

    test('sanitizarMarkdownParaUsuario converte descrição da release do GitHub em itens simples', () {
      const releaseMarkdown = '''
## Novidades da versão v1.2.0
### Melhorias Gerais
- **Vendas mais rápidas (`pdv`):** Melhorado o PDV Provider para salvar pedidos direto na memória do aparelho (SQLite).
  - Detalhe técnico interno via PdvProvider.copyWith.
- **Nova Suíte de Testes (`test`):** Adicionados 10 novos testes.
''';

      final itens = ChangelogService.sanitizarMarkdownParaUsuario(releaseMarkdown);

      expect(itens, contains('Melhorias Gerais.'));
      expect(
        itens.any((i) => i.contains('sistema de vendas') && !i.contains('PDV Provider') && !i.contains('SQLite')),
        isTrue,
      );
      expect(itens.any((i) => i.contains('copyWith') || i.contains('Suíte de Testes')), isFalse);
    });
  });

  group('SessaoRetorno - Serialização e Desserialização', () {
    test('converte para json e restaura com integridade', () {
      const sessaoOriginal = SessaoRetorno(
        cpf: '12345678900',
        modoVisitante: false,
        lojaId: 'loja_restaurante_central',
        abaLoja: 1,
        slotPrincipal: 0,
        subIndicePrincipal: 1,
      );

      final json = sessaoOriginal.toJson();
      final sessaoRestaurada = SessaoRetorno.fromJson(json);

      expect(sessaoRestaurada.cpf, '12345678900');
      expect(sessaoRestaurada.modoVisitante, isFalse);
      expect(sessaoRestaurada.lojaId, 'loja_restaurante_central');
      expect(sessaoRestaurada.abaLoja, 1);
      expect(sessaoRestaurada.slotPrincipal, 0);
      expect(sessaoRestaurada.subIndicePrincipal, 1);
    });

    test('trata nulos com segurança', () {
      final sessaoVazia = SessaoRetorno.fromJson({});
      expect(sessaoVazia.cpf, '');
      expect(sessaoVazia.modoVisitante, isFalse);
      expect(sessaoVazia.lojaId, isNull);
    });
  });

  group('AtualizacaoService - Comparação de Versões Semver e Detecção de Releases', () {
    test('compara versões corretamente', () {
      expect(AtualizacaoService.versaoMaior('1.1.55', '1.1.54'), isTrue);
      expect(AtualizacaoService.versaoMaior('1.2.0', '1.1.99'), isTrue);
      expect(AtualizacaoService.versaoMaior('2.0.0', '1.99.99'), isTrue);
      expect(AtualizacaoService.versaoMaior('1.1.54', '1.1.54'), isFalse);
      expect(AtualizacaoService.versaoMaior('1.1.53', '1.1.54'), isFalse);
    });

    test('extrai número de build de títulos e corpo da release GitHub', () {
      expect(
        AtualizacaoService.extrairBuildRelease('Nous v1.1.63 (Build 165)', ''),
        165,
      );
      expect(
        AtualizacaoService.extrairBuildRelease('Nous v1.2.0', 'Versão compilada no build 170 com melhorias'),
        170,
      );
      expect(
        AtualizacaoService.extrairBuildRelease('Release sem build', 'Sem menção'),
        isNull,
      );
    });

    test('ehMaisRecente detecta versões maiores e builds superiores', () {
      // Caso 1: Versão semver estritamente maior
      expect(
        AtualizacaoService.ehMaisRecente(
          versaoRemota: '1.1.64',
          versaoLocal: '1.1.63',
          buildRemoto: 165,
          buildLocal: 165,
        ),
        isTrue,
      );

      // Caso 2: Mesma versão semver mas build superior (hotfix ou re-release)
      expect(
        AtualizacaoService.ehMaisRecente(
          versaoRemota: '1.1.63',
          versaoLocal: '1.1.63',
          buildRemoto: 166,
          buildLocal: 165,
        ),
        isTrue,
      );

      // Caso 3: Mesma versão e mesmo build (já atualizado)
      expect(
        AtualizacaoService.ehMaisRecente(
          versaoRemota: '1.1.63',
          versaoLocal: '1.1.63',
          buildRemoto: 165,
          buildLocal: 165,
        ),
        isFalse,
      );

      // Caso 4: Versão remota inferior
      expect(
        AtualizacaoService.ehMaisRecente(
          versaoRemota: '1.1.62',
          versaoLocal: '1.1.63',
          buildRemoto: 164,
          buildLocal: 165,
        ),
        isFalse,
      );
    });

    test('monitoramento contínuo pode ser iniciado e parado sem erros', () {
      AtualizacaoService.iniciarMonitoramentoContinuo(
        intervalo: const Duration(seconds: 1),
      );
      AtualizacaoService.pararMonitoramentoContinuo();
    });

    test(
        'extrairTagDeUrlRelease e montarUrlDownloadDiretoPorTag funcionam no fallback web sem API',
        () {
      expect(
        AtualizacaoService.extrairTagDeUrlRelease(
          'https://github.com/NousStudios/nous/releases/tag/v1.1.73',
        ),
        '1.1.73',
      );
      expect(
        AtualizacaoService.extrairTagDeUrlRelease(
          'https://github.com/NousStudios/nous/releases',
        ),
        isNull,
      );

      expect(
        AtualizacaoService.montarUrlDownloadDiretoPorTag(
          '1.1.73',
          isWindows: false,
        ),
        'https://github.com/NousStudios/nous/releases/download/v1.1.73/Nous_Android_v1.1.73_Versao_Teste.apk',
      );
      expect(
        AtualizacaoService.montarUrlDownloadDiretoPorTag(
          '1.1.73',
          isWindows: true,
          pastaProtegida: false,
        ),
        'https://github.com/NousStudios/nous/releases/download/v1.1.73/Nous_Windows_v1.1.73.zip',
      );
      expect(
        AtualizacaoService.montarUrlDownloadDiretoPorTag(
          '1.1.73',
          isWindows: true,
          pastaProtegida: true,
        ),
        'https://github.com/NousStudios/nous/releases/download/v1.1.73/Nous_Instalador_v1.1.73_Versao_Teste.exe',
      );
    });
  });
}
