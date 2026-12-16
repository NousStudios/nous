import 'dart:io';

/// Utilitário compartilhado para filtrar interfaces virtuais, VPNs e redes móveis,
/// priorizando interfaces físicas de LAN (Wi-Fi / Ethernet) e faixas RFC 1918 válidas.
class RedeInterfacesHelper {
  RedeInterfacesHelper._();

  static const List<String> _termosInterfacesIgnoradas = [
    'virtual',
    'wsl',
    'docker',
    'vethernet',
    'hyper-v',
    'vmware',
    'vbox',
    'tun',
    'tap',
    'ppp',
    'vpn',
    'wireguard',
    'wg',
    'tailscale',
    'zerotier',
    'utun',
    'openvpn',
    'hamachi',
    'radmin',
    'cisco',
    'fortinet',
    'npcap',
    'bridge',
    'rmnet',
    'ccmni',
  ];

  /// Retorna `true` se o nome da interface sugere adaptador virtual, VPN ou dados móveis.
  static bool ehInterfaceIgnorada(String nomeInterface) {
    final nome = nomeInterface.toLowerCase();
    return _termosInterfacesIgnoradas.any((t) => nome.contains(t));
  }

  /// Retorna `true` se o nome sugere interface física de rede local (Wi-Fi ou Ethernet).
  static bool ehInterfaceLanPreferencial(String nomeInterface) {
    final nome = nomeInterface.toLowerCase();
    return nome.contains('wi-fi') ||
        nome.contains('wifi') ||
        nome.contains('wlan') ||
        nome.contains('ethernet') ||
        nome.contains('eth') ||
        nome.contains('en0') ||
        nome.contains('en1');
  }

  /// Valida se um IPv4 pertence estritamente às faixas privadas RFC 1918
  /// (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`).
  static bool ehIpv4PrivadoRfc1918(String ip) {
    final partes = ip.split('.');
    if (partes.length != 4) return false;
    final a = int.tryParse(partes[0]);
    final b = int.tryParse(partes[1]);
    final c = int.tryParse(partes[2]);
    final d = int.tryParse(partes[3]);
    if (a == null || b == null || c == null || d == null) return false;
    if (a < 0 || a > 255 || b < 0 || b > 255 || c < 0 || c > 255 || d < 0 || d > 255) {
      return false;
    }
    if (a == 10) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    if (a == 192 && b == 168) return true;
    return false;
  }

  /// Seleciona o melhor IPv4 local da máquina priorizando:
  /// 1) Interface LAN física (`Wi-Fi`/`Ethernet`) com `192.168.x.x`
  /// 2) Interface LAN física com qualquer IP RFC 1918
  /// 3) Interface não ignorada com `192.168.x.x` ou RFC 1918
  /// 4) Fallback não-loopback em interface não ignorada
  static String? selecionarMelhorIpLocal(List<NetworkInterface> interfaces) {
    final candidatasValidas = interfaces
        .where((i) => !ehInterfaceIgnorada(i.name))
        .toList();

    for (final preferencial in [true, false]) {
      for (final iface in candidatasValidas) {
        if (preferencial && !ehInterfaceLanPreferencial(iface.name)) continue;
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && addr.address.startsWith('192.168.') && ehIpv4PrivadoRfc1918(addr.address)) {
            return addr.address;
          }
        }
      }
      for (final iface in candidatasValidas) {
        if (preferencial && !ehInterfaceLanPreferencial(iface.name)) continue;
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && ehIpv4PrivadoRfc1918(addr.address)) {
            return addr.address;
          }
        }
      }
    }

    for (final iface in candidatasValidas) {
      for (final addr in iface.addresses) {
        if (!addr.isLoopback) return addr.address;
      }
    }

    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        if (!addr.isLoopback) return addr.address;
      }
    }
    return null;
  }
}
