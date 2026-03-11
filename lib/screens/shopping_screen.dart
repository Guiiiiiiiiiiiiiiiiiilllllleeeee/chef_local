import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/database_helper.dart';

// ═══════════════════════════════════════════════
//  PANTALLA – Lista de la Compra (v2)
//  • Agrupación por categorías tipo supermercado
//  • Modo check rápido con casillas grandes
//  • Compartir / copiar al portapapeles
//  • Barra de progreso de compra
// ═══════════════════════════════════════════════

// ─────────────────────────────────────────────
//  Sistema de categorías (orden supermercado)
// ─────────────────────────────────────────────

/// Categorías en orden de pasillo de supermercado.
enum _Cat {
  frutasVerduras,
  carnesAves,
  pescadosMariscos,
  lacteosHuevos,
  panaderiaCereales,
  legumbresConservas,
  especiasCondimentos,
  aceitesSalsas,
  bebidas,
  otros,
}

/// Metadatos visuales por categoría.
class _CatInfo {
  final String nombre;
  final IconData icono;
  final String emoji;
  const _CatInfo(this.nombre, this.icono, this.emoji);
}

const Map<_Cat, _CatInfo> _kCatInfo = {
  _Cat.frutasVerduras:      _CatInfo('Frutas y Verduras', Icons.eco, '🥬'),
  _Cat.carnesAves:          _CatInfo('Carnes y Aves', Icons.lunch_dining, '🥩'),
  _Cat.pescadosMariscos:    _CatInfo('Pescados y Mariscos', Icons.set_meal, '🐟'),
  _Cat.lacteosHuevos:       _CatInfo('Lácteos y Huevos', Icons.egg_alt, '🧀'),
  _Cat.panaderiaCereales:   _CatInfo('Panadería y Cereales', Icons.bakery_dining, '🍞'),
  _Cat.legumbresConservas:  _CatInfo('Legumbres y Conservas', Icons.inventory_2, '🥫'),
  _Cat.especiasCondimentos: _CatInfo('Especias y Condimentos', Icons.spa, '🧂'),
  _Cat.aceitesSalsas:       _CatInfo('Aceites y Salsas', Icons.water_drop, '🫒'),
  _Cat.bebidas:             _CatInfo('Bebidas', Icons.local_drink, '🥤'),
  _Cat.otros:               _CatInfo('Otros', Icons.shopping_cart, '🛒'),
};

/// Palabras clave por categoría para la clasificación automática.
const Map<_Cat, List<String>> _kKeywords = {
  _Cat.frutasVerduras: [
    'tomate cherry', 'tomate','lechuga','cebolla','ajo','pimiento','zanahoria',
    'patata','papa','pepino','calabacín','calabacin','berenjena','espinaca',
    'brócoli','brocoli','coliflor','judía verde','judia verde','apio',
    'puerro','champiñón','champiñones','seta','alcachofa','espárrago',
    'esparrago','remolacha','nabo','repollo','acelga','rúcula','rucula',
    'manzana','plátano','platano','banana','naranja','limón','limon',
    'lima','fresa','frambuesa','arándano','arandano','uva','melón','melon',
    'sandía','sandia','piña','mango','kiwi','pera','melocotón','melocoton',
    'ciruela','cereza','aguacate','calabaza','boniato','maíz','maiz',
    'guisante','haba','endivia','lombarda','perejil','cilantro','albahaca',
    'menta','hierbabuena','cebolleta','cebollino','jengibre','rábano',
    'rabano','verdura','fruta','hortaliza','ensalada','col ',
  ],
  _Cat.carnesAves: [
    'pechuga','contramuslo','muslo de','pollo','ternera','cerdo','cordero',
    'pavo','jamón','jamon','chorizo','salchichón','salchichon','bacon',
    'panceta','lomo','solomillo','carne','filete','costilla','chuleta',
    'hamburguesa','albóndiga','albondiga','salchicha','morcilla','fuet',
    'longaniza','conejo','pato','chistorra','magro','entrecot','bistec',
  ],
  _Cat.pescadosMariscos: [
    'salmón','salmon','atún','atun','merluza','bacalao','sardina',
    'boquerón','boqueron','anchoa','gambas','gamba','langostino',
    'calamar','pulpo','sepia','mejillón','mejillon','almeja','dorada',
    'lubina','rape','lenguado','trucha','caballa','pescado','marisco',
  ],
  _Cat.lacteosHuevos: [
    'leche','yogur','queso','nata','mantequilla','huevo',
    'ricotta','mozzarella','parmesano','mascarpone','requesón','feta',
    'brie','gouda','emmental','cheddar','lácteo','lacteo','cuajada',
    'kéfir','kefir','bechamel','crema de leche',
  ],
  _Cat.panaderiaCereales: [
    'harina','arroz','pasta','espagueti','macarrón','macarron',
    'fideos','tallarín','tallarin','fusilli','penne','lasaña','lasana',
    'cuscús','cuscus','quinoa','avena','cereal','galleta','tostada',
    'masa','hojaldre','levadura','pizza','ñoqui','noqui','panko',
    'maicena','tortita','crepe','pan ','pan,',
  ],
  _Cat.legumbresConservas: [
    'lenteja','garbanzo','alubia','frijol','judión','judion',
    'tomate triturado','tomate frito','tomate natural','conserva',
    'lata de','aceituna','pepinillo','alcaparra','caldo','legumbre',
  ],
  _Cat.especiasCondimentos: [
    'pimienta','pimentón','pimenton','comino','cúrcuma','curcuma',
    'canela','nuez moscada','clavo','azafrán','azafran','curry',
    'orégano','oregano','tomillo','romero','laurel','eneldo',
    'especia','condimento','guindilla','cayena',
  ],
  _Cat.aceitesSalsas: [
    'aceite','vinagre','salsa','kétchup','ketchup','mayonesa','soja',
    'pesto','miel','mermelada','azúcar','azucar','sirope','cacao',
    'chocolate','mostaza',
  ],
  _Cat.bebidas: [
    'zumo','vino','cerveza','refresco','café','cafe',
    'bebida','licor','sidra','tónica','tonica','agua mineral',
  ],
};

