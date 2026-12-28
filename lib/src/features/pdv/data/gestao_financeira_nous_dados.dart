/// Dados oficiais da página "Apoio e Autonomia" (`www.nousstudios.com.br/apoio.html`)
/// exibidos na tela de Gestão Financeira do Nous.
class EtapaOnlineNous {
  final String numero;
  final String titulo;
  final String descricao;
  final String custo;

  const EtapaOnlineNous({
    required this.numero,
    required this.titulo,
    required this.descricao,
    required this.custo,
  });
}

class CustoImediatoNous {
  final String descricao;
  final String valor;

  const CustoImediatoNous({
    required this.descricao,
    required this.valor,
  });
}

class OpcaoHardwareNous {
  final String nome;
  final String precoEstimado;

  const OpcaoHardwareNous({
    required this.nome,
    required this.precoEstimado,
  });
}

class PecaHardwareNous {
  final String titulo;
  final String finalidade;
  final String imagemAsset;
  final List<OpcaoHardwareNous> opcoes;

  const PecaHardwareNous({
    required this.titulo,
    required this.finalidade,
    required this.imagemAsset,
    required this.opcoes,
  });
}

abstract final class GestaoFinanceiraNousDados {
  static const String chavePixOficial = 'nousstudios72@gmail.com';
  static const String titularPix = 'Leonardo Tadeu Dalosa';
  static const String urlApoiaSe = 'https://apoia.se/nous72';
  static const String emailDoacao = 'mailto:nousstudios72@gmail.com';

  static const String kickerHero = 'Autonomia Material';
  static const String tituloHero = 'Apoio e Autonomia';
  static const String leadHero =
      'Sem investidores corporativos nem submissão ao capital. Seguindo nossa '
      'Transparência Radical, explicamos em português simples exatamente o que '
      'precisa ser pago primeiro para o Nous sair do papel e ficar online com '
      'segurança.';

  static const String notaDominioPago =
      'O domínio oficial nousstudios.com.br já está pago e garantido por 10 anos.';

  static const List<EtapaOnlineNous> etapasOnline = [
    EtapaOnlineNous(
      numero: '01',
      titulo: 'Deixar o app perfeito sem internet',
      descricao:
          'Hoje o Nous já funciona sem pagar servidor nenhum, usando o Wi-Fi '
          'local e túneis gratuitos da Cloudflare. Antes de gastar dinheiro em '
          'nuvem, vamos testar cada botão e garantir confiança total.',
      custo: 'Custo agora: R\$ 0 extra',
    ),
    EtapaOnlineNous(
      numero: '02',
      titulo: 'Mostrar tudo funcionando em vídeo',
      descricao:
          'Publicar vídeos curtos ensinando na prática como usar o PDV, o '
          'chat, o mapa e a Ágora. Isso traz pessoas reais e levanta a renda '
          'necessária para pagar os próximos passos.',
      custo: 'Base para financiar o servidor',
    ),
    EtapaOnlineNous(
      numero: '03',
      titulo: 'Ligar o primeiro Servidor Mãe',
      descricao:
          'É apenas um computador alugado que fica ligado 24 horas por dia com '
          'cópias de segurança diárias. É ele que permite buscar lojas de '
          'longe, sincronizar entre celulares e fazer compras online.',
      custo: '~ R\$ 40 a R\$ 120 / mês',
    ),
    EtapaOnlineNous(
      numero: '04',
      titulo: 'Ativar Pix e Carteira de verdade',
      descricao:
          'Conectamos o Servidor Mãe a uma empresa bancária já autorizada pelo '
          'Banco Central. Assim o usuário pode ter saldo, Pix e pagar lojas '
          'com segurança legal e sem fraude.',
      custo: '~ R\$ 250 a R\$ 700 / mês',
    ),
    EtapaOnlineNous(
      numero: '05',
      titulo: 'Cibersegurança e equipe experiente',
      descricao:
          'Contratar especialistas em segurança digital para auditar cada '
          'centavo e programadores experientes para sustentar o Nous e os '
          'jogos da Nous Studios para o Brasil inteiro.',
      custo: 'Meta coletiva final',
    ),
  ];

  static const List<CustoImediatoNous> custosImediatos = [
    CustoImediatoNous(
      descricao: 'Agentes de IA e ferramentas de programação',
      valor: 'R\$ 1.100,00 / ano',
    ),
    CustoImediatoNous(
      descricao: 'Internet dedicada do estúdio',
      valor: 'R\$ 280,00 / mês',
    ),
    CustoImediatoNous(
      descricao: 'Registro oficial INPI (Marca + Software)',
      valor: 'R\$ 440 + R\$ 185',
    ),
  ];

