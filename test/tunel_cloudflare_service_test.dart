import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/pdv/services/rede_local/tunel_cloudflare_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TunelCloudflareService', () {
    test('extrairUrlTryCloudflare extrai URL valida do log do cloudflared', () {
      const linha =
          '2026-12-16T19:00:00Z INF |  https://marmita-providence-2026.trycloudflare.com  |';
      expect(
        TunelCloudflareService.extrairUrlTryCloudflare(linha),
        'https://marmita-providence-2026.trycloudflare.com',
      );
      expect(
        TunelCloudflareService.extrairUrlTryCloudflare(
          'INF Starting tunnel http://127.0.0.1:8080',
        ),
        isNull,
      );
    });

    test('normalizarDominioFixo garante https e remove barra final', () {
      expect(
        TunelCloudflareService.normalizarDominioFixo('cardapio.loja.com/'),
        'https://cardapio.loja.com',
      );
      expect(
        TunelCloudflareService.normalizarDominioFixo('https://loja.com///'),
        'https://loja.com',
      );
      expect(
        TunelCloudflareService.normalizarDominioFixo(
          'https://providence.nousstudios.com.br/catalogo/',
        ),
        'https://providence.nousstudios.com.br',
      );
      expect(
        TunelCloudflareService.normalizarDominioFixo(
          'https://providence.nousstudios.com.br/cardapio',
        ),
        'https://providence.nousstudios.com.br',
      );
      expect(TunelCloudflareService.normalizarDominioFixo('   '), '');
    });

    test('validarTokenCloudflare rejeita vazio ou espacos', () {
      expect(TunelCloudflareService.validarTokenCloudflare(''), isFalse);
      expect(
        TunelCloudflareService.validarTokenCloudflare('tok en\ninvalido'),
        isFalse,
      );
      expect(
        TunelCloudflareService.validarTokenCloudflare('eyJhIjoiMTIzIn0='),
        isTrue,
      );
      expect(
        TunelCloudflareService.extrairTokenCloudflare(
          'cloudflared.exe service install eyJhIjoiMTIzNDU2Nzg5MDEyMzQ1Njc4OTAxMiJ9',
        ),
        'eyJhIjoiMTIzNDU2Nzg5MDEyMzQ1Njc4OTAxMiJ9',
      );
    });

    test('salvarConfiguracao e carregarConfiguracao isolam por lojaId e limpam dados', () async {
      SharedPreferences.setMockInitialValues({});
      final srv = TunelCloudflareService.instancia;

      await srv.salvarConfiguracao(
        lojaId: 'loja_a',
        token: 'abc123tokenA',
        dominioFixo: 'providence.nousstudios.com.br/cardapio',
      );
      await srv.salvarConfiguracao(
        lojaId: 'loja_b',
        token: 'xyz999tokenB',
        dominioFixo: 'laricas.nousstudios.com.br',
      );

      var cfgA = await srv.carregarConfiguracao(lojaId: 'loja_a');
      final cfgB = await srv.carregarConfiguracao(lojaId: 'loja_b');
      expect(cfgA.token, 'abc123tokenA');
      expect(cfgA.dominioFixo, 'https://providence.nousstudios.com.br');
      expect(cfgB.token, 'xyz999tokenB');
      expect(cfgB.dominioFixo, 'https://laricas.nousstudios.com.br');

      await srv.salvarConfiguracao(lojaId: 'loja_a', token: '', dominioFixo: '');
      cfgA = await srv.carregarConfiguracao(lojaId: 'loja_a');
      expect(cfgA.token, '');
      expect(cfgA.dominioFixo, '');
    });
  });
}
