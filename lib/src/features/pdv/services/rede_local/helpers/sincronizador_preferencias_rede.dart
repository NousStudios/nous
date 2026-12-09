import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Conecta [PreferenciasSoberanasService] ao barramento de rede local
/// para propagar alterações de preferências (tema, mapa, privacidade, abas)
/// em tempo real para outros dispositivos do mesmo usuário.
class SincronizadorPreferenciasRede {
  SincronizadorPreferenciasRede._();

  static bool _registrado = false;

  static void garantirRegistrado() {
    if (_registrado) return;
    _registrado = true;
    PreferenciasSoberanasService.aoSalvarSincronizavel = (
      String chave,
      String valor,
      String atualizadoEm,
    ) {
      final cpfExtrato = _extrairCpfDeChave(chave);
      if (cpfExtrato.isEmpty) return;
      final payload = <String, dynamic>{
        'tipo': 'preferencias_cpf_sync',
        'cpf': cpfExtrato,
        'itens': [
          {
            'chave': chave,
            'valor': valor,
            'atualizado_em': atualizadoEm,
          },
        ],
      };

      final servidor = ServidorRedeLocal();
      if (servidor.ativo) {
        servidor.notificarTodos(payload);
      }
      final cliente = ClienteRedeLocal();
      if (cliente.conectado) {
        cliente.enviarMensagemRaw(payload);
      }
    };
  }

  static String _extrairCpfDeChave(String chave) {
    final match = RegExp(r'(?:^|_)(\d{11})(?:$|_)').firstMatch(chave);
    return match?.group(1) ?? '';
  }
}