  static const List<PecaHardwareNous> pecasHardware = [
    PecaHardwareNous(
      titulo: 'CPU Multi-Core',
      finalidade:
          'O cérebro da máquina: compila o Nous e mundos pesados de Arkhein em alta velocidade.',
      imagemAsset: 'assets/hardware/cpu.jpg',
      opcoes: [
        OpcaoHardwareNous(nome: 'AMD Ryzen 9 9950X', precoEstimado: '~ R\$ 4.300'),
        OpcaoHardwareNous(nome: 'Intel Core Ultra 9 285K', precoEstimado: '~ R\$ 4.600'),
      ],
    ),
    PecaHardwareNous(
      titulo: 'Placa-Mãe High-End',
      finalidade:
          'Liga todas as peças com energia estável, portas ultrarrápidas e suporte a expansão futura.',
      imagemAsset: 'assets/hardware/motherboard.jpg',
      opcoes: [
        OpcaoHardwareNous(
          nome: 'ASUS ROG Crosshair X870E Hero',
          precoEstimado: '~ R\$ 5.200',
        ),
        OpcaoHardwareNous(
          nome: 'ASUS ProArt X870E-Creator',
          precoEstimado: '~ R\$ 4.800',
        ),
      ],
    ),
    PecaHardwareNous(
      titulo: '128 GB RAM DDR5',
      finalidade:
          'Memória de nível AAA para Unreal Engine, mapas gigantes de Arkhein, IA local e emuladores.',
      imagemAsset: 'assets/hardware/ram.jpg',
      opcoes: [
        OpcaoHardwareNous(
          nome: 'G.Skill Trident Z5 Neo 128GB',
          precoEstimado: '~ R\$ 6.400',
        ),
        OpcaoHardwareNous(
          nome: 'Corsair Vengeance 128GB DDR5',
          precoEstimado: '~ R\$ 5.800',
        ),
      ],
    ),
    PecaHardwareNous(
      titulo: 'Placa de Vídeo (GPU)',
      finalidade:
          'Força máxima para renderização 3D, IA local e construção do maior jogo já feito: Arkhein.',
      imagemAsset: 'assets/hardware/gpu.jpg',
      opcoes: [
        OpcaoHardwareNous(nome: 'NVIDIA RTX 5090 32GB', precoEstimado: '~ R\$ 18.500'),
        OpcaoHardwareNous(nome: 'NVIDIA RTX 4090 24GB', precoEstimado: '~ R\$ 13.500'),
      ],
    ),
    PecaHardwareNous(
      titulo: 'SSD NVMe 4 TB',
      finalidade:
          'Espaço veloz para código-fonte, texturas 4K de jogos, builds e backups seguros.',
      imagemAsset: 'assets/hardware/ssd.jpg',
      opcoes: [
        OpcaoHardwareNous(nome: 'Samsung 990 Pro 4TB', precoEstimado: '~ R\$ 2.900'),
        OpcaoHardwareNous(nome: 'WD Black SN850X 4TB', precoEstimado: '~ R\$ 2.600'),
      ],
    ),
    PecaHardwareNous(
      titulo: 'Fonte de Energia (PSU)',
      finalidade:
          'Eficiência 80+ Platinum para alimentar GPU e CPU no máximo com segurança total.',
      imagemAsset: 'assets/hardware/psu.jpg',
      opcoes: [
        OpcaoHardwareNous(nome: 'Seasonic Prime TX-1300', precoEstimado: '~ R\$ 2.900'),
        OpcaoHardwareNous(nome: 'Corsair AX1600i 1600W', precoEstimado: '~ R\$ 3.100'),
      ],
    ),
    PecaHardwareNous(
      titulo: 'Water Cooler (360/420mm)',
      finalidade:
          'Mantém o processador frio e silencioso em horas seguidas de compilação e renderização.',
      imagemAsset: 'assets/hardware/cooler.jpg',
      opcoes: [
        OpcaoHardwareNous(
          nome: 'Arctic Liquid Freezer III 420',
          precoEstimado: '~ R\$ 950',
        ),
        OpcaoHardwareNous(
          nome: 'NZXT Kraken Elite 360',
          precoEstimado: '~ R\$ 1.850',
        ),
      ],
    ),
    PecaHardwareNous(
      titulo: 'Gabinete Full-Tower',
      finalidade:
          'Espaço amplo e fluxo de ar máximo para acomodar radiador grande e placas topo de linha.',
      imagemAsset: 'assets/hardware/case.jpg',
      opcoes: [
        OpcaoHardwareNous(
          nome: 'Lian Li O11 Dynamic EVO XL',
          precoEstimado: '~ R\$ 1.850',
        ),
        OpcaoHardwareNous(
          nome: 'Fractal Design Meshify 2 XL',
          precoEstimado: '~ R\$ 1.650',
        ),
      ],
    ),
    PecaHardwareNous(
      titulo: '3 Monitores 27" IPS',
      finalidade:
          'Para programar, testar o celular e editar cenas de Arkhein lado a lado com conforto.',
      imagemAsset: 'assets/hardware/monitor.jpg',
      opcoes: [
        OpcaoHardwareNous(
          nome: 'LG UltraGear 27" IPS',
          precoEstimado: '~ R\$ 950 / un.',
        ),
        OpcaoHardwareNous(
          nome: 'Dell P2725H 27" IPS',
          precoEstimado: '~ R\$ 1.250 / un.',
        ),
      ],
    ),
  ];
}
