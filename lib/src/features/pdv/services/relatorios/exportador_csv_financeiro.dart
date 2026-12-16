import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:nous/src/core/utils/dinheiro_utils.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';

/// Exportador CSV financeiro no padrão brasileiro (UTF-8 com BOM, separador `;`,
/// vírgula decimal), compatível com Excel, LibreOffice e sistemas contábeis.
class ExportadorCsvFinanceiro {
  const ExportadorCsvFinanceiro._();

  static String _escapar(String texto) {
    final limpo = texto.replaceAll('\r', ' ').replaceAll('\n', ' ').trim();
    if (limpo.contains(';') || limpo.contains('"')) {
      return '"${limpo.replaceAll('"', '""')}"';
    }
    return limpo;
  }

  static String _num(double valor) =>
      DinheiroUtils.arredondarCentavos(valor).toStringAsFixed(2).replaceAll('.', ',');

  static String _dataHora(DateTime d) {
    String p2(int n) => n.toString().padLeft(2, '0');
    return '${p2(d.day)}/${p2(d.month)}/${d.year} ${p2(d.hour)}:${p2(d.minute)}';
  }

  /// Gera o conteúdo CSV completo (com BOM UTF-8 `\uFEFF`) do período financeiro.
  static String gerarConteudoCsv({
    required Loja loja,
    required String periodo,
    required List<PedidoLoja> vendasConcluidas,
    required List<PedidoLoja> pedidosComFiado,
    required DateTime? desde,
    required DateTime? ate,
    required List<PagamentoFuncionario> pagamentos,
    required List<GastoDiario> gastos,
    required double saidaEstoque,
  }) {
    final entradasPorForma = <String, double>{
      for (final forma in FinanceiroOperacoesHelper.formasDePagamento)
        forma: FinanceiroOperacoesHelper.calcularEntradasPorForma(
          vendasConcluidas,
          forma,
          pedidosComFiado: pedidosComFiado,
          desde: desde,
          ate: ate,
        ),
    };
    final totalEntradas = FinanceiroOperacoesHelper.calcularTotalEntradas(
      vendasConcluidas,
      pedidosComFiado: pedidosComFiado,
      desde: desde,
      ate: ate,
    );
    final totalPessoal =
        FinanceiroOperacoesHelper.obterTotalPagamentosPagos(pagamentos);
    final totalGastos = FinanceiroOperacoesHelper.obterTotalGastosPagos(gastos);
    final lucroBruto = DinheiroUtils.arredondarCentavos(totalEntradas - saidaEstoque);
    final resultadoLiquido = DinheiroUtils.arredondarCentavos(
      lucroBruto - totalPessoal - totalGastos,
    );

    final buf = StringBuffer('\uFEFF');
    buf.writeln('RESUMO FINANCEIRO - ${_escapar(loja.nome)}');
    buf.writeln('Periodo;${_escapar(periodo)}');
    buf.writeln('');
    buf.writeln('Indicador;Valor (R\$)');
    buf.writeln('Total de Entradas;${_num(totalEntradas)}');
    buf.writeln('Saida de Estoque (CMV);${_num(saidaEstoque)}');
    buf.writeln('Lucro Bruto;${_num(lucroBruto)}');
    buf.writeln('Pagamentos de Equipe;${_num(totalPessoal)}');
    buf.writeln('Gastos Operacionais;${_num(totalGastos)}');
    buf.writeln('Resultado Liquido;${_num(resultadoLiquido)}');
    buf.writeln('');

    buf.writeln('ENTRADAS POR FORMA DE PAGAMENTO');
    buf.writeln('Forma;Valor (R\$)');
    for (final e in entradasPorForma.entries) {
      buf.writeln('${_escapar(e.key)};${_num(e.value)}');
    }
    buf.writeln('');

    buf.writeln('VENDAS DO PERIODO');
    buf.writeln(
      'Numero;Data/Hora;Cliente;Forma Pagamento;Valor Bruto;Desconto;Acrescimo;Frete;Valor Final;Valor Pago;Quitado;Status',
    );
    final vendasOrdenadas = List<PedidoLoja>.from(vendasConcluidas)
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
    for (final v in vendasOrdenadas) {
      final formaTexto = v.pagamentosExtras.length > 1
          ? v.pagamentosExtras
              .map((p) => '${p.forma} (${_num(p.valor)})')
              .join(' + ')
          : v.formaPagamento;
      final bruto = DinheiroUtils.arredondarCentavos(
        v.valor + v.desconto,
      );
      buf.writeln([
        '#${v.numero}',
        _dataHora(v.dataHora),
        _escapar(v.clienteNome),
        _escapar(formaTexto),
        _num(bruto),
        _num(v.desconto),
        _num(v.acrescimo),
        _num(v.frete),
        _num(v.valor),
        _num(v.valorPagoEfetivo),
        v.quitado ? 'Sim' : 'Nao',
        v.status.name,
      ].join(';'));
    }
    buf.writeln('');

    if (gastos.isNotEmpty || pagamentos.isNotEmpty) {
      buf.writeln('DESPESAS E PAGAMENTOS DO PERIODO');
      buf.writeln('Tipo;Data/Hora;Descricao/Beneficiario;Forma;Pago;Valor (R\$)');
      for (final g in gastos) {
        buf.writeln([
          'Gasto',
          _dataHora(g.dataHora),
          _escapar(g.descricao),
          _escapar(g.formaPagamento),
          g.pago ? 'Sim' : 'Nao',
          _num(g.valor),
        ].join(';'));
      }
      for (final p in pagamentos) {
        buf.writeln([
          'Equipe',
          _dataHora(p.dataHora),
          _escapar('${p.nome}${p.descricao.isNotEmpty ? " - ${p.descricao}" : ""}'),
          _escapar(p.formaPagamento),
          p.pago ? 'Sim' : 'Nao',
          _num(p.valor),
        ].join(';'));
      }
    }

    return buf.toString();
  }

  /// Abre o seletor de destino e grava o arquivo `.csv` formatado.
  static Future<String?> salvarCsvComDialogo({
    required Loja loja,
    required String periodo,
    required List<PedidoLoja> vendasConcluidas,
    required List<PedidoLoja> pedidosComFiado,
    required DateTime? desde,
    required DateTime? ate,
    required List<PagamentoFuncionario> pagamentos,
    required List<GastoDiario> gastos,
    required double saidaEstoque,
  }) async {
    final slugLoja = loja.nome
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final nomeSugerido =
        'financeiro_${slugLoja.isEmpty ? "loja" : slugLoja}.csv';
    final destino = await getSaveLocation(
      suggestedName: nomeSugerido,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'CSV (Planilha)', extensions: ['csv']),
      ],
    );
    if (destino == null) return null;

    final conteudo = gerarConteudoCsv(
      loja: loja,
      periodo: periodo,
      vendasConcluidas: vendasConcluidas,
      pedidosComFiado: pedidosComFiado,
      desde: desde,
      ate: ate,
      pagamentos: pagamentos,
      gastos: gastos,
      saidaEstoque: saidaEstoque,
    );
    final arquivo = File(destino.path);
    await arquivo.writeAsString(conteudo);
    return destino.path;
  }
}
