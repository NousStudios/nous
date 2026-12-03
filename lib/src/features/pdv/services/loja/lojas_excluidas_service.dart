import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';

/// Registro tombstone de loja excluída permanentemente no Nous,
/// impedindo que sincronizações antigas ou backups restaurem a loja.
class LojaExcluidaNous {
  final String lojaId;
  final String cpfDono;
  final String nome;
  final String excluidoEm;

  const LojaExcluidaNous({
    required this.lojaId,
    this.cpfDono = '',
    this.nome = '',
    required this.excluidoEm,
  });

  factory LojaExcluidaNous.fromMap(Map<String, dynamic> map) {
    return LojaExcluidaNous(
      lojaId: map['loja_id']?.toString() ?? map['lojaId']?.toString() ?? '',
      cpfDono: map['cpf_dono']?.toString() ?? map['cpfDono']?.toString() ?? '',
      nome: map['nome']?.toString() ?? '',
      excluidoEm:
          map['excluido_em']?.toString() ?? map['excluidoEm']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'lojaId': lojaId,
        'cpfDono': cpfDono,
        'nome': nome,
        'excluidoEm': excluidoEm,
      };
}

/// Serviço soberano de tombstones de lojas excluídas.
class LojasExcluidasService {
  LojasExcluidasService._();

  static Database? _ultimaInstanciaDb;

  static Future<void> garantirTabela(Database db) async {
    if (identical(_ultimaInstanciaDb, db)) return;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS lojas_excluidas_nous (
        loja_id TEXT PRIMARY KEY,
        cpf_dono TEXT NOT NULL DEFAULT '',
        nome TEXT NOT NULL DEFAULT '',
        excluido_em TEXT NOT NULL
      );
    ''');
    _ultimaInstanciaDb = db;
  }

  static Future<LojaExcluidaNous?> registrarExclusao({
    required String lojaId,
    String cpfDono = '',
    String nome = '',
    String? excluidoEm,
  }) async {
    final idLimpo = lojaId.trim();
    if (idLimpo.isEmpty) return null;

    final registro = LojaExcluidaNous(
      lojaId: idLimpo,
      cpfDono: CpfValidator.onlyDigits(cpfDono),
      nome: nome,
      excluidoEm: (excluidoEm != null && excluidoEm.isNotEmpty)
          ? excluidoEm
          : DateTime.now().toIso8601String(),
    );
    await salvarRegistro(registro);
    return registro;
  }

  static Future<void> salvarRegistro(LojaExcluidaNous registro) async {
    final idLimpo = registro.lojaId.trim();
    if (idLimpo.isEmpty) return;

    final db = await BancoDadosService.db;
    await garantirTabela(db);
    await db.insert(
      'lojas_excluidas_nous',
      {
        'loja_id': idLimpo,
        'cpf_dono': CpfValidator.onlyDigits(registro.cpfDono),
        'nome': registro.nome,
        'excluido_em': registro.excluidoEm.isNotEmpty
            ? registro.excluidoEm
            : DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> registrarLote(List<LojaExcluidaNous> registros) async {
    if (registros.isEmpty) return;
    final db = await BancoDadosService.db;
    await garantirTabela(db);
    await db.transaction((txn) async {
      for (final registro in registros) {
        final idLimpo = registro.lojaId.trim();
        if (idLimpo.isEmpty) continue;
        await txn.insert(
          'lojas_excluidas_nous',
          {
            'loja_id': idLimpo,
            'cpf_dono': CpfValidator.onlyDigits(registro.cpfDono),
            'nome': registro.nome,
            'excluido_em': registro.excluidoEm.isNotEmpty
                ? registro.excluidoEm
                : DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  static Future<List<LojaExcluidaNous>> carregarTodas() async {
    final db = await BancoDadosService.db;
    await garantirTabela(db);
    final rows = await db.query(
      'lojas_excluidas_nous',
      orderBy: 'excluido_em DESC',
    );
    return rows.map(LojaExcluidaNous.fromMap).toList();
  }

  static Future<Set<String>> carregarIds() async {
    final db = await BancoDadosService.db;
    await garantirTabela(db);
    final rows = await db.query(
      'lojas_excluidas_nous',
      columns: ['loja_id'],
    );
    return rows
        .map((r) => r['loja_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  static Future<bool> estaExcluida(String lojaId) async {
    final idLimpo = lojaId.trim();
    if (idLimpo.isEmpty) return false;
    final db = await BancoDadosService.db;
    if (!db.isOpen) return false;
    await garantirTabela(db);
    final rows = await db.query(
      'lojas_excluidas_nous',
      columns: ['loja_id'],
      where: 'loja_id = ?',
      whereArgs: [idLimpo],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  static Future<void> removerPorId(String lojaId) async {
    final idLimpo = lojaId.trim();
    if (idLimpo.isEmpty) return;
    final db = await BancoDadosService.db;
    await garantirTabela(db);
    await db.delete(
      'lojas_excluidas_nous',
      where: 'loja_id = ?',
      whereArgs: [idLimpo],
    );
  }
}
