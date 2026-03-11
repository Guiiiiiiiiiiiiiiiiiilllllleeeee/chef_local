import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

// ═══════════════════════════════════════════════
//  SERVICIO – Base de datos local (SQLite)
//  Singleton que gestiona las tablas:
//    • inventario (despensa del usuario)
//    • recetas (menú semanal guardado)
//    • lista_compra (lista de la compra)
//    • configuracion (datos del usuario)
//    • historial_recetas (historial y aprendizaje)
// ═══════════════════════════════════════════════

class DatabaseHelper {
  // ── Patrón Singleton ──
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  // ─────────────────────────────────────────────
  //  Inicialización y creación de tablas
  // ─────────────────────────────────────────────

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'chef_local.db');

    return await openDatabase(
      path,
      version: 6,
      onCreate: _crearTablas,
      onUpgrade: _migrar,
    );
  }

  Future<void> _crearTablas(Database db, int version) async {
    // Tabla de inventario (despensa) — con unidad y cantidad texto
    await db.execute('''
      CREATE TABLE inventario (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre    TEXT    NOT NULL,
        cantidad  TEXT    NOT NULL DEFAULT '0',
        unidad    TEXT    NOT NULL DEFAULT 'uds'
      )
    ''');

    // Tabla de recetas (menú semanal generado por la IA)
    // semana = fecha del lunes de esa semana ('yyyy-MM-dd')
    await db.execute('''
      CREATE TABLE recetas (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        semana      TEXT    NOT NULL DEFAULT '',
        dia         TEXT    NOT NULL,
        comida      TEXT    NOT NULL,
        json_datos  TEXT    NOT NULL
      )
    ''');

    // Tabla de configuración del usuario (fila única)
    await db.execute('''
      CREATE TABLE configuracion (
        id                  INTEGER PRIMARY KEY CHECK (id = 1),
        fecha_nacimiento    TEXT,
        peso_kg             REAL,
        instrucciones_extra TEXT,
        objetivo_nutricional TEXT NOT NULL DEFAULT 'mantenimiento'
      )
    ''');

    // Tabla de lista de la compra
    await db.execute('''
      CREATE TABLE lista_compra (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre    TEXT    NOT NULL,
        cantidad  TEXT    NOT NULL DEFAULT '1',
        unidad    TEXT    NOT NULL DEFAULT 'uds',
        comprado  INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Tabla de historial de recetas (aprendizaje de preferencias)
    // accion: 'gustó', 'no_gustó', 'eliminada'
    await db.execute('''
      CREATE TABLE historial_recetas (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre_receta   TEXT    NOT NULL,
        dia             TEXT,
        tipo_comida     TEXT,
        accion          TEXT    NOT NULL,
        fecha           TEXT    NOT NULL
      )
    ''');

    await db.insert('configuracion', {
      'id': 1,
      'fecha_nacimiento': null,
      'peso_kg': null,
      'instrucciones_extra': null,
      'objetivo_nutricional': 'mantenimiento',
    });
  }

  Future<void> _migrar(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE configuracion (
          id                  INTEGER PRIMARY KEY CHECK (id = 1),
          fecha_nacimiento    TEXT,
          peso_kg             REAL,
          instrucciones_extra TEXT
        )
      ''');
      await db.insert('configuracion', {
        'id': 1,
        'fecha_nacimiento': null,
        'peso_kg': null,
        'instrucciones_extra': null,
      });
    }
    if (oldVersion < 3) {
      // Añadir tabla de lista de la compra
      await db.execute('''
        CREATE TABLE IF NOT EXISTS lista_compra (
          id        INTEGER PRIMARY KEY AUTOINCREMENT,
          nombre    TEXT    NOT NULL,
          cantidad  TEXT    NOT NULL DEFAULT '1',
          unidad    TEXT    NOT NULL DEFAULT 'uds',
          comprado  INTEGER NOT NULL DEFAULT 0
        )
      ''');
      // Añadir columna unidad a inventario si no existe
      try {
        await db.execute('ALTER TABLE inventario ADD COLUMN unidad TEXT NOT NULL DEFAULT "uds"');
      } catch (_) {
        // La columna ya existe
      }
    }
    if (oldVersion < 4) {
      // Añadir columna objetivo nutricional a configuracion
      try {
        await db.execute(
          "ALTER TABLE configuracion ADD COLUMN objetivo_nutricional TEXT NOT NULL DEFAULT 'mantenimiento'",
        );
      } catch (_) {
        // La columna ya existe
      }
    }
    if (oldVersion < 5) {
      // Tabla de historial de recetas (aprendizaje de preferencias)
      await db.execute('''
        CREATE TABLE IF NOT EXISTS historial_recetas (
          id              INTEGER PRIMARY KEY AUTOINCREMENT,
          nombre_receta   TEXT    NOT NULL,
          dia             TEXT,
          tipo_comida     TEXT,
          accion          TEXT    NOT NULL,
          fecha           TEXT    NOT NULL
        )
      ''');
    }
    if (oldVersion < 6) {
      // Añadir columna semana a recetas
      try {
        await db.execute("ALTER TABLE recetas ADD COLUMN semana TEXT NOT NULL DEFAULT ''");
      } catch (_) {}
      // Asignar recetas existentes a la semana actual
      final now = DateTime.now();
      final lunes = now.subtract(Duration(days: now.weekday - 1));
      final semanaStr = formatFecha(DateTime(lunes.year, lunes.month, lunes.day));
      await db.execute("UPDATE recetas SET semana = ? WHERE semana = ''", [semanaStr]);
    }
  }

  // ─────────────────────────────────────────────
  //  CRUD – Inventario (despensa)
  // ─────────────────────────────────────────────

  Future<int> insertarIngrediente(Map<String, dynamic> ingrediente) async {
    final db = await database;
    return await db.insert(
      'inventario',
      ingrediente,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> obtenerIngredientes() async {
    final db = await database;
    return await db.query('inventario', orderBy: 'nombre ASC');
  }

  Future<int> actualizarIngrediente(int id, {String? cantidad, String? unidad}) async {
    final db = await database;
    final Map<String, dynamic> values = {};
    if (cantidad != null) values['cantidad'] = cantidad;
    if (unidad != null) values['unidad'] = unidad;
    return await db.update('inventario', values, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> eliminarIngrediente(int id) async {
    final db = await database;
    return await db.delete('inventario', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> borrarTodaLaDespensa() async {
    final db = await database;
    return await db.delete('inventario');
  }

  // ─────────────────────────────────────────────
  //  CRUD – Recetas (menú semanal)
  // ─────────────────────────────────────────────

  Future<int> insertarReceta(Map<String, dynamic> receta) async {
    final db = await database;
    return await db.insert(
      'recetas',
      receta,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> obtenerRecetas() async {
    final db = await database;
    return await db.query('recetas', orderBy: 'id ASC');
  }

  Future<int> borrarTodasLasRecetas() async {
    final db = await database;
    return await db.delete('recetas');
  }

  /// Borra las recetas de un día concreto (ej. "Lunes").
  Future<int> borrarRecetasPorDia(String dia) async {
    final db = await database;
    return await db.delete('recetas', where: 'dia = ?', whereArgs: [dia]);
  }

  /// Borra una receta concreta por día y tipo de comida (ej. "Lunes", "Almuerzo").
  Future<int> borrarRecetaPorDiaYComida(String dia, String comida) async {
    final db = await database;
    return await db.delete(
      'recetas',
      where: 'dia = ? AND comida = ?',
      whereArgs: [dia, comida],
    );
  }

  /// Obtiene las recetas de un día concreto.
  Future<List<Map<String, dynamic>>> obtenerRecetasPorDia(String dia) async {
    final db = await database;
    return await db.query('recetas', where: 'dia = ?', whereArgs: [dia], orderBy: 'id ASC');
  }

  // ── Métodos con filtro por semana ──

  /// Obtiene las recetas de una semana concreta.
  Future<List<Map<String, dynamic>>> obtenerRecetasPorSemana(String semana) async {
    final db = await database;
    return await db.query('recetas', where: 'semana = ?', whereArgs: [semana], orderBy: 'id ASC');
  }

  /// Borra todas las recetas de una semana concreta.
  Future<int> borrarRecetasPorSemana(String semana) async {
    final db = await database;
    return await db.delete('recetas', where: 'semana = ?', whereArgs: [semana]);
  }

  /// Devuelve las semanas (lunes) que tienen recetas guardadas, ordenadas DESC.
  Future<List<String>> obtenerSemanasConRecetas() async {
    final db = await database;
    final rows = await db.rawQuery(
      "SELECT DISTINCT semana FROM recetas WHERE semana != '' ORDER BY semana DESC",
    );
    return rows.map((r) => r['semana'] as String).toList();
  }

  /// Obtiene las recetas de un día concreto dentro de una semana.
  Future<List<Map<String, dynamic>>> obtenerRecetasPorDiaYSemana(String dia, String semana) async {
    final db = await database;
    return await db.query('recetas',
        where: 'dia = ? AND semana = ?', whereArgs: [dia, semana], orderBy: 'id ASC');
  }

  /// Borra las recetas de un día concreto dentro de una semana.
  Future<int> borrarRecetasPorDiaYSemana(String dia, String semana) async {
    final db = await database;
    return await db.delete('recetas',
        where: 'dia = ? AND semana = ?', whereArgs: [dia, semana]);
  }

  /// Borra una receta concreta por día, comida y semana.
  Future<int> borrarRecetaPorDiaComidaYSemana(String dia, String comida, String semana) async {
    final db = await database;
    return await db.delete(
      'recetas',
      where: 'dia = ? AND comida = ? AND semana = ?',
      whereArgs: [dia, comida, semana],
    );
  }

  /// Devuelve las recetas de la semana actual y futuras (para la lista de la compra).
  Future<List<Map<String, dynamic>>> obtenerRecetasActualesYFuturas() async {
    final db = await database;
    final semanaActual = formatFecha(lunesDeSemana(DateTime.now()));
    return await db.query('recetas',
        where: 'semana >= ?', whereArgs: [semanaActual], orderBy: 'id ASC');
  }

  // ─────────────────────────────────────────────
  //  CRUD – Lista de la compra
  // ─────────────────────────────────────────────

  /// Inserta un artículo en la lista de la compra.
  Future<int> insertarArticuloCompra(Map<String, dynamic> articulo) async {
    final db = await database;
    return await db.insert('lista_compra', articulo);
  }

  /// Devuelve todos los artículos de la lista de la compra.
  Future<List<Map<String, dynamic>>> obtenerListaCompra() async {
    final db = await database;
    return await db.query('lista_compra', orderBy: 'comprado ASC, nombre ASC');
  }

  /// Marca o desmarca un artículo como comprado (toggle).
  Future<int> toggleComprado(int id, bool comprado) async {
    final db = await database;
    return await db.update(
      'lista_compra',
      {'comprado': comprado ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Elimina un artículo de la lista de la compra.
  Future<int> eliminarArticuloCompra(int id) async {
    final db = await database;
    return await db.delete('lista_compra', where: 'id = ?', whereArgs: [id]);
  }

  /// Finalizar compra: mueve los marcados a la despensa y los elimina
  /// de la lista. Los no marcados permanecen.
  Future<void> finalizarCompra() async {
    final db = await database;
    // Obtener los artículos marcados como comprados
    final comprados = await db.query(
      'lista_compra',
      where: 'comprado = 1',
    );

    for (final item in comprados) {
      // Añadir a la despensa
      await db.insert('inventario', {
        'nombre': item['nombre'],
        'cantidad': item['cantidad'],
        'unidad': item['unidad'],
      });
      // Eliminar de la lista de la compra
      await db.delete('lista_compra', where: 'id = ?', whereArgs: [item['id']]);
    }
  }

  /// Elimina solo los artículos NO comprados de la lista de la compra.
  Future<int> borrarArticulosNoComprados() async {
    final db = await database;
    return await db.delete('lista_compra', where: 'comprado = 0');
  }

  /// Devuelve solo los artículos ya marcados como comprados.
  Future<List<Map<String, dynamic>>> obtenerArticulosComprados() async {
    final db = await database;
    return await db.query('lista_compra', where: 'comprado = 1');
  }

  /// Borra toda la lista de la compra.
  Future<int> borrarTodaLaListaCompra() async {
    final db = await database;
    return await db.delete('lista_compra');
  }

  // ─────────────────────────────────────────────
  //  CRUD – Configuración del usuario
  // ─────────────────────────────────────────────

  Future<Map<String, dynamic>> obtenerConfiguracion() async {
    final db = await database;
    final rows = await db.query('configuracion', where: 'id = 1');
    if (rows.isEmpty) {
      await db.insert('configuracion', {
        'id': 1,
        'fecha_nacimiento': null,
        'peso_kg': null,
        'instrucciones_extra': null,
        'objetivo_nutricional': 'mantenimiento',
      });
      return {
        'fecha_nacimiento': null,
        'peso_kg': null,
        'instrucciones_extra': null,
        'objetivo_nutricional': 'mantenimiento',
      };
    }
    return rows.first;
  }

  Future<int> guardarConfiguracion({
    String? fechaNacimiento,
    double? pesoKg,
    String? instruccionesExtra,
    String objetivoNutricional = 'mantenimiento',
  }) async {
    final db = await database;
    return await db.update(
      'configuracion',
      {
        'fecha_nacimiento': fechaNacimiento,
        'peso_kg': pesoKg,
        'instrucciones_extra': instruccionesExtra,
        'objetivo_nutricional': objetivoNutricional,
      },
      where: 'id = 1',
    );
  }

  // ─────────────────────────────────────────────
  //  CRUD – Historial de recetas (aprendizaje)
  // ─────────────────────────────────────────────

  /// Registra una acción del usuario sobre una receta.
  /// [accion] puede ser: 'gustó', 'no_gustó', 'eliminada'.
  Future<int> registrarAccionReceta({
    required String nombreReceta,
    required String accion,
    String? dia,
    String? tipoComida,
  }) async {
    final db = await database;
    return await db.insert('historial_recetas', {
      'nombre_receta': nombreReceta,
      'dia': dia,
      'tipo_comida': tipoComida,
      'accion': accion,
      'fecha': DateTime.now().toIso8601String(),
    });
  }

  /// Devuelve todo el historial ordenado por fecha descendente.
  Future<List<Map<String, dynamic>>> obtenerHistorial() async {
    final db = await database;
    return await db.query('historial_recetas', orderBy: 'fecha DESC');
  }

  /// Devuelve las recetas que gustaron (para el prompt).
  Future<List<String>> obtenerRecetasFavoritas() async {
    final db = await database;
    final rows = await db.query(
      'historial_recetas',
      where: "accion = 'gustó'",
      orderBy: 'fecha DESC',
    );
    // Devolver nombres únicos
    final Set<String> nombres = {};
    for (final r in rows) {
      nombres.add(r['nombre_receta'] as String);
    }
    return nombres.toList();
  }

  /// Devuelve las recetas que NO gustaron o fueron eliminadas.
  Future<List<String>> obtenerRecetasEvitadas() async {
    final db = await database;
    final rows = await db.query(
      'historial_recetas',
      where: "accion = 'no_gustó' OR accion = 'eliminada'",
      orderBy: 'fecha DESC',
    );
    final Set<String> nombres = {};
    for (final r in rows) {
      nombres.add(r['nombre_receta'] as String);
    }
    return nombres.toList();
  }

  /// Consulta si una receta concreta tiene acción registrada.
  /// Devuelve la última acción ('gustó', 'no_gustó', 'eliminada') o null.
  Future<String?> obtenerAccionReceta(String nombreReceta) async {
    final db = await database;
    final rows = await db.query(
      'historial_recetas',
      where: 'nombre_receta = ?',
      whereArgs: [nombreReceta],
      orderBy: 'fecha DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['accion'] as String?;
  }

  /// Borra todo el historial (por si el usuario quiere reiniciar).
  Future<int> borrarHistorial() async {
    final db = await database;
    return await db.delete('historial_recetas');
  }

  // ─────────────────────────────────────────────
  //  Utilidades de semana
  // ─────────────────────────────────────────────

  /// Devuelve el lunes de la semana que contiene [date].
  static DateTime lunesDeSemana(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  /// Formatea una fecha como 'yyyy-MM-dd'.
  static String formatFecha(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
