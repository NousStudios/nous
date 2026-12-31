import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

const List<String> kFormasDePagamento = [
  'Pix',
  'Dinheiro',
  'Débito',
  'Crédito',
  'Voucher',
  'Outro',
  'À Prazo',
];

/// Utilitários de formatação e salvamento de arquivos PDF para relatórios do PDV.
class PdfFormatacaoUtil {
  static String valor(double v) =>
      'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  static String numero(int n) => '#${n.toString().padLeft(4, '0')}';

  static String dataHora(DateTime d) {
    String dois(int n) => n.toString().padLeft(2, '0');
    return '${dois(d.day)}/${dois(d.month)}/${d.year} '
        '${dois(d.hour)}:${dois(d.minute)}';
  }

  static String situacao(StatusPedido s) {
    switch (s) {
      case StatusPedido.novo:
        return 'Novo';
      case StatusPedido.aceito:
        return 'Aceito';
      case StatusPedido.concluido:
        return 'Concluído';
      case StatusPedido.cancelado:
        return 'Cancelado';
    }
  }

  static String nomeDoItem(Loja loja, String itemId) {
    for (final i in loja.itensLoja) {
      if (i.id == itemId) {
        return i.nome.isEmpty ? 'Item' : i.nome;
      }
    }
    return 'Item removido';
  }

  static Map<String, double> comprasPorFornecedor(
    List<MovimentoEstoque> movimentos,
  ) {
    final mapa = <String, double>{};
    for (final m in movimentos) {
      if (!m.ehEntrada) continue;
      if (m.custoTotal <= 0) continue;
      final nome =
          m.fornecedorNome.trim().isEmpty ? 'Sem fornecedor' : m.fornecedorNome;
      mapa[nome] = (mapa[nome] ?? 0) + m.custoTotal;
    }
    return mapa;
  }

  static List<MapEntry<String, String>> dadosDoCliente(
    Cliente? cliente,
    List<String> camposSelecionados, {
    double? dividaCliente,
    String enderecoEntrega = '',
  }) {
    final linhas = <MapEntry<String, String>>[];
    if (cliente != null) {
      if (camposSelecionados.contains('cnpj') &&
          cliente.cnpj.trim().isNotEmpty) {
        linhas.add(MapEntry('CNPJ', cliente.cnpj.trim()));
      }
      if (camposSelecionados.contains('telefone') &&
          cliente.todosTelefones.isNotEmpty) {
        linhas.add(MapEntry('Telefone', cliente.todosTelefones.join(' / ')));
      }
      if (camposSelecionados.contains('endereco')) {
        if (enderecoEntrega.trim().isNotEmpty) {
          linhas.add(MapEntry('Endereço', enderecoEntrega.trim()));
        } else {
          final endereco = cliente.endereco.trim();
          final numero = cliente.numero.trim();
          if (endereco.isNotEmpty) {
            linhas.add(MapEntry(
              'Endereço',
              numero.isEmpty ? endereco : '$endereco, $numero',
            ));
          } else if (numero.isNotEmpty) {
            linhas.add(MapEntry('Número', numero));
          }
        }
      }
      if (camposSelecionados.contains('email') &&
          cliente.todosEmails.isNotEmpty) {
        linhas.add(MapEntry('Email', cliente.todosEmails.join(' / ')));
      }
      if (camposSelecionados.contains('redesSociais') &&
          cliente.redesSociais.trim().isNotEmpty) {
        linhas.add(MapEntry('Redes sociais', cliente.redesSociais.trim()));
      }
      if (camposSelecionados.contains('descricao') &&
          cliente.descricao.trim().isNotEmpty) {
        linhas.add(MapEntry('Descrição', cliente.descricao.trim()));
      }
    } else if (camposSelecionados.contains('endereco') &&
        enderecoEntrega.trim().isNotEmpty) {
      linhas.add(MapEntry('Endereço', enderecoEntrega.trim()));
    }
    if (camposSelecionados.contains('divida') &&
        dividaCliente != null &&
        dividaCliente > 0.005) {
      linhas.add(MapEntry('Saldo devedor', valor(dividaCliente)));
    }
    return linhas;
  }

  /// Exibe diálogo para o usuário selecionar onde salvar (Desktop) ou salva no
  /// armazenamento local e abre o compartilhamento nativo (Android/iOS).
  static Future<String?> salvarArquivoPdf({
    required Uint8List bytes,
    required String nomeSugerido,
  }) async {
    final nomeFinal = nomeSugerido.toLowerCase().endsWith('.pdf')
        ? nomeSugerido
        : '$nomeSugerido.pdf';

    if (!Platform.isAndroid && !Platform.isIOS) {
      const grupo = XTypeGroup(label: 'PDF', extensions: ['pdf']);
      final local = await getSaveLocation(
        suggestedName: nomeFinal,
        acceptedTypeGroups: const [grupo],
      );
      if (local == null) return null;

      final arquivo = File(local.path);
      await arquivo.writeAsBytes(bytes, flush: true);
      return local.path;
    }

    final caminhoSalvo = await _salvarPdfMobile(
      bytes: bytes,
      nomeArquivo: nomeFinal,
    );

    try {
      await Printing.sharePdf(bytes: bytes, filename: nomeFinal);
    } catch (_) {}

    return caminhoSalvo;
  }

  static Future<String> _salvarPdfMobile({
    required Uint8List bytes,
    required String nomeArquivo,
  }) async {
    final candidatos = <Directory>[];
    if (Platform.isAndroid) {
      candidatos.add(Directory('/storage/emulated/0/Download/Nous_PDFs'));
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        candidatos.add(Directory('${ext.path}/Nous_PDFs'));
      }
    }
    final docs = await getApplicationDocumentsDirectory();
    candidatos.add(Directory('${docs.path}/Nous_PDFs'));

    for (final pasta in candidatos) {
      try {
        if (!pasta.existsSync()) {
          await pasta.create(recursive: true);
        }
        final arquivo = File('${pasta.path}/$nomeArquivo');
        await arquivo.writeAsBytes(bytes, flush: true);
        return arquivo.path;
      } catch (_) {}
    }

    final temp = await getTemporaryDirectory();
    final arquivoTemp = File('${temp.path}/$nomeArquivo');
    await arquivoTemp.writeAsBytes(bytes, flush: true);
    return arquivoTemp.path;
  }
}
