import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_filtros_helper.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_modelos.dart';
import 'package:nous/src/features/pdv/models/agendamento_funcionamento.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';

void main() {
  group('AgendamentoFuncionamento', () {
    test('serialização toJson/fromJson preserva todos os campos com fallbacks', () {
      final ag = AgendamentoFuncionamento(
        ativo: true,
        modoProgramacao: 'calendario',
        diasSemana: const [1, 3, 5],
        datasEspecificas: [DateTime(2026, 12, 25)],
        horarioInicio: '09:30',
        horarioFim: '21:15',
      );
      final restaurado = AgendamentoFuncionamento.fromJson(ag.toJson());
      expect(restaurado, equals(ag));
      expect(restaurado.resumoLegivel, contains('09:30 às 21:15'));

      final vazio = AgendamentoFuncionamento.fromJson(const {});
      expect(vazio.ativo, isFalse);
      expect(vazio.modoProgramacao, 'dias_semana');
      expect(vazio.horarioInicio, '08:00');
      expect(vazio.horarioFim, '18:00');
    });

    test('estaNoPeriodoAtivo respeita dias da semana e intervalo de horário', () {
      const ag = AgendamentoFuncionamento(
        ativo: true,
        modoProgramacao: 'dias_semana',
        diasSemana: [1, 2, 3, 4, 5], // Seg a Sex
        horarioInicio: '08:00',
        horarioFim: '18:00',
      );

      // Segunda-feira 10:00 -> ativo
      expect(ag.estaNoPeriodoAtivo(DateTime(2026, 11, 30, 10, 0)), isTrue);
      // Segunda-feira 18:00 -> fechado
      expect(ag.estaNoPeriodoAtivo(DateTime(2026, 11, 30, 18, 0)), isFalse);
      // Domingo 10:00 -> fechado
      expect(ag.estaNoPeriodoAtivo(DateTime(2026, 11, 29, 10, 0)), isFalse);
    });

    test('estaNoPeriodoAtivo suporta turno com virada da noite', () {
      const ag = AgendamentoFuncionamento(
        ativo: true,
        modoProgramacao: 'dias_semana',
        diasSemana: [5], // Sexta
        horarioInicio: '20:00',
        horarioFim: '03:00',
      );

      // Sexta 22:00 -> aberto
      expect(ag.estaNoPeriodoAtivo(DateTime(2026, 12, 4, 22, 0)), isTrue);
      // Sábado 01:30 (continuação de sexta) -> aberto
      expect(ag.estaNoPeriodoAtivo(DateTime(2026, 12, 5, 1, 30)), isTrue);
      // Sábado 04:00 -> fechado
      expect(ag.estaNoPeriodoAtivo(DateTime(2026, 12, 5, 4, 0)), isFalse);
    });

    test('modo calendario valida apenas datas especificas', () {
      final ag = AgendamentoFuncionamento(
        ativo: true,
        modoProgramacao: 'calendario',
        datasEspecificas: [DateTime(2026, 12, 24)],
        horarioInicio: '10:00',
        horarioFim: '16:00',
      );
      expect(ag.estaNoPeriodoAtivo(DateTime(2026, 12, 24, 12, 0)), isTrue);
      expect(ag.estaNoPeriodoAtivo(DateTime(2026, 12, 25, 12, 0)), isFalse);
    });
  });

  group('ItemLoja oculto e BuscaMapaFiltrosHelper', () {
    test('ItemLoja persiste oculto e agendamento em toJson/fromJson', () {
      const ag = AgendamentoFuncionamento(
        ativo: true,
        horarioInicio: '11:00',
        horarioFim: '14:00',
      );
      final item = ItemLoja.novo(
        nome: 'Prato Executivo',
        preco: '25,00',
        oculto: true,
        ativo: false,
        agendamento: ag,
      );
      final restaurado = ItemLoja.fromJson(item.toJson());
      expect(restaurado.oculto, isTrue);
      expect(restaurado.ativo, isFalse);
      expect(restaurado.agendamento, equals(ag));
    });

    test('BuscaMapaFiltrosHelper exibe apenas itens visiveis dentro de categorias e oculta avulsos e ocultos', () {
      final itemNaCategoria = ItemLoja.novo(
        nome: 'Embalagem Pequena',
        preco: '2,00',
        oculto: false,
      );
      final itemOcultoNaCategoria = ItemLoja.novo(
        nome: 'Embalagem Oculta',
        preco: '3,00',
        oculto: true,
      );
      final itemOcultoAvulso = ItemLoja.novo(
        nome: 'Item Oculto Avulso',
        preco: '20,00',
        oculto: true,
      );
      final loja = Loja(
        id: 'loja_1',
        nome: 'Loja Teste',
        cnpj: '',
        telefone: '',
        endereco: 'Rua A',
        numero: '10',
        email: '',
        categorias: 'Restaurante',
        tags: '',
        categoriasLoja: [
          CategoriaLoja.nova(
            nome: 'Marmita',
            preco: '20,00',
            itemIds: [itemNaCategoria.id, itemOcultoNaCategoria.id],
          ),
        ],
        itensLoja: [
          ItemLoja.novo(nome: 'Item Visivel Avulso', preco: '10,00', ativo: true),
          itemNaCategoria,
          itemOcultoNaCategoria,
          itemOcultoAvulso,
        ],
      );

      final resultados = BuscaMapaFiltrosHelper.filtrarProdutos(
        [loja],
        '',
        const {FiltroBuscaMapa.todos},
      );
      final nomes = resultados.map((r) => r.item.nome).toList();
      expect(nomes, isNot(contains('Item Visivel Avulso')));
      expect(nomes, isNot(contains('Embalagem Oculta')));
      expect(nomes, isNot(contains('Item Oculto Avulso')));
      expect(nomes, contains('Embalagem Pequena'));
      final combinado = resultados.firstWhere((r) => r.item.id == itemNaCategoria.id);
      expect(combinado.categoria?.nome, 'Marmita');
      expect(combinado.precoTotal, 22.0);
    });
  });

  group('PublicacaoSocial visualizações únicas', () {
    test('totalVisualizacoesUnicas contabiliza cada CPF apenas uma vez', () {
      final pub = PublicacaoSocial(
        id: 'pub_1',
        autorCpf: '11111111111',
        tipo: TipoFeedSocial.fotos,
        criadaEm: DateTime(2026, 11, 30),
        atualizadaEm: DateTime(2026, 11, 30),
        visualizacoes: 5, // contador legado inflado
        visualizadoresCpfs: const [
          '111.111.111-11',
          '11111111111',
          '22222222222',
          '',
        ],
      );
      expect(pub.totalVisualizacoesUnicas, 2);
      expect(
        pub.visualizadoresUnicosCpfs,
        containsAll(['11111111111', '22222222222']),
      );
    });
  });
}
