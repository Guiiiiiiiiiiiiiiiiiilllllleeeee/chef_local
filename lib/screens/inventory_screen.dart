import 'package:flutter/material.dart';
import '../services/database_helper.dart';

// ═══════════════════════════════════════════════
//  PANTALLA – Mi Despensa (Inventario)
//  Muestra los ingredientes comprados que se han
//  añadido mediante la lista de la compra.
// ═══════════════════════════════════════════════

class DespensaScreen extends StatefulWidget {
  const DespensaScreen({super.key});

  @override
  State<DespensaScreen> createState() => _DespensaScreenState();
}

class _DespensaScreenState extends State<DespensaScreen> {
  final DatabaseHelper _db = DatabaseHelper.instance;
  late Future<List<Map<String, dynamic>>> _ingredientesFuture;

  @override
  void initState() {
    super.initState();
    _refrescar();
  }

  void _refrescar() {
    setState(() {
      _ingredientesFuture = _db.obtenerIngredientes();
    });
  }

  /// Elimina un ingrediente de la despensa.
  Future<void> _eliminar(int id) async {
    await _db.eliminarIngrediente(id);
    _refrescar();
  }

  /// Diálogo para añadir manualmente un ingrediente a la despensa.
  Future<void> _mostrarDialogoAnadir() async {
    final nombreCtrl = TextEditingController();
    final cantidadCtrl = TextEditingController(text: '1');
    final unidadCtrl = TextEditingController(text: 'uds');

    final resultado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Añadir a la despensa'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombreCtrl,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                prefixIcon: Icon(Icons.kitchen),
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
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Añadir'),
          ),
        ],
      ),
    );

    if (resultado == true && nombreCtrl.text.trim().isNotEmpty) {
      await _db.insertarIngrediente({
        'nombre': nombreCtrl.text.trim(),
        'cantidad': cantidadCtrl.text.trim().isEmpty ? '1' : cantidadCtrl.text.trim(),
        'unidad': unidadCtrl.text.trim().isEmpty ? 'uds' : unidadCtrl.text.trim(),
      });
      _refrescar();
    }

    nombreCtrl.dispose();
    cantidadCtrl.dispose();
    unidadCtrl.dispose();
  }

  /// Vaciar toda la despensa.
  Future<void> _vaciarDespensa() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_forever),
        title: const Text('Vaciar despensa'),
        content: const Text('¿Seguro que quieres eliminar todos los ingredientes de la despensa?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Vaciar'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await _db.borrarTodaLaDespensa();
      _refrescar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Despensa'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _vaciarDespensa,
            icon: const Icon(Icons.delete_sweep),
            tooltip: 'Vaciar despensa',
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _ingredientesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final ingredientes = snapshot.data ?? [];

          if (ingredientes.isEmpty) {
            return _EstadoVacioDespensa(colors: colors);
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
            itemCount: ingredientes.length,
            itemBuilder: (context, index) {
              final ing = ingredientes[index];
              return _IngredienteTile(
                ingrediente: ing,
                colors: colors,
                onDelete: () => _eliminar(ing['id'] as int),
              );
            },
          );
        },
      ),

      // FAB para añadir manualmente
      floatingActionButton: FloatingActionButton(
        onPressed: _mostrarDialogoAnadir,
        child: const Icon(Icons.add),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Estado vacío de la despensa
// ─────────────────────────────────────────────

class _EstadoVacioDespensa extends StatelessWidget {
  const _EstadoVacioDespensa({required this.colors});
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
              Icons.inventory_2_outlined,
              size: 80,
              color: colors.primary.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 24),
            Text(
              '¡Despensa vacía!',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Los ingredientes se añadirán aquí cuando finalices una compra con artículos marcados.',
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
//  Tile de un ingrediente de la despensa
// ─────────────────────────────────────────────

class _IngredienteTile extends StatelessWidget {
  const _IngredienteTile({
    required this.ingrediente,
    required this.colors,
    required this.onDelete,
  });

  final Map<String, dynamic> ingrediente;
  final ColorScheme colors;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final String nombre = ingrediente['nombre'] as String? ?? '';
    final String cantidad = (ingrediente['cantidad'] ?? '0').toString();
    final String unidad = ingrediente['unidad'] as String? ?? 'uds';

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant, width: 0.5),
      ),
      color: colors.surfaceContainerLow,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(Icons.kitchen, color: colors.onPrimaryContainer),
        ),
        title: Text(
          nombre,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '$cantidad $unidad',
          style: TextStyle(color: colors.onSurfaceVariant),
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
