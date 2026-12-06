import 'dart:io';

/// Modo operacional de transporte da rede soberana (local-first, particular ou Servidor Mãe).
enum ModoTransporteRede {
  localFirst,
  servidorParticular,
  servidorMae,
}

/// Assinatura desacoplada para roteadores HTTP locais registrados por qualquer módulo
/// (ex.: PDV, Chat, Delivery, e futuros módulos Banco e Autogestão).
typedef RoteadorHttpRedeFn = Future<bool> Function(HttpRequest request);

/// Contrato único de fila Outbox persistida para envio assíncrono resiliente
/// entre dispositivos na LAN, Servidor Particular ou Servidor Mãe.
abstract interface class OutboxFilaContrato<T> {
  Future<void> enfileirar(T evento);
  Future<int> drenarPendentes({String? escopoId});
  Future<void> limparPorEscopo(String escopoId);
}