/// Orden de comprobación optimizado para que las keywords más
/// específicas (multi-palabra) se evalúen primero.
const List<_Cat> _checkOrder = [
  _Cat.legumbresConservas,   // "tomate frito" antes que "tomate"
  _Cat.lacteosHuevos,        // "crema de leche" antes que "crema"
  _Cat.frutasVerduras,
  _Cat.carnesAves,
  _Cat.pescadosMariscos,
  _Cat.panaderiaCereales,
  _Cat.especiasCondimentos,
  _Cat.aceitesSalsas,
  _Cat.bebidas,
];

/// Clasifica un ingrediente en una categoría por palabras clave.
_Cat _clasificar(String nombre) {
  final n = ' ${nombre.toLowerCase().trim()} ';

  for (final cat in _checkOrder) {
    for (final kw in _kKeywords[cat]!) {
      if (n.contains(kw)) return cat;
    }
  }
  return _Cat.otros;
}

// ═══════════════════════════════════════════════
//  Widget principal
// ═══════════════════════════════════════════════

class CompraScreen extends StatefulWidget {
  const CompraScreen({super.key});

  @override
  State<CompraScreen> createState() => _CompraScreenState();
}

class _CompraScreenState extends State<CompraScreen> {
  final DatabaseHelper _db = DatabaseHelper.instance;
  late Future<List<Map<String, dynamic>>> _listaFuture;
  bool _modoCheck = false;

  @override
  void initState() {
    super.initState();
    _refrescar();
  }

  void _refrescar() {
    setState(() {
      _listaFuture = _db.obtenerListaCompra();
    });
  }

  // ─── Acciones sobre artículos ───

  Future<void> _toggleComprado(int id, bool valor) async {
    await _db.toggleComprado(id, valor);
    _refrescar();
  }

