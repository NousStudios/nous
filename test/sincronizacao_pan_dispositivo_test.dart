import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_sincronizacao_dados_helper.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_usuarios_mesclagem_helper.dart';

void main() {
  group('Sincronização Pan-Dispositivo por CPF', () {
    test('Mesclagem de UsuarioNous preserva dados de ambas as pontas', () {
      const local = UsuarioNous(
        cpf: '12345678900',
        nome: 'João da Silva',
        apelido: 'joaozinho',
        nomeDeUsuario: '',
        dataNascimento: '01/01/1990',
        emails: ['joao@gmail.com'],
        foto: 'caminho/foto/local.jpg',
        nomeMae: 'Maria da Silva',
        nomePai: '',
        localNascimento: 'São Paulo - SP',
        tipoSanguineo: 'O+',
        estadoCivil: 'Solteiro',
      );

      const remoto = UsuarioNous(
        cpf: '12345678900',
        nome: 'João da Silva',
        apelido: 'joao',
        nomeDeUsuario: 'joaonous',
        dataNascimento: '01/01/1990',
        emails: ['joao@trabalho.com'],
        foto: '',
        nomeMae: '',
        nomePai: 'José da Silva',
        localNascimento: '',
        tipoSanguineo: '',
        estadoCivil: '',
      );

      final mesclado = UsuarioNous(
        cpf: local.cpf.isNotEmpty ? local.cpf : remoto.cpf,
        nome: local.nome.isNotEmpty ? local.nome : remoto.nome,
        apelido: local.apelido.isNotEmpty ? local.apelido : remoto.apelido,
        nomeDeUsuario: local.nomeDeUsuario.isNotEmpty
            ? local.nomeDeUsuario
            : remoto.nomeDeUsuario,
        dataNascimento: local.dataNascimento.isNotEmpty
            ? local.dataNascimento
            : remoto.dataNascimento,
        emails: {...local.emails, ...remoto.emails}.toList(),
        foto: local.foto.isNotEmpty ? local.foto : remoto.foto,
        nomePai: local.nomePai.isNotEmpty ? local.nomePai : remoto.nomePai,
        nomeMae: local.nomeMae.isNotEmpty ? local.nomeMae : remoto.nomeMae,
        localNascimento: local.localNascimento.isNotEmpty
            ? local.localNascimento
            : remoto.localNascimento,
        tipoSanguineo: local.tipoSanguineo.isNotEmpty
            ? local.tipoSanguineo
            : remoto.tipoSanguineo,
        estadoCivil: local.estadoCivil.isNotEmpty
            ? local.estadoCivil
            : remoto.estadoCivil,
      );

      expect(mesclado.cpf, equals('12345678900'));
      expect(mesclado.nome, equals('João da Silva'));
      expect(mesclado.nomeDeUsuario, equals('joaonous'));
      expect(mesclado.nomeMae, equals('Maria da Silva'));
      expect(mesclado.nomePai, equals('José da Silva'));
      expect(mesclado.localNascimento, equals('São Paulo - SP'));
      expect(mesclado.tipoSanguineo, equals('O+'));
      expect(mesclado.estadoCivil, equals('Solteiro'));
      expect(mesclado.emails, containsAll(['joao@gmail.com', 'joao@trabalho.com']));
      expect(mesclado.foto, equals('caminho/foto/local.jpg'));
    });

    test('ReferenciaLoja serializa e desserializa perfeitamente', () {
      const ref = ReferenciaLoja(
        lojaId: 'loja_empresa_123',
        cpfDonoOriginal: '98765432100',
      );

      final json = ref.toJson();
      final restaurada = ReferenciaLoja.fromJson(json);

      expect(restaurada.lojaId, equals('loja_empresa_123'));
      expect(restaurada.cpfDonoOriginal, equals('98765432100'));
    });

    test(
        'consolidarLojaComImagensLocais preserva fotos locais quando remota traz caminhos de outra plataforma',
        () {
      // 1. Simula arquivo físico existente localmente
      final tempDir = Directory.systemTemp.createTempSync('nous_test_imgs_');
      final logoLocalFile = File('${tempDir.path}/minha_logo.png')..writeAsStringSync('dummy');
      final catLocalFile = File('${tempDir.path}/minha_cat.png')..writeAsStringSync('dummy');
      final itemLocalFile = File('${tempDir.path}/meu_item.png')..writeAsStringSync('dummy');

      final lojaLocal = Loja(
        id: 'loja_1',
        cpfDonoOriginal: '11111111111',
        nome: 'Loja Local',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        logo: logoLocalFile.path,
        categoriasLoja: [
          CategoriaLoja(
            id: 'cat_1',
            nome: 'Bebidas',
            foto: catLocalFile.path,
          ),
        ],
        itensLoja: [
          ItemLoja(
            id: 'item_1',
            nome: 'Suco Natural',
            preco: '10.00',
            imagens: [itemLocalFile.path],
          ),
        ],
      );

      // 2. Loja remota recebida com caminhos do Android que não existem neste dispositivo
      const lojaRemota = Loja(
        id: 'loja_1',
        cpfDonoOriginal: '11111111111',
        nome: 'Loja Local Atualizada',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        logo: '/data/user/0/com.example.nous/files/Nous/imagens/remota_99999999.png',
        categoriasLoja: [
          CategoriaLoja(
            id: 'cat_1',
            nome: 'Bebidas Geladas',
            foto: '/data/user/0/com.example.nous/files/Nous/imagens/remota_88888888.png',
          ),
        ],
        itensLoja: [
          ItemLoja(
            id: 'item_1',
            nome: 'Suco Natural de Laranja',
            preco: '12.00',
            imagens: ['/data/user/0/com.example.nous/files/Nous/imagens/remota_77777777.png'],
          ),
        ],
      );

      final consolidada = LojasService.consolidarLojaComImagensLocais(
        lojaRemota,
        lojaLocal,
        manterItensAusentes: true,
      );

      // Nome e preço foram atualizados
      expect(consolidada.nome, equals('Loja Local Atualizada'));
      expect(consolidada.itensLoja.first.nome, equals('Suco Natural de Laranja'));
      expect(consolidada.itensLoja.first.preco, equals('12.00'));

      // Imagens locais válidas foram 100% preservadas e não foram sobrescritas pelos caminhos do Android
      expect(consolidada.logo, equals(logoLocalFile.path));
      expect(consolidada.categoriasLoja.first.foto, equals(catLocalFile.path));
      expect(consolidada.itensLoja.first.imagens.first, equals(itemLocalFile.path));

      tempDir.deleteSync(recursive: true);
    });

    test('consolidarLojaComImagensLocais mescla mesas e auditoria sem perda', () {
      final lojaLocal = Loja(
        id: 'loja_1',
        cpfDonoOriginal: '11111111111',
        nome: 'Loja Local',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        mesas: const [MesaLoja(id: 'm1', numero: '1')],
        acoes: [
          RegistroAcao(
            id: 'a1',
            tipo: TipoAcao.dadosLojaAtualizados,
            nomeAutor: 'Alice',
            cpfAutor: '11111111111',
            emailAutor: 'alice@email.com',
            descricao: 'Criou mesa',
            dataHora: DateTime.now(),
          ),
        ],
      );

      final lojaRemota = Loja(
        id: 'loja_1',
        cpfDonoOriginal: '11111111111',
        nome: 'Loja Local',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        mesas: const [MesaLoja(id: 'm2', numero: '2')],
        acoes: [
          RegistroAcao(
            id: 'a2',
            tipo: TipoAcao.dadosLojaAtualizados,
            nomeAutor: 'Bob',
            cpfAutor: '22222222222',
            emailAutor: 'bob@email.com',
            descricao: 'Atualizou item',
            dataHora: DateTime.now(),
          ),
        ],
      );

      final consolidada = LojasService.consolidarLojaComImagensLocais(
        lojaRemota,
        lojaLocal,
        manterItensAusentes: true,
      );

      expect(consolidada.mesas.length, equals(2));
      expect(consolidada.mesas.map((m) => m.id), containsAll(['m1', 'm2']));
      expect(consolidada.acoes.length, equals(2));
      expect(consolidada.acoes.map((a) => a.id), containsAll(['a1', 'a2']));
    });

    test('UsuarioNous separa Identidade civil de Perfil Social público', () {
      const usuario = UsuarioNous(
        cpf: '12345678900',
        nome: 'Carlos Eduardo Souza',
        apelido: 'cadu',
        dataNascimento: '15/05/1992',
        foto: 'caminho/identidade.jpg',
        biografia: 'Bio padrão',
        nomePublico: 'Dudu Souza',
        apelidoPublico: 'duduzin',
        fotoPublica: 'caminho/publico.jpg',
      );

      // Getters retornam dados customizados do perfil público
      expect(usuario.nomeExibicao, equals('Dudu Souza'));
      expect(usuario.apelidoExibicao, equals('duduzin'));
      expect(usuario.fotoExibicao, equals('caminho/publico.jpg'));

      // Dados de Identidade do Usuário permanecem intactos
      expect(usuario.nome, equals('Carlos Eduardo Souza'));
      expect(usuario.apelido, equals('cadu'));
      expect(usuario.foto, equals('caminho/identidade.jpg'));

      // Serialização JSON preserva ambos
      final json = usuario.toJson();
      final reconstruido = UsuarioNous.fromJson(json);

      expect(reconstruido.nome, equals('Carlos Eduardo Souza'));
      expect(reconstruido.nomePublico, equals('Dudu Souza'));
      expect(reconstruido.apelido, equals('cadu'));
      expect(reconstruido.apelidoPublico, equals('duduzin'));
      expect(reconstruido.foto, equals('caminho/identidade.jpg'));
      expect(reconstruido.fotoPublica, equals('caminho/publico.jpg'));

      // Fallback quando campos públicos estão vazios
      final usuarioSemPublico = usuario.copyWith(
        nomePublico: '',
        apelidoPublico: '',
        fotoPublica: '',
      );
      expect(usuarioSemPublico.nomeExibicao, equals('Carlos Eduardo Souza'));
      expect(usuarioSemPublico.apelidoExibicao, equals('cadu'));
      expect(usuarioSemPublico.fotoExibicao, equals('caminho/identidade.jpg'));
    });

    test('UsuarioNous gerencia permissões granulares por campo e respeita privacidade de nome civil com fallback para apelido', () {
      final user = UsuarioNous(
        cpf: '11122233344',
        nome: 'Leonardo Cidadão Brasileiro',
        apelido: 'Léo',
        dataNascimento: '1990-01-01',
        dadosPrivados: const ['nome', 'cpf'],
      );

      // Terceiro não autorizado vê censurado ou apelido
      expect(user.nomeExibicaoPara(cpfVisualizador: '99988877766'), equals('Léo'));

      // Dono com dado revelado localmente vê nome completo
      expect(user.nomeExibicaoPara(reveladoParaDono: true), equals('Leonardo Cidadão Brasileiro'));

      // Concede permissão ao terceiro 99988877766
      final autorizado = user.concederAutorizacao('nome', '99988877766');
      expect(autorizado.obterCpfsAutorizadosPara('nome'), contains('99988877766'));
      expect(autorizado.nomeExibicaoPara(cpfVisualizador: '99988877766'), equals('Leonardo Cidadão Brasileiro'));

      // Revoga permissão
      final revogado = autorizado.revogarAutorizacao('nome', '99988877766');
      expect(revogado.obterCpfsAutorizadosPara('nome'), isEmpty);
      expect(revogado.nomeExibicaoPara(cpfVisualizador: '99988877766'), equals('Léo'));
    });

    test('consolidarLojaComImagensLocais atualiza pedidos para estados terminais (concluido/cancelado) e quitado', () {
      final horaCriacao = DateTime(2026, 11, 3, 10, 0);

      // Celular tem o pedido como 'novo' ou 'aceito' e não quitado
      final pedidoCelular = PedidoLoja(
        id: 'ped_1',
        numero: 101,
        clienteNome: 'Cliente Teste',
        produtoNome: 'Marmita Tradicional',
        dataHora: horaCriacao,
        status: StatusPedido.aceito,
        valor: 50.0,
        quitado: false,
        valorPago: 0.0,
      );

      final lojaCelular = Loja(
        id: 'loja_providence',
        cpfDonoOriginal: '11111111111',
        nome: 'Marmitaria Providence',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        pedidosLoja: [pedidoCelular],
      );

      // Balcão atualizou o mesmo pedido para 'concluido' e quitado
      final pedidoBalcao = PedidoLoja(
        id: 'ped_1',
        numero: 101,
        clienteNome: 'Cliente Teste',
        produtoNome: 'Marmita Tradicional',
        dataHora: horaCriacao,
        status: StatusPedido.concluido,
        valor: 50.0,
        quitado: true,
        valorPago: 50.0,
      );

      final lojaBalcao = lojaCelular.copyWith(
        pedidosLoja: [pedidoBalcao],
      );

      // Ao sincronizar a loja do balcão no celular:
      final consolidada = LojasService.consolidarLojaComImagensLocais(
        lojaBalcao,
        lojaCelular,
      );

      expect(consolidada.pedidosLoja.length, equals(1));
      final pedidoFinal = consolidada.pedidosLoja.first;
      expect(pedidoFinal.status, equals(StatusPedido.concluido));
      expect(pedidoFinal.quitado, isTrue);
      expect(pedidoFinal.valorPago, equals(50.0));
    });

    test('Ordenação de pedidos exibe os mais recentes no topo (ordem decrescente de dataHora e número)', () {
      final p1 = PedidoLoja(
        id: 'p1',
        numero: 1,
        clienteNome: 'Cliente 1',
        produtoNome: 'Prato 1',
        dataHora: DateTime(2026, 11, 3, 10, 0),
        status: StatusPedido.novo,
        valor: 20.0,
      );
      final p2 = PedidoLoja(
        id: 'p2',
        numero: 2,
        clienteNome: 'Cliente 2',
        produtoNome: 'Prato 2',
        dataHora: DateTime(2026, 11, 3, 11, 30),
        status: StatusPedido.novo,
        valor: 25.0,
      );
      final p3 = PedidoLoja(
        id: 'p3',
        numero: 3,
        clienteNome: 'Cliente 3',
        produtoNome: 'Prato 3',
        dataHora: DateTime(2026, 11, 3, 11, 30),
        status: StatusPedido.novo,
        valor: 30.0,
      );

      final lista = [p1, p2, p3];
      lista.sort((a, b) {
        final cmp = b.dataHora.compareTo(a.dataHora);
        if (cmp != 0) return cmp;
        return b.numero.compareTo(a.numero);
      });

      // Mais recente primeiro: p3 (11:30, num 3), depois p2 (11:30, num 2), depois p1 (10:00, num 1)
      expect(lista.map((p) => p.numero).toList(), equals([3, 2, 1]));
    });

    test('UsuarioNous.mesclarCom preserva selos de validacao, chaves e perfil social', () {
      const local = UsuarioNous(
        cpf: '11122233344',
        nome: 'Maria Silva',
        dataNascimento: '01/01/1990',
        chavePublica: 'pub_ed25519_local',
        chaveTrocaPublica: 'x25519_local',
        criadoEm: '2026-01-01T10:00:00.000',
        verificado: true,
        validadoPorCpf: '99988877766',
        validadoPorNome: 'Validador 1',
        validadoEm: '2026-10-01T10:00:00.000',
        validacoes: [
          {
            'cpf': '99988877766',
            'nome': 'Validador 1',
            'dataHora': '2026-10-01T10:00:00.000',
            'assinatura': 'sig1',
          },
        ],
        links: ['https://nous.org.br'],
        coresPerfil: {'fundo': '#112233'},
      );

      const remoto = UsuarioNous(
        cpf: '11122233344',
        nome: 'Maria Silva',
        dataNascimento: '01/01/1990',
        biografia: 'Nova bio atualizada',
        verificado: true,
        validacoes: [
          {
            'cpf': '55544433322',
            'nome': 'Validador 2',
            'dataHora': '2026-11-01T12:00:00.000',
            'assinatura': 'sig2',
          },
        ],
        links: ['https://coop.br'],
        coresPerfil: {'destaque': '#AABBCC'},
      );

      final reconciliado = local.mesclarCom(remoto);
      expect(reconciliado.verificado, isTrue);
      expect(reconciliado.totalValidacoes, equals(2));
      expect(reconciliado.validadoPorCpf, equals('99988877766'));
      expect(reconciliado.chavePublica, equals('pub_ed25519_local'));
      expect(reconciliado.chaveTrocaPublica, equals('x25519_local'));
      expect(reconciliado.criadoEm, equals('2026-01-01T10:00:00.000'));
      expect(reconciliado.biografia, equals('Nova bio atualizada'));
      expect(reconciliado.links, containsAll(['https://nous.org.br', 'https://coop.br']));
      expect(reconciliado.coresPerfil['fundo'], equals('#112233'));
      expect(reconciliado.coresPerfil['destaque'], equals('#AABBCC'));

      // Em atualização explícita (priorizarOutro: true), edições sociais do remoto prevalecem,
      // mas as validações comunitárias continuam unificadas sem perda.
      final atualizado = local.mesclarCom(remoto, priorizarOutro: true);
      expect(atualizado.verificado, isTrue);
      expect(atualizado.totalValidacoes, equals(2));
      expect(atualizado.biografia, equals('Nova bio atualizada'));
      expect(atualizado.links, equals(['https://coop.br']));
      expect(atualizado.coresPerfil, equals({'destaque': '#AABBCC'}));
      expect(atualizado.chavePublica, equals('pub_ed25519_local'));
    });

    test('buscarFotoClientePorCpf ignora fotos que coincidam com qualquer logo de loja', () {
      final tempDir = Directory.systemTemp.createTempSync('nous_foto_test_');
      final logoProvidenceFile = File('${tempDir.path}/logo_providence.png')..writeAsStringSync('dummy');
      final logoMarmitariaFile = File('${tempDir.path}/logo_marmitaria.png')..writeAsStringSync('dummy');

      final lojaMarmitaria = Loja(
        id: 'loja_marmitaria',
        nome: 'Marmitaria',
        cpfDonoOriginal: '11122233344',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        logo: logoMarmitariaFile.path,
        clientesLoja: [
          Cliente(
            id: 'c1',
            nome: 'Claudiane',
            cnpj: '99988877766',
            foto: logoProvidenceFile.path,
          ),
        ],
      );

      final lojaProvidence = Loja(
        id: 'loja_providence',
        nome: 'Providência',
        cpfDonoOriginal: '11122233344',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        logo: logoProvidenceFile.path,
      );

      final foto = PdvSincronizacaoDadosHelper.buscarFotoClientePorCpf(
        [lojaMarmitaria, lojaProvidence],
        '99988877766',
      );

      // Não deve retornar a logo da loja Providência como foto da Claudiane, mesmo o arquivo existindo
      expect(foto, isNull);

      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('mesclarUsuarios respeita Last-Write-Wins (LWW) para foto e fotoPublica', () {
      const local = UsuarioNous(
        cpf: '99988877766',
        nome: 'Claudiane',
        dataNascimento: '01/01/1990',
        foto: 'C:/app/fotos/logo_providence.png',
        fotoPublica: 'C:/app/fotos/logo_providence.png',
        atualizadoEm: '2026-11-20T10:00:00.000',
      );

      const remotoMaisRecente = UsuarioNous(
        cpf: '99988877766',
        nome: 'Claudiane',
        dataNascimento: '01/01/1990',
        foto: 'C:/app/fotos/foto_pessoal_claudiane.png',
        fotoPublica: 'C:/app/fotos/foto_pessoal_claudiane.png',
        atualizadoEm: '2026-11-25T15:30:00.000',
      );

      final mesclado = SincronizadorUsuariosMesclagemHelper.mesclarUsuarios(
        local,
        remotoMaisRecente,
      );

      expect(mesclado.foto, equals('C:/app/fotos/foto_pessoal_claudiane.png'));
      expect(mesclado.fotoPublica, equals('C:/app/fotos/foto_pessoal_claudiane.png'));
    });

    test('ConsolidadorLojaLocal respeita LWW na atualização de logo da loja', () {
      final lojaLocal = Loja(
        id: 'loja_1',
        nome: 'Loja Teste',
        cpfDonoOriginal: '11122233344',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        logo: 'C:/app/fotos/logo_antiga.png',
        dadosAtualizadosEm: DateTime.parse('2026-11-20T10:00:00.000'),
      );

      final lojaRemotaMaisRecente = Loja(
        id: 'loja_1',
        nome: 'Loja Teste',
        cpfDonoOriginal: '11122233344',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        logo: 'C:/app/fotos/logo_nova.png',
        dadosAtualizadosEm: DateTime.parse('2026-11-25T12:00:00.000'),
      );

      final consolidada = ConsolidadorLojaLocal.consolidar(
        lojaRemotaMaisRecente,
        lojaLocal,
      );

      expect(consolidada.logo, equals('C:/app/fotos/logo_nova.png'));
    });
  });
}
