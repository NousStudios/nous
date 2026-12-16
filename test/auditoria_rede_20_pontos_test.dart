import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_financeiro_e_estoque.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/rede_interfaces_helper.dart';

void main() {
  group('Auditoria Rede 20 Pontos', () {
    test('RedeInterfacesHelper valida estritamente RFC 1918 e filtra VPNs', () {
      expect(RedeInterfacesHelper.ehIpv4PrivadoRfc1918('192.168.1.2'), isTrue);
      expect(RedeInterfacesHelper.ehIpv4PrivadoRfc1918('10.0.0.5'), isTrue);
      expect(RedeInterfacesHelper.ehIpv4PrivadoRfc1918('172.16.0.1'), isTrue);
      expect(RedeInterfacesHelper.ehIpv4PrivadoRfc1918('172.31.255.254'), isTrue);

      expect(RedeInterfacesHelper.ehIpv4PrivadoRfc1918('172.0.0.1'), isFalse);
      expect(RedeInterfacesHelper.ehIpv4PrivadoRfc1918('172.15.1.1'), isFalse);
      expect(RedeInterfacesHelper.ehIpv4PrivadoRfc1918('172.32.0.1'), isFalse);
      expect(RedeInterfacesHelper.ehIpv4PrivadoRfc1918('8.8.8.8'), isFalse);

      expect(RedeInterfacesHelper.ehInterfaceIgnorada('wg0'), isTrue);
      expect(RedeInterfacesHelper.ehInterfaceIgnorada('Tailscale'), isTrue);
      expect(RedeInterfacesHelper.ehInterfaceIgnorada('vEthernet (WSL)'), isTrue);
      expect(RedeInterfacesHelper.ehInterfaceIgnorada('Wi-Fi'), isFalse);
      expect(RedeInterfacesHelper.ehInterfaceIgnorada('Ethernet'), isFalse);
    });

    test('ConsolidadorFinanceiroEEstoque nao regride atualizadaEm na quitacao', () {
      final t1 = DateTime.utc(2026, 12, 16, 10, 0);
      final t2 = DateTime.utc(2026, 12, 16, 12, 0);

      final antigoQuitado = MovimentoEstoque(
        id: 'mov_1',
        itemId: 'item_1',
        tipo: TipoMovimentoEstoque.entrada,
        quantidade: 5,
        custoUnitario: 10,
        dataHora: t1,
        pago: true,
        formaPagamento: 'Pix',
        atualizadaEm: t1,
      );

      final novoNaoQuitado = MovimentoEstoque(
        id: 'mov_1',
        itemId: 'item_1',
        tipo: TipoMovimentoEstoque.entrada,
        quantidade: 5,
        custoUnitario: 12,
        dataHora: t1,
        pago: false,
        atualizadaEm: t2,
      );

      final mesclado = ConsolidadorFinanceiroEEstoque.mesclarDoisMovimentosEstoque(
        antigoQuitado,
        novoNaoQuitado,
      );

      expect(mesclado.pago, isTrue);
      expect(mesclado.formaPagamento, 'Pix');
      expect(mesclado.custoUnitario, 12);
      expect(mesclado.atualizadaEm, t2);
    });

    test('CriptografiaService.cifrarTextoParaEstrito falha fechado sem chave', () async {
      final res = await CriptografiaService.cifrarTextoParaEstrito(
        texto: 'segredo',
        meuCpf: '11122233344',
        chavePublicaDestinatarioHex: '',
      );
      expect(res, isNull);
    });

    test('UsuarioNous.mesclarCom protege chavePublica contra sobrescrita LWW', () {
      final local = UsuarioNous(
        cpf: '11122233344',
        nome: 'Local',
        dataNascimento: '01/01/1990',
        chavePublica: 'chave_original_hex',
        atualizadoEm: '2026-12-16T10:00:00Z',
      );
      final remotoMaisNovo = UsuarioNous(
        cpf: '11122233344',
        nome: 'Remoto',
        dataNascimento: '01/01/1990',
        chavePublica: 'chave_atacante_hex',
        atualizadoEm: '2026-12-16T12:00:00Z',
      );
      final mesclado = local.mesclarCom(remotoMaisNovo, priorizarOutro: true);
      expect(mesclado.chavePublica, 'chave_original_hex');
    });
  });
}