  Future<void> _eliminarArticulo(int id) async {
    await _db.eliminarArticuloCompra(id);
    _refrescar();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Artículo eliminado'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ─── Finalizar compra ───

  Future<void> _finalizarCompra() async {
    final lista = await _db.obtenerListaCompra();
    final comprados = lista.where((e) => e['comprado'] == 1).toList();

    if (comprados.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('No hay artículos marcados como comprados'),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.shopping_bag),
        title: const Text('Finalizar compra'),
        content: Text(
          '${comprados.length} artículo(s) marcados se añadirán a tu despensa.\n'
          'Los no marcados permanecerán en la lista.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finalizar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    await _db.finalizarCompra();
    _refrescar();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('¡${comprados.length} artículo(s) añadidos a la despensa! 🎉'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ─── Vaciar lista ───

  Future<void> _vaciarLista() async {
    final lista = await _db.obtenerListaCompra();
    if (lista.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('La lista ya está vacía'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.delete_sweep, color: Theme.of(ctx).colorScheme.error),
        title: const Text('Vaciar lista'),
        content: Text(
          '¿Estás seguro de que quieres eliminar los ${lista.length} artículo(s) de la lista de la compra?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Vaciar todo'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    await _db.borrarTodaLaListaCompra();
    _refrescar();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lista de la compra vaciada'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ─── Añadir artículo manualmente ───

  Future<void> _mostrarDialogoAnadir() async {
    final nombreCtrl = TextEditingController();
    final cantidadCtrl = TextEditingController(text: '1');
    final unidadCtrl = TextEditingController(text: 'uds');

    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Añadir a la compra'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombreCtrl,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                prefixIcon: Icon(Icons.shopping_basket),
              ),
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: cantidadCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Cantidad',
                      prefixIcon: Icon(Icons.numbers),
                    ),
                    keyboardType: TextInputType.text,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: unidadCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Unidad',
                      prefixIcon: Icon(Icons.straighten),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Añadir'),
          ),
        ],
      ),
    );

    if (resultado == true && nombreCtrl.text.trim().isNotEmpty) {
      await _db.insertarArticuloCompra({
        'nombre': nombreCtrl.text.trim(),
        'cantidad': cantidadCtrl.text.trim().isEmpty ? '1' : cantidadCtrl.text.trim(),
        'unidad': unidadCtrl.text.trim().isEmpty ? 'uds' : unidadCtrl.text.trim(),
        'comprado': 0,
      });
      _refrescar();
    }

    nombreCtrl.dispose();
    cantidadCtrl.dispose();
    unidadCtrl.dispose();
  }

  // ─── Compartir / copiar lista ───

  String _generarTextoLista(List<Map<String, dynamic>> lista) {
    final agrupado = _agruparPorCategoria(lista);

    final sb = StringBuffer();
    sb.writeln('🛒 Lista de la Compra — Chef Local');
    sb.writeln('━' * 32);

    final pendientes = lista.where((e) => e['comprado'] == 0).length;
    final comprados = lista.where((e) => e['comprado'] == 1).length;
    sb.writeln('📊 $pendientes pendientes · $comprados comprados');
    sb.writeln();

    for (final cat in _Cat.values) {
      final items = agrupado[cat];
      if (items == null || items.isEmpty) continue;
      final info = _kCatInfo[cat]!;
      sb.writeln('${info.emoji} ${info.nombre.toUpperCase()}');
      for (final item in items) {
        final check = item['comprado'] == 1 ? '✅' : '⬜';
        final nombre = item['nombre'] as String? ?? '';
        final cantidad = item['cantidad'] as String? ?? '';
        final unidad = item['unidad'] as String? ?? '';
        sb.writeln('  $check $cantidad $unidad — $nombre');
      }
      sb.writeln();
    }

    return sb.toString().trimRight();
  }

  Future<void> _compartirLista(List<Map<String, dynamic>> lista) async {
    if (lista.isEmpty) return;
    final texto = _generarTextoLista(lista);
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.share),
                title: const Text('Compartir'),
                subtitle: const Text('Enviar a otra app'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Share.share(texto, subject: 'Lista de la Compra');
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Copiar al portapapeles'),
                subtitle: const Text('Para pegar donde quieras'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Clipboard.setData(ClipboardData(text: texto));
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Lista copiada al portapapeles 📋'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Agrupación por categoría ───

  Map<_Cat, List<Map<String, dynamic>>> _agruparPorCategoria(
    List<Map<String, dynamic>> lista,
  ) {
    final Map<_Cat, List<Map<String, dynamic>>> result = {};
    for (final item in lista) {
      final cat = _clasificar(item['nombre'] as String? ?? '');
      result.putIfAbsent(cat, () => []).add(item);
    }
    return result;
  }

  // ─── Build ───

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lista de la Compra'),
        centerTitle: true,
        actions: [
          // Toggle modo check rápido
          IconButton(
            onPressed: () => setState(() => _modoCheck = !_modoCheck),
            icon: Icon(_modoCheck ? Icons.view_list : Icons.checklist),
            tooltip: _modoCheck ? 'Modo normal' : 'Modo check rápido',
          ),
          // Compartir
          IconButton(
            onPressed: () async {
              final lista = await _db.obtenerListaCompra();
              if (mounted) _compartirLista(lista);
            },
            icon: const Icon(Icons.share),
            tooltip: 'Compartir lista',
          ),
          // Vaciar
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'vaciar') _vaciarLista();
              if (value == 'finalizar') _finalizarCompra();
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'finalizar',
                child: ListTile(
                  leading: Icon(Icons.shopping_bag),
                  title: Text('Finalizar compra'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'vaciar',
                child: ListTile(
                  leading: Icon(Icons.delete_sweep),
                  title: Text('Vaciar lista'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _listaFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final lista = snapshot.data ?? [];
          if (lista.isEmpty) return _EstadoVacioCompra(colors: colors);

          final pendientes = lista.where((e) => e['comprado'] == 0).toList();
          final comprados = lista.where((e) => e['comprado'] == 1).toList();

          final total = lista.length;
          final done = comprados.length;
          final progreso = total > 0 ? done / total : 0.0;

          final pendientesPorCat = _agruparPorCategoria(pendientes);
          final compradosPorCat = _agruparPorCategoria(comprados);

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 100),
            children: [
              // ── Barra de progreso ──
              _BarraProgreso(
                total: total,
                done: done,
                progreso: progreso,
                colors: colors,
              ),

              // ── Pendientes agrupados por categoría ──
              if (pendientes.isNotEmpty)
                ..._buildSeccionesCategorias(
                  pendientesPorCat,
                  colors,
                  comprado: false,
                ),

              // ── Comprados agrupados por categoría ──
              if (comprados.isNotEmpty) ...[
                const SizedBox(height: 8),
                _CabeceraSeccion(
                  titulo: 'Comprados (${comprados.length})',
                  icono: Icons.check_circle_outline,
                  color: colors.outline,
                ),
                ..._buildSeccionesCategorias(
                  compradosPorCat,
                  colors,
                  comprado: true,
                ),
              ],
            ],
          );
        },
      ),

      // ── FABs ──
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'add_shopping',
            onPressed: _mostrarDialogoAnadir,
            child: const Icon(Icons.add),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'finalizar_compra',
            onPressed: _finalizarCompra,
            icon: const Icon(Icons.check_circle),
            label: const Text('Finalizar compra'),
          ),
        ],
      ),
    );
  }

  /// Genera widgets de secciones agrupadas por categoría.
  List<Widget> _buildSeccionesCategorias(
    Map<_Cat, List<Map<String, dynamic>>> porCat,
    ColorScheme colors, {
    required bool comprado,
  }) {
    final widgets = <Widget>[];
    for (final cat in _Cat.values) {
      final items = porCat[cat];
      if (items == null || items.isEmpty) continue;
      final info = _kCatInfo[cat]!;

      widgets.add(
        _CabeceraCategoria(
          nombre: info.nombre,
          emoji: info.emoji,
          icono: info.icono,
          cantidad: items.length,
          colors: colors,
          comprado: comprado,
        ),
      );

      for (final item in items) {
        if (_modoCheck) {
          widgets.add(_ArticuloCheckRapido(
            item: item,
            colors: colors,
            onToggle: () => _toggleComprado(
              item['id'] as int,
              item['comprado'] != 1,
            ),
          ));
        } else {
          widgets.add(_ArticuloTile(
            item: item,
            colors: colors,
            onToggle: () => _toggleComprado(
              item['id'] as int,
              item['comprado'] != 1,
            ),
            onDelete: () => _eliminarArticulo(item['id'] as int),
          ));
        }
      }
    }
    return widgets;
  }
}

