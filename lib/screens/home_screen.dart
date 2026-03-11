import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/gemini_service.dart';
import '../services/database_helper.dart';

// ── Constantes ──
const _kDiasSemana = [
  'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo',
];
const _kMeses = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

// ═══════════════════════════════════════════════
//  PANTALLA – Menú Semanal
//  Sistema de semanas: navega entre semanas,
//  genera menús para la actual o futuras, y
//  consulta las pasadas en modo solo lectura.
//  La lista de la compra solo cuenta recetas
//  de la semana actual y futuras.
// ═══════════════════════════════════════════════

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final GeminiService _gemini = GeminiService();
  final DatabaseHelper _db = DatabaseHelper.instance;

  late Future<List<Map<String, dynamic>>> _recetasFuture;
  bool _generando = false;
  DateTime? _ultimaPeticion;

  // Configuración cacheada
  Map<String, dynamic> _config = {};

  // Historial de acciones del usuario (nombre_receta → última acción)
  Map<String, String> _acciones = {};

  // ── Semana seleccionada ──
  late DateTime _semanaSeleccionada; // Lunes de la semana visible

  DateTime get _semanaActual => DatabaseHelper.lunesDeSemana(DateTime.now());

  bool get _esSemanaPasada => _semanaSeleccionada.isBefore(_semanaActual);

  bool get _esSemanaActual {
    final a = _semanaActual;
    return _semanaSeleccionada.year == a.year &&
        _semanaSeleccionada.month == a.month &&
        _semanaSeleccionada.day == a.day;
  }

  String get _semanaStr => DatabaseHelper.formatFecha(_semanaSeleccionada);

  String get _tituloSemana {
    if (_esSemanaActual) return 'Esta semana';
    final diff = _semanaSeleccionada.difference(_semanaActual).inDays;
    if (diff < 0) {
      final n = ((-diff) / 7).ceil();
      return n == 1 ? 'Semana pasada' : 'Hace $n semanas';
    } else {
      final n = (diff / 7).ceil();
      return n == 1 ? 'Próxima semana' : 'En $n semanas';
    }
  }

  // ─────────────────────────────────────────────
  //  Ciclo de vida
  // ─────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _semanaSeleccionada = DatabaseHelper.lunesDeSemana(DateTime.now());
    _recetasFuture = _db.obtenerRecetasPorSemana(_semanaStr);
    _cargarConfig();
    _cargarAcciones();
  }

  Future<void> _cargarConfig() async {
    final config = await _db.obtenerConfiguracion();
    if (mounted) setState(() => _config = config);
  }

  Future<void> _cargarAcciones() async {
    final historial = await _db.obtenerHistorial();
    final Map<String, String> mapa = {};
    for (final h in historial) {
      final nombre = h['nombre_receta'] as String;
      if (!mapa.containsKey(nombre)) {
        mapa[nombre] = h['accion'] as String;
      }
    }
    if (mounted) setState(() => _acciones = mapa);
  }

  void _refrescar() {
    setState(() {
      _recetasFuture = _db.obtenerRecetasPorSemana(_semanaStr);
    });
    _cargarAcciones();
  }

  // ─────────────────────────────────────────────
  //  Navegación por semanas
  // ─────────────────────────────────────────────

  void _irASemanaAnterior() {
    final d = _semanaSeleccionada;
    setState(() {
      _semanaSeleccionada = DateTime(d.year, d.month, d.day - 7);
    });
    _refrescar();
  }

  void _irASemanaSiguiente() {
    final d = _semanaSeleccionada;
    setState(() {
      _semanaSeleccionada = DateTime(d.year, d.month, d.day + 7);
    });
    _refrescar();
  }

  void _irASemanaActual() {
    if (_esSemanaActual) return;
    setState(() {
      _semanaSeleccionada = _semanaActual;
    });
    _refrescar();
  }

  String _rangoSemana() {
    final lunes = _semanaSeleccionada;
    final domingo = DateTime(lunes.year, lunes.month, lunes.day + 6);
    if (lunes.month == domingo.month) {
      return '${lunes.day} – ${domingo.day} ${_kMeses[lunes.month - 1]} ${lunes.year}';
    } else if (lunes.year == domingo.year) {
      return '${lunes.day} ${_kMeses[lunes.month - 1]} – ${domingo.day} ${_kMeses[domingo.month - 1]} ${lunes.year}';
    } else {
      return '${lunes.day} ${_kMeses[lunes.month - 1]} ${lunes.year} – ${domingo.day} ${_kMeses[domingo.month - 1]} ${domingo.year}';
    }
  }

  DateTime _fechaParaDia(String dia) {
    final idx = _kDiasSemana.indexOf(dia);
    if (idx < 0) return _semanaSeleccionada;
    return DateTime(
      _semanaSeleccionada.year,
      _semanaSeleccionada.month,
      _semanaSeleccionada.day + idx,
    );
  }

  Future<void> _mostrarSelectorSemanas() async {
    final semanas = await _db.obtenerSemanasConRecetas();
    if (!mounted) return;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => _DialogoSemanas(
        semanas: semanas,
        semanaActual: DatabaseHelper.formatFecha(_semanaActual),
        semanaSeleccionada: _semanaStr,
      ),
    );

    if (result != null) {
      final parts = result.split('-');
      setState(() {
        _semanaSeleccionada = DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
      });
      _refrescar();
    }
  }

  // ─────────────────────────────────────────────
  //  Acciones de recetas
  // ─────────────────────────────────────────────

  Future<void> _valorarReceta(
    String nombreReceta,
    String accion, {
    String? dia,
    String? tipoComida,
  }) async {
    await _db.registrarAccionReceta(
      nombreReceta: nombreReceta,
      accion: accion,
      dia: dia,
      tipoComida: tipoComida,
    );
    setState(() {
      _acciones[nombreReceta] = accion;
    });
  }

  // ─────────────────────────────────────────────
  //  Generar menú completo para la semana
  // ─────────────────────────────────────────────

  Future<void> _generarMenu() async {
    if (_esSemanaPasada) {
      _mostrarError('No se puede generar menú para una semana pasada.');
      return;
    }

    if (_ultimaPeticion != null &&
        DateTime.now().difference(_ultimaPeticion!) <
            const Duration(seconds: 15)) {
      final restante =
          15 - DateTime.now().difference(_ultimaPeticion!).inSeconds;
      _mostrarError('Espera $restante s antes de volver a generar.');
      return;
    }

    setState(() => _generando = true);
    _ultimaPeticion = DateTime.now();

    try {
      final config = await _db.obtenerConfiguracion();
      final despensa = await _db.obtenerIngredientes();
      final favoritas = await _db.obtenerRecetasFavoritas();
      final evitadas = await _db.obtenerRecetasEvitadas();

      final Map<String, dynamic>? menuJson = await _gemini.fetchMenuFromAI(
        fechaNacimiento: config['fecha_nacimiento'] as String?,
        pesoKg: config['peso_kg'] as double?,
        instruccionesExtra: config['instrucciones_extra'] as String?,
        ingredientesDespensa: despensa.isNotEmpty ? despensa : null,
        recetasFavoritas: favoritas.isNotEmpty ? favoritas : null,
        recetasEvitadas: evitadas.isNotEmpty ? evitadas : null,
      );

      if (menuJson == null) {
        _mostrarError('La IA no devolvió datos. Inténtalo de nuevo.');
        return;
      }

      // Borrar recetas de esta semana
      await _db.borrarRecetasPorSemana(_semanaStr);

      final List<dynamic> diasJson =
          menuJson['menu_semanal'] as List<dynamic>;

      for (final diaJson in diasJson) {
        final String dia = diaJson['dia'] as String;
        final List<dynamic> comidas = diaJson['comidas'] as List<dynamic>;

        for (final comida in comidas) {
          await _db.insertarReceta({
            'semana': _semanaStr,
            'dia': dia,
            'comida': comida['tipo'] as String,
            'json_datos': jsonEncode(comida),
          });
        }
      }

      // Recalcular la lista de la compra (solo semanas actuales y futuras)
      final stats = await _actualizarListaCompra();

      _refrescar();

      if (mounted) {
        final msgDespensa = stats.cubiertosConDespensa > 0
            ? ' (${stats.cubiertosConDespensa} cubiertos con tu despensa)'
            : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '¡Menú generado! ${stats.articulosCompra} ingredientes en la compra$msgDespensa 🛒',
            ),
          ),
        );
      }
    } catch (e) {
      _mostrarError(e.toString());
    } finally {
      if (mounted) setState(() => _generando = false);
    }
  }

  void _mostrarError(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error: $mensaje'),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  Sincronización de la lista de la compra
  // ─────────────────────────────────────────────

  /// Recalcula la lista de la compra a partir de las recetas
  /// de la semana actual y futuras, descontando la despensa
  /// y los artículos ya comprados.
  Future<({int articulosCompra, int cubiertosConDespensa})>
      _actualizarListaCompra() async {
    // Solo recetas de semana actual y futuras
    final recetas = await _db.obtenerRecetasActualesYFuturas();
    final despensa = await _db.obtenerIngredientes();

    // 1. Extraer ingredientes de las recetas
    final Map<String, Map<String, String>> ingredientesAgrupados = {};

    for (final receta in recetas) {
      try {
        final datos = jsonDecode(receta['json_datos'] as String)
            as Map<String, dynamic>;
        final List<dynamic>? ingredientes =
            datos['ingredientes'] as List<dynamic>?;
        if (ingredientes != null) {
          for (final ing in ingredientes) {
            if (ing is Map<String, dynamic>) {
              final nombre =
                  (ing['nombre'] as String? ?? '').toLowerCase().trim();
              final cantidad = ing['cantidad'] as String? ?? '1';
              final unidad = ing['unidad'] as String? ?? 'uds';
              if (nombre.isNotEmpty) {
                final key = '$nombre|$unidad';
                if (ingredientesAgrupados.containsKey(key)) {
                  final existente = ingredientesAgrupados[key]!;
                  final cantExist =
                      double.tryParse(existente['cantidad']!) ?? 0;
                  final cantNueva = double.tryParse(cantidad) ?? 0;
                  final suma = cantExist + cantNueva;
                  existente['cantidad'] = suma == suma.roundToDouble()
                      ? suma.toInt().toString()
                      : suma.toStringAsFixed(1);
                } else {
                  ingredientesAgrupados[key] = {
                    'nombre': nombre,
                    'cantidad': cantidad,
                    'unidad': unidad,
                  };
                }
              }
            }
          }
        }
      } catch (_) {}
    }

    // 2. Mapa de la despensa
    final Map<String, double> despensaMap = {};
    for (final item in despensa) {
      final nombre = (item['nombre'] as String? ?? '').toLowerCase().trim();
      final unidad =
          (item['unidad'] as String? ?? 'uds').toLowerCase().trim();
      final cantidad =
          double.tryParse(item['cantidad']?.toString() ?? '0') ?? 0;
      if (nombre.isNotEmpty) {
        final key = '$nombre|$unidad';
        despensaMap[key] = (despensaMap[key] ?? 0) + cantidad;
      }
    }

    // 3. Guardar artículos ya comprados para no perder progreso
    final comprados = await _db.obtenerArticulosComprados();
    final Map<String, double> compradosMap = {};
    for (final item in comprados) {
      final nombre = (item['nombre'] as String? ?? '').toLowerCase().trim();
      final unidad =
          (item['unidad'] as String? ?? 'uds').toLowerCase().trim();
      final cantidad =
          double.tryParse(item['cantidad']?.toString() ?? '0') ?? 0;
      if (nombre.isNotEmpty) {
        final key = '$nombre|$unidad';
        compradosMap[key] = (compradosMap[key] ?? 0) + cantidad;
      }
    }

    // 4. Eliminar artículos NO comprados (se van a recalcular)
    await _db.borrarArticulosNoComprados();

    // 5. Insertar lo que falta
    int articulosCompra = 0;
    int cubiertosConDespensa = 0;

    for (final ing in ingredientesAgrupados.values) {
      final key = '${ing['nombre']!}|${ing['unidad']!}';
      final necesaria = double.tryParse(ing['cantidad']!) ?? 0;
      final disponibleDespensa = despensaMap[key] ?? 0;
      final yaComprado = compradosMap[key] ?? 0;

      if (disponibleDespensa >= necesaria) {
        cubiertosConDespensa++;
        continue;
      }

      final faltante = necesaria - disponibleDespensa - yaComprado;
      if (disponibleDespensa > 0) cubiertosConDespensa++;
      if (faltante <= 0) continue;

      final cantidadTexto = faltante == faltante.roundToDouble()
          ? faltante.toInt().toString()
          : faltante.toStringAsFixed(1);

      await _db.insertarArticuloCompra({
        'nombre': ing['nombre']!,
        'cantidad': cantidadTexto,
        'unidad': ing['unidad']!,
        'comprado': 0,
      });
      articulosCompra++;
    }

    return (
      articulosCompra: articulosCompra,
      cubiertosConDespensa: cubiertosConDespensa,
    );
  }

  // ─────────────────────────────────────────────
  //  Replanificación inteligente
  // ─────────────────────────────────────────────

  /// Regenera solo un día del menú, manteniendo el resto.
  Future<void> _regenerarDia(String dia) async {
    if (_generando || _esSemanaPasada) return;

    if (_ultimaPeticion != null &&
        DateTime.now().difference(_ultimaPeticion!) <
            const Duration(seconds: 15)) {
      final restante =
          15 - DateTime.now().difference(_ultimaPeticion!).inSeconds;
      _mostrarError('Espera $restante s antes de regenerar.');
      return;
    }

    setState(() => _generando = true);
    _ultimaPeticion = DateTime.now();

    try {
      final config = await _db.obtenerConfiguracion();
      final despensa = await _db.obtenerIngredientes();
      final menuActual = await _db.obtenerRecetasPorSemana(_semanaStr);
      final favoritas = await _db.obtenerRecetasFavoritas();
      final evitadas = await _db.obtenerRecetasEvitadas();

      final Map<String, dynamic>? result = await _gemini.fetchParcialFromAI(
        dia: dia,
        fechaNacimiento: config['fecha_nacimiento'] as String?,
        pesoKg: config['peso_kg'] as double?,
        instruccionesExtra: config['instrucciones_extra'] as String?,
        ingredientesDespensa: despensa.isNotEmpty ? despensa : null,
        menuActual: menuActual,
        recetasFavoritas: favoritas.isNotEmpty ? favoritas : null,
        recetasEvitadas: evitadas.isNotEmpty ? evitadas : null,
      );

      if (result == null) {
        _mostrarError('La IA no devolvió datos.');
        return;
      }

      // Registrar las recetas antiguas como "eliminada"
      final recetasDia =
          await _db.obtenerRecetasPorDiaYSemana(dia, _semanaStr);
      for (final r in recetasDia) {
        try {
          final datos = jsonDecode(r['json_datos'] as String)
              as Map<String, dynamic>;
          final nombre = datos['nombre'] as String? ?? '';
          final tipo = r['comida'] as String? ?? '';
          if (nombre.isNotEmpty) {
            await _db.registrarAccionReceta(
              nombreReceta: nombre,
              accion: 'eliminada',
              dia: dia,
              tipoComida: tipo,
            );
          }
        } catch (_) {}
      }

      await _db.borrarRecetasPorDiaYSemana(dia, _semanaStr);

      final List<dynamic> comidas = result['comidas'] as List<dynamic>;
      for (final comida in comidas) {
        await _db.insertarReceta({
          'semana': _semanaStr,
          'dia': dia,
          'comida': comida['tipo'] as String,
          'json_datos': jsonEncode(comida),
        });
      }

      await _actualizarListaCompra();
      _refrescar();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('$dia regenerado (compra actualizada) ✨')),
        );
      }
    } catch (e) {
      _mostrarError(e.toString());
    } finally {
      if (mounted) setState(() => _generando = false);
    }
  }

  /// Regenera solo una comida (Almuerzo/Cena) de un día concreto.
  Future<void> _regenerarComida(String dia, String tipoComida) async {
    if (_generando || _esSemanaPasada) return;

    if (_ultimaPeticion != null &&
        DateTime.now().difference(_ultimaPeticion!) <
            const Duration(seconds: 15)) {
      final restante =
          15 - DateTime.now().difference(_ultimaPeticion!).inSeconds;
      _mostrarError('Espera $restante s antes de regenerar.');
      return;
    }

    setState(() => _generando = true);
    _ultimaPeticion = DateTime.now();

    try {
      final config = await _db.obtenerConfiguracion();
      final despensa = await _db.obtenerIngredientes();
      final menuActual = await _db.obtenerRecetasPorSemana(_semanaStr);
      final favoritas = await _db.obtenerRecetasFavoritas();
      final evitadas = await _db.obtenerRecetasEvitadas();

      final Map<String, dynamic>? result = await _gemini.fetchParcialFromAI(
        dia: dia,
        tipoComida: tipoComida,
        fechaNacimiento: config['fecha_nacimiento'] as String?,
        pesoKg: config['peso_kg'] as double?,
        instruccionesExtra: config['instrucciones_extra'] as String?,
        ingredientesDespensa: despensa.isNotEmpty ? despensa : null,
        menuActual: menuActual,
        recetasFavoritas: favoritas.isNotEmpty ? favoritas : null,
        recetasEvitadas: evitadas.isNotEmpty ? evitadas : null,
      );

      if (result == null) {
        _mostrarError('La IA no devolvió datos.');
        return;
      }

      // Registrar la receta antigua como "eliminada"
      final recetasAntiguas =
          await _db.obtenerRecetasPorDiaYSemana(dia, _semanaStr);
      for (final r in recetasAntiguas) {
        if ((r['comida'] as String?) == tipoComida) {
          try {
            final datos = jsonDecode(r['json_datos'] as String)
                as Map<String, dynamic>;
            final nombre = datos['nombre'] as String? ?? '';
            if (nombre.isNotEmpty) {
              await _db.registrarAccionReceta(
                nombreReceta: nombre,
                accion: 'eliminada',
                dia: dia,
                tipoComida: tipoComida,
              );
            }
          } catch (_) {}
        }
      }

      await _db.borrarRecetaPorDiaComidaYSemana(
          dia, tipoComida, _semanaStr);

      await _db.insertarReceta({
        'semana': _semanaStr,
        'dia': dia,
        'comida': result['tipo'] as String,
        'json_datos': jsonEncode(result),
      });

      await _actualizarListaCompra();
      _refrescar();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '$tipoComida del $dia regenerado (compra actualizada) ✨'),
          ),
        );
      }
    } catch (e) {
      _mostrarError(e.toString());
    } finally {
      if (mounted) setState(() => _generando = false);
    }
  }

  // ─────────────────────────────────────────────
  //  UI principal
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool readOnly = _esSemanaPasada;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            IconButton(
              onPressed: _irASemanaAnterior,
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Semana anterior',
            ),
            Expanded(
              child: GestureDetector(
                onTap: _esSemanaActual ? null : _irASemanaActual,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _tituloSemana,
                      style:
                          Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                    ),
                    Text(
                      _rangoSemana(),
                      style:
                          Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              onPressed: _irASemanaSiguiente,
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Semana siguiente',
            ),
          ],
        ),
        actions: [
          if (!_esSemanaActual)
            IconButton(
              onPressed: _irASemanaActual,
              icon: const Icon(Icons.today),
              tooltip: 'Ir a semana actual',
            ),
          IconButton(
            onPressed: _mostrarSelectorSemanas,
            icon: const Icon(Icons.calendar_month),
            tooltip: 'Historial de semanas',
          ),
        ],
      ),
      body: Column(
        children: [
          // Banner de semana pasada
          if (readOnly)
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: colors.surfaceContainerHighest,
              child: Row(
                children: [
                  Icon(Icons.lock_outline,
                      size: 16, color: colors.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Semana pasada · Solo lectura',
                      style:
                          Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _generando
                ? const Center(child: CircularProgressIndicator())
                : FutureBuilder<List<Map<String, dynamic>>>(
                    future: _recetasFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(
                            child: CircularProgressIndicator());
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child:
                              Text('Error al cargar: ${snapshot.error}'),
                        );
                      }

                      final recetas = snapshot.data ?? [];

                      if (recetas.isEmpty) {
                        return _EstadoVacio(
                          colors: colors,
                          readOnly: readOnly,
                        );
                      }

                      final diasAgrupados = _agruparPorDia(recetas);

                      return ListView.builder(
                        padding:
                            const EdgeInsets.fromLTRB(16, 12, 16, 88),
                        itemCount: diasAgrupados.length,
                        itemBuilder: (context, index) {
                          final dia =
                              diasAgrupados.keys.elementAt(index);
                          final comidas = diasAgrupados[dia]!;
                          return _DiaSection(
                            dia: dia,
                            comidas: comidas,
                            colors: colors,
                            pesoKg: _config['peso_kg'] as double?,
                            objetivo:
                                _config['objetivo_nutricional']
                                        as String? ??
                                    'mantenimiento',
                            generando: _generando,
                            acciones: _acciones,
                            readOnly: readOnly,
                            semanaLunes: _semanaSeleccionada,
                            onRegenerarDia: () => _regenerarDia(dia),
                            onRegenerarComida: (tipo) =>
                                _regenerarComida(dia, tipo),
                            onValorarReceta: (nombre, accion, tipo) =>
                                _valorarReceta(nombre, accion,
                                    dia: dia, tipoComida: tipo),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: _generando ? null : _generarMenu,
              icon: const Icon(Icons.auto_awesome),
              label: Text(
                _esSemanaActual
                    ? 'Generar Menú ✨'
                    : 'Planificar Semana ✨',
              ),
            ),
    );
  }

  Map<String, List<Map<String, dynamic>>> _agruparPorDia(
    List<Map<String, dynamic>> recetas,
  ) {
    final Map<String, List<Map<String, dynamic>>> agrupado = {};
    for (final r in recetas) {
      final dia = r['dia'] as String;
      agrupado.putIfAbsent(dia, () => []);
      agrupado[dia]!.add(r);
    }
    return agrupado;
  }
}

// ─────────────────────────────────────────────
//  Estado vacío
// ─────────────────────────────────────────────

class _EstadoVacio extends StatelessWidget {
  const _EstadoVacio({required this.colors, required this.readOnly});
  final ColorScheme colors;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              readOnly ? Icons.history : Icons.restaurant_outlined,
              size: 80,
              color: colors.primary.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 24),
            Text(
              readOnly
                  ? 'Sin recetas esta semana'
                  : '¡Planifica esta semana!',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              readOnly
                  ? 'No se generó ningún menú para esta semana.'
                  : 'Pulsa el botón para generar un menú ✨',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Sección de un día (con fecha y badge HOY)
// ─────────────────────────────────────────────

class _DiaSection extends StatelessWidget {
  const _DiaSection({
    required this.dia,
    required this.comidas,
    required this.colors,
    required this.pesoKg,
    required this.objetivo,
    required this.generando,
    required this.acciones,
    required this.readOnly,
    required this.semanaLunes,
    required this.onRegenerarDia,
    required this.onRegenerarComida,
    required this.onValorarReceta,
  });

  final String dia;
  final List<Map<String, dynamic>> comidas;
  final ColorScheme colors;
  final double? pesoKg;
  final String objetivo;
  final bool generando;
  final Map<String, String> acciones;
  final bool readOnly;
  final DateTime semanaLunes;
  final VoidCallback onRegenerarDia;
  final void Function(String tipoComida) onRegenerarComida;
  final void Function(String nombreReceta, String accion, String tipoComida)
      onValorarReceta;

  double? get _kcalObjetivo {
    if (pesoKg == null || pesoKg! <= 0) return null;
    final mult = switch (objetivo) {
      'deficit' => 24.0,
      'volumen' => 36.0,
      _ => 30.0,
    };
    return pesoKg! * mult;
  }

  DateTime get _fechaDia {
    final idx = _kDiasSemana.indexOf(dia);
    if (idx < 0) return semanaLunes;
    return DateTime(
      semanaLunes.year,
      semanaLunes.month,
      semanaLunes.day + idx,
    );
  }

  bool get _esHoy {
    final hoy = DateTime.now();
    final f = _fechaDia;
    return f.year == hoy.year &&
        f.month == hoy.month &&
        f.day == hoy.day;
  }

  @override
  Widget build(BuildContext context) {
    int totalKcal = 0;
    double totalProt = 0, totalGrasa = 0, totalCarbs = 0;

    final datosPorComida = <Map<String, dynamic>>[];
    for (final row in comidas) {
      final datos =
          jsonDecode(row['json_datos'] as String) as Map<String, dynamic>;
      datosPorComida.add(datos);
      final nut = datos['nutricion'] as Map<String, dynamic>?;
      if (nut != null) {
        totalKcal += ((nut['calorias'] as num?)?.toInt() ?? 0);
        totalProt += ((nut['proteinas_g'] as num?)?.toDouble() ?? 0);
        totalGrasa += ((nut['grasas_g'] as num?)?.toDouble() ?? 0);
        totalCarbs +=
            ((nut['carbohidratos_g'] as num?)?.toDouble() ?? 0);
      }
    }

    final bool tieneNutricion = totalKcal > 0;
    final fecha = _fechaDia;
    final fechaTexto = '${fecha.day} ${_kMeses[fecha.month - 1]}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(Icons.calendar_today, size: 20, color: colors.primary),
              const SizedBox(width: 8),
              Text(
                dia,
                style:
                    Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.bold,
                        ),
              ),
              const SizedBox(width: 8),
              Text(
                fechaTexto,
                style:
                    Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
              ),
              if (_esHoy) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'HOY',
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(
                          color: colors.onPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
              const Spacer(),
              if (!readOnly)
                IconButton(
                  onPressed: generando ? null : onRegenerarDia,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Regenerar $dia',
                  style: IconButton.styleFrom(
                    foregroundColor: colors.primary,
                  ),
                ),
            ],
          ),
        ),

        // Resumen nutricional del día
        if (tieneNutricion)
          _ResumenDiarioCard(
            kcal: totalKcal,
            proteinas: totalProt,
            grasas: totalGrasa,
            carbohidratos: totalCarbs,
            kcalObjetivo: _kcalObjetivo,
            colors: colors,
          ),

        ...datosPorComida.map((datos) {
          final nombre = datos['nombre'] as String? ?? '';
          final tipo = datos['tipo'] as String? ?? 'Almuerzo';
          final accionActual = acciones[nombre];
          return _ComidaCard(
            datos: datos,
            colors: colors,
            generando: generando,
            accionActual: accionActual,
            readOnly: readOnly,
            onRegenerarComida: () {
              onRegenerarComida(tipo);
            },
            onValorar: (accion) {
              onValorarReceta(nombre, accion, tipo);
            },
          );
        }),
        const Divider(height: 32),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Tarjeta de una comida
// ─────────────────────────────────────────────

class _ComidaCard extends StatelessWidget {
  const _ComidaCard({
    required this.datos,
    required this.colors,
    required this.generando,
    required this.onRegenerarComida,
    required this.onValorar,
    this.accionActual,
    this.readOnly = false,
  });

  final Map<String, dynamic> datos;
  final ColorScheme colors;
  final bool generando;
  final VoidCallback onRegenerarComida;
  final void Function(String accion) onValorar;
  final String? accionActual;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final String tipo = datos['tipo'] as String? ?? '';
    final String nombre = datos['nombre'] as String? ?? 'Sin nombre';
    final String seguridad =
        datos['seguridad_alimentaria'] as String? ?? '';
    final String alternativa = datos['alternativa'] as String? ?? '';
    final String instrucciones =
        datos['instrucciones'] as String? ?? '';
    final List<dynamic>? ingredientes =
        datos['ingredientes'] as List<dynamic>?;
    final Map<String, dynamic>? nutricion =
        datos['nutricion'] as Map<String, dynamic>?;
    final bool esAlmuerzo = tipo == 'Almuerzo';

    final int kcal = (nutricion?['calorias'] as num?)?.toInt() ?? 0;
    final double prot =
        (nutricion?['proteinas_g'] as num?)?.toDouble() ?? 0;
    final double grasa =
        (nutricion?['grasas_g'] as num?)?.toDouble() ?? 0;
    final double carbs =
        (nutricion?['carbohidratos_g'] as num?)?.toDouble() ?? 0;
    final bool tieneNutricion = kcal > 0;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant, width: 0.5),
      ),
      color: colors.surfaceContainerLow,
      child: Theme(
        data:
            Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: CircleAvatar(
            backgroundColor: colors.primaryContainer,
            child: Icon(
              esAlmuerzo ? Icons.sunny : Icons.nights_stay,
              color: colors.onPrimaryContainer,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Botones de valoración y regeneración (solo si no es readOnly)
              if (!readOnly) ...[
                IconButton(
                  onPressed: () => onValorar(
                      accionActual == 'gustó' ? '' : 'gustó'),
                  icon: Icon(
                    accionActual == 'gustó'
                        ? Icons.thumb_up
                        : Icons.thumb_up_outlined,
                    size: 18,
                  ),
                  tooltip: 'Me gusta',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  style: IconButton.styleFrom(
                    foregroundColor: accionActual == 'gustó'
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),
                ),
                IconButton(
                  onPressed: () => onValorar(
                      accionActual == 'no_gustó' ? '' : 'no_gustó'),
                  icon: Icon(
                    accionActual == 'no_gustó'
                        ? Icons.thumb_down
                        : Icons.thumb_down_outlined,
                    size: 18,
                  ),
                  tooltip: 'No me gusta',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  style: IconButton.styleFrom(
                    foregroundColor: accionActual == 'no_gustó'
                        ? colors.error
                        : colors.onSurfaceVariant,
                  ),
                ),
                IconButton(
                  onPressed: generando ? null : onRegenerarComida,
                  icon: const Icon(Icons.autorenew, size: 20),
                  tooltip: 'Cambiar receta',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  style: IconButton.styleFrom(
                    foregroundColor: colors.primary,
                  ),
                ),
              ],
              const Icon(Icons.expand_more),
            ],
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tipo.toUpperCase(),
                style:
                    Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
              ),
              const SizedBox(height: 4),
              Text(
                nombre,
                style:
                    Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
              ),
              if (tieneNutricion) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _NutricionChip(
                        label: '$kcal kcal', color: colors.primary),
                    _NutricionChip(
                        label: '${prot.toStringAsFixed(0)}g prot',
                        color: colors.tertiary),
                    _NutricionChip(
                        label: '${grasa.toStringAsFixed(0)}g grasa',
                        color: colors.error),
                    _NutricionChip(
                        label: '${carbs.toStringAsFixed(0)}g carbs',
                        color: colors.secondary),
                  ],
                ),
              ],
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Ingredientes con cantidades
                  if (ingredientes != null &&
                      ingredientes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.shopping_basket,
                            size: 16, color: colors.primary),
                        const SizedBox(width: 6),
                        Text(
                          'Ingredientes',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colors.primary,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...ingredientes.map((ing) {
                      if (ing is Map<String, dynamic>) {
                        final n = ing['nombre'] as String? ?? '';
                        final c = ing['cantidad'] as String? ?? '';
                        final u = ing['unidad'] as String? ?? '';
                        return Padding(
                          padding:
                              const EdgeInsets.only(left: 22, bottom: 2),
                          child: Row(
                            children: [
                              Icon(Icons.fiber_manual_record,
                                  size: 6,
                                  color: colors.onSurfaceVariant),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '$c $u de $n',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        );
                      } else {
                        return Padding(
                          padding:
                              const EdgeInsets.only(left: 22, bottom: 2),
                          child: Row(
                            children: [
                              Icon(Icons.fiber_manual_record,
                                  size: 6,
                                  color: colors.onSurfaceVariant),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  ing.toString(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                    }),
                  ],

                  // Instrucciones de cocina
                  if (instrucciones.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(Icons.menu_book,
                            size: 16, color: colors.tertiary),
                        const SizedBox(width: 6),
                        Text(
                          'Cómo cocinarlo',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colors.tertiary,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 22),
                      child: Text(
                        instrucciones.replaceAll('\\n', '\n'),
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(
                              height: 1.5,
                            ),
                      ),
                    ),
                  ],

                  // Seguridad alimentaria
                  if (seguridad.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning,
                            size: 16, color: colors.error),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            seguridad,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: colors.error,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  // Alternativa
                  if (alternativa.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.swap_horiz,
                            size: 16, color: colors.tertiary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            alternativa,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: colors.tertiary,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Chips de nutrición
// ─────────────────────────────────────────────

class _NutricionChip extends StatelessWidget {
  const _NutricionChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Resumen nutricional diario
// ─────────────────────────────────────────────

class _ResumenDiarioCard extends StatelessWidget {
  const _ResumenDiarioCard({
    required this.kcal,
    required this.proteinas,
    required this.grasas,
    required this.carbohidratos,
    required this.kcalObjetivo,
    required this.colors,
  });

  final int kcal;
  final double proteinas;
  final double grasas;
  final double carbohidratos;
  final double? kcalObjetivo;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    final double? objProt =
        kcalObjetivo != null ? (kcalObjetivo! * 0.30 / 4) : null;
    final double? objGrasa =
        kcalObjetivo != null ? (kcalObjetivo! * 0.25 / 9) : null;
    final double? objCarbs =
        kcalObjetivo != null ? (kcalObjetivo! * 0.45 / 4) : null;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: colors.primary.withValues(alpha: 0.3), width: 1),
      ),
      color: colors.primaryContainer.withValues(alpha: 0.25),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.assessment,
                    size: 18, color: colors.primary),
                const SizedBox(width: 6),
                Text(
                  'Resumen del día',
                  style:
                      Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                ),
                const Spacer(),
                Text(
                  '$kcal kcal',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                      ),
                ),
              ],
            ),
            if (kcalObjetivo != null) ...[
              const SizedBox(height: 8),
              _MacroProgressBar(
                label: 'Calorías',
                actual: kcal.toDouble(),
                objetivo: kcalObjetivo!,
                unidad: 'kcal',
                color: colors.primary,
              ),
            ],
            const SizedBox(height: 10),
            _MacroProgressBar(
              label: 'Proteína',
              actual: proteinas,
              objetivo: objProt,
              unidad: 'g',
              color: colors.tertiary,
            ),
            const SizedBox(height: 6),
            _MacroProgressBar(
              label: 'Grasas',
              actual: grasas,
              objetivo: objGrasa,
              unidad: 'g',
              color: colors.error,
            ),
            const SizedBox(height: 6),
            _MacroProgressBar(
              label: 'Carbos',
              actual: carbohidratos,
              objetivo: objCarbs,
              unidad: 'g',
              color: colors.secondary,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Barra de progreso por macro
// ─────────────────────────────────────────────

class _MacroProgressBar extends StatelessWidget {
  const _MacroProgressBar({
    required this.label,
    required this.actual,
    required this.unidad,
    required this.color,
    this.objetivo,
  });

  final String label;
  final double actual;
  final double? objetivo;
  final String unidad;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double progreso = (objetivo != null && objetivo! > 0)
        ? (actual / objetivo!).clamp(0.0, 1.5)
        : 0;
    final bool tieneObjetivo = objetivo != null && objetivo! > 0;
    final bool superado = progreso > 1.0;

    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        Expanded(
          child: tieneObjetivo
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progreso.clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      superado
                          ? Theme.of(context).colorScheme.error
                          : color,
                    ),
                  ),
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: 1.0,
                    minHeight: 8,
                    backgroundColor: color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(
                        color.withValues(alpha: 0.35)),
                  ),
                ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: tieneObjetivo ? 90 : 50,
          child: Text(
            tieneObjetivo
                ? '${actual.toStringAsFixed(0)}/${objetivo!.toStringAsFixed(0)} $unidad'
                : '${actual.toStringAsFixed(0)} $unidad',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: superado
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Diálogo selector de semanas (calendario)
// ─────────────────────────────────────────────

class _DialogoSemanas extends StatelessWidget {
  const _DialogoSemanas({
    required this.semanas,
    required this.semanaActual,
    required this.semanaSeleccionada,
  });

  final List<String> semanas;
  final String semanaActual;
  final String semanaSeleccionada;

  String _formatRango(String semanaStr) {
    final parts = semanaStr.split('-');
    final lunes = DateTime(
        int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
    final domingo =
        DateTime(lunes.year, lunes.month, lunes.day + 6);
    if (lunes.month == domingo.month) {
      return '${lunes.day} – ${domingo.day} ${_kMeses[lunes.month - 1]} ${lunes.year}';
    } else if (lunes.year == domingo.year) {
      return '${lunes.day} ${_kMeses[lunes.month - 1]} – ${domingo.day} ${_kMeses[domingo.month - 1]} ${lunes.year}';
    } else {
      return '${lunes.day} ${_kMeses[lunes.month - 1]} ${lunes.year} – ${domingo.day} ${_kMeses[domingo.month - 1]} ${domingo.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.calendar_month, color: colors.primary),
          const SizedBox(width: 8),
          const Text('Historial de semanas'),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: semanas.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(16),
                child:
                    Text('No hay semanas con recetas guardadas.'),
              )
            : ListView.builder(
                shrinkWrap: true,
                itemCount: semanas.length,
                itemBuilder: (context, index) {
                  final s = semanas[index];
                  final esActual = s == semanaActual;
                  final esSeleccionada = s == semanaSeleccionada;

                  final partsS = s.split('-');
                  final lunesDate = DateTime(
                    int.parse(partsS[0]),
                    int.parse(partsS[1]),
                    int.parse(partsS[2]),
                  );
                  final actuParts = semanaActual.split('-');
                  final actualDate = DateTime(
                    int.parse(actuParts[0]),
                    int.parse(actuParts[1]),
                    int.parse(actuParts[2]),
                  );
                  final esPasada = lunesDate.isBefore(actualDate);
                  final esFutura = lunesDate.isAfter(actualDate);

                  return ListTile(
                    leading: Icon(
                      esActual
                          ? Icons.today
                          : esPasada
                              ? Icons.history
                              : Icons.event,
                      color: esActual
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    title: Text(
                      _formatRango(s),
                      style: esSeleccionada
                          ? const TextStyle(fontWeight: FontWeight.bold)
                          : null,
                    ),
                    subtitle: esActual
                        ? const Text('Semana actual')
                        : esFutura
                            ? const Text('Planificada')
                            : null,
                    selected: esSeleccionada,
                    selectedTileColor:
                        colors.primaryContainer.withValues(alpha: 0.3),
                    trailing: esActual
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Actual',
                              style: TextStyle(
                                color: colors.onPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : esPasada
                            ? Icon(Icons.lock_outline,
                                size: 16,
                                color: colors.onSurfaceVariant)
                            : null,
                    onTap: () => Navigator.of(context).pop(s),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