// ─────────────────────────────────────────────
//  Barra de progreso de la compra
// ─────────────────────────────────────────────

class _BarraProgreso extends StatelessWidget {
  const _BarraProgreso({
    required this.total,
    required this.done,
    required this.progreso,
    required this.colors,
  });

  final int total;
  final int done;
  final double progreso;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Column(
        children: [
          Row(
            children: [
              RichText(
                text: TextSpan(
                  style: Theme.of(context).textTheme.titleMedium,
                  children: [
                    TextSpan(
                      text: '$done',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                        fontSize: 22,
                      ),
                    ),
                    TextSpan(
                      text: ' de $total',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.check_circle, size: 18, color: colors.primary),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${(progreso * 100).toInt()}%',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.onPrimaryContainer,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progreso,
              minHeight: 10,
              backgroundColor: colors.primary.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation(colors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Cabecera de sección (ej. "Comprados (5)")
// ─────────────────────────────────────────────

class _CabeceraSeccion extends StatelessWidget {
  const _CabeceraSeccion({
    required this.titulo,
    required this.icono,
    required this.color,
  });

  final String titulo;
  final IconData icono;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 2),
      child: Row(
        children: [
          Icon(icono, size: 18, color: color),
          const SizedBox(width: 6),
          Text(
            titulo,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
          ),
          const Spacer(),
          Container(
            height: 1,
            width: 60,
            color: color.withValues(alpha: 0.25),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Cabecera de categoría (emoji + nombre + badge)
// ─────────────────────────────────────────────

class _CabeceraCategoria extends StatelessWidget {
  const _CabeceraCategoria({
    required this.nombre,
    required this.emoji,
    required this.icono,
    required this.cantidad,
    required this.colors,
    required this.comprado,
  });

  final String nombre;
  final String emoji;
  final IconData icono;
  final int cantidad;
  final ColorScheme colors;
  final bool comprado;

  @override
  Widget build(BuildContext context) {
    final baseColor = comprado ? colors.outline : colors.onSurface;
    final accentColor = comprado ? colors.outline : colors.primary;

    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4, left: 2),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Text(
            nombre,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: baseColor,
                  letterSpacing: 0.3,
                ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$cantidad',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Estado vacío
// ─────────────────────────────────────────────

class _EstadoVacioCompra extends StatelessWidget {
  const _EstadoVacioCompra({required this.colors});
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 80,
              color: colors.primary.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 24),
            Text(
              '¡Lista vacía!',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Genera un menú semanal para añadir ingredientes\nautomáticamente, o añade artículos manualmente.',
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
//  Tile de artículo – modo NORMAL
// ─────────────────────────────────────────────

class _ArticuloTile extends StatelessWidget {
  const _ArticuloTile({
    required this.item,
    required this.colors,
    required this.onToggle,
    required this.onDelete,
  });

  final Map<String, dynamic> item;
  final ColorScheme colors;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final bool comprado = item['comprado'] == 1;
    final String nombre = item['nombre'] as String? ?? '';
    final String cantidad = item['cantidad'] as String? ?? '1';
    final String unidad = item['unidad'] as String? ?? 'uds';

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: comprado
              ? colors.outlineVariant.withValues(alpha: 0.5)
              : colors.outlineVariant,
          width: 0.5,
        ),
      ),
      color: comprado
          ? colors.surfaceContainerLow.withValues(alpha: 0.6)
          : colors.surfaceContainerLow,
      child: ListTile(
        leading: Checkbox(
          value: comprado,
          onChanged: (_) => onToggle(),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        title: Text(
          nombre,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            decoration: comprado ? TextDecoration.lineThrough : null,
            color: comprado ? colors.outline : null,
          ),
        ),
        subtitle: Text(
          '$cantidad $unidad',
          style: TextStyle(
            color: comprado ? colors.outline : colors.onSurfaceVariant,
          ),
        ),
        trailing: IconButton(
          icon: Icon(Icons.delete_outline, color: colors.error),
          onPressed: onDelete,
          tooltip: 'Eliminar',
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Tile de artículo – modo CHECK RÁPIDO
//  Casillas grandes, tap en toda la fila, sin
//  botón de borrar para máxima velocidad.
// ─────────────────────────────────────────────

class _ArticuloCheckRapido extends StatelessWidget {
  const _ArticuloCheckRapido({
    required this.item,
    required this.colors,
    required this.onToggle,
  });

  final Map<String, dynamic> item;
  final ColorScheme colors;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final bool comprado = item['comprado'] == 1;
    final String nombre = item['nombre'] as String? ?? '';
    final String cantidad = item['cantidad'] as String? ?? '1';
    final String unidad = item['unidad'] as String? ?? 'uds';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: comprado
            ? colors.primaryContainer.withValues(alpha: 0.35)
            : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Gran checkbox circular animado
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: comprado ? colors.primary : Colors.transparent,
                    border: Border.all(
                      color: comprado ? colors.primary : colors.outline,
                      width: 2.5,
                    ),
                  ),
                  child: comprado
                      ? const Icon(Icons.check, color: Colors.white, size: 22)
                      : null,
                ),
                const SizedBox(width: 16),
                // Texto con tamaño grande
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombre,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              decoration: comprado ? TextDecoration.lineThrough : null,
                              color: comprado ? colors.outline : null,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$cantidad $unidad',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: comprado
                                  ? colors.outline
                                  : colors.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
