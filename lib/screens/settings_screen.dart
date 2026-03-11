import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/database_helper.dart';

// ═══════════════════════════════════════════════
//  PANTALLA – Configuración del Prompt
//  Permite al usuario personalizar los datos que
//  se envían a la IA al generar el menú semanal.
// ═══════════════════════════════════════════════

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final DatabaseHelper _db = DatabaseHelper.instance;

  // Controladores de los campos de texto
  final TextEditingController _pesoController = TextEditingController();
  final TextEditingController _instruccionesController =
      TextEditingController();

  // Fecha seleccionada
  DateTime? _fechaNacimiento;

  // Objetivo nutricional
  String _objetivoNutricional = 'mantenimiento';

  // Estado de carga / guardado
  bool _cargando = true;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _cargarConfiguracion();
  }

  @override
  void dispose() {
    _pesoController.dispose();
    _instruccionesController.dispose();
    super.dispose();
  }

  /// Lee la configuración guardada en SQLite y rellena los campos.
  Future<void> _cargarConfiguracion() async {
    final config = await _db.obtenerConfiguracion();

    final String? fechaStr = config['fecha_nacimiento'] as String?;
    if (fechaStr != null && fechaStr.isNotEmpty) {
      _fechaNacimiento = DateTime.tryParse(fechaStr);
    }

    final double? peso = config['peso_kg'] as double?;
    if (peso != null) {
      _pesoController.text = peso.toStringAsFixed(1);
    }

    final String? instrucciones = config['instrucciones_extra'] as String?;
    if (instrucciones != null) {
      _instruccionesController.text = instrucciones;
    }

    final String? objetivo = config['objetivo_nutricional'] as String?;
    if (objetivo != null && objetivo.isNotEmpty) {
      _objetivoNutricional = objetivo;
    }

    if (mounted) setState(() => _cargando = false);
  }

  /// Persiste la configuración actual en SQLite.
  Future<void> _guardarConfiguracion() async {
    setState(() => _guardando = true);

    final double? peso = double.tryParse(
      _pesoController.text.replaceAll(',', '.'),
    );

    await _db.guardarConfiguracion(
      fechaNacimiento: _fechaNacimiento?.toIso8601String(),
      pesoKg: peso,
      instruccionesExtra: _instruccionesController.text.trim().isEmpty
          ? null
          : _instruccionesController.text.trim(),
      objetivoNutricional: _objetivoNutricional,
    );

    if (mounted) {
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Configuración guardada ✓'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Abre un selector de fecha para la fecha de nacimiento.
  Future<void> _seleccionarFecha() async {
    final DateTime ahora = DateTime.now();
    final DateTime? seleccionada = await showDatePicker(
      context: context,
      initialDate: _fechaNacimiento ?? DateTime(1990, 1, 1),
      firstDate: DateTime(1920),
      lastDate: ahora,
      helpText: 'Selecciona tu fecha de nacimiento',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );

    if (seleccionada != null) {
      setState(() => _fechaNacimiento = seleccionada);
    }
  }

  /// Calcula la edad a partir de la fecha de nacimiento.
  int? _calcularEdad() {
    if (_fechaNacimiento == null) return null;
    final ahora = DateTime.now();
    int edad = ahora.year - _fechaNacimiento!.year;
    if (ahora.month < _fechaNacimiento!.month ||
        (ahora.month == _fechaNacimiento!.month &&
            ahora.day < _fechaNacimiento!.day)) {
      edad--;
    }
    return edad;
  }

  /// Formatea la fecha para mostrar.
  String _formatearFecha(DateTime fecha) {
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    final anio = fecha.year;
    return '$dia/$mes/$anio';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuración'),
        centerTitle: true,
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              children: [
                // ── Encabezado informativo ──
                Card(
                  color: colors.primaryContainer,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: colors.onPrimaryContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Estos datos se incluirán en el prompt para '
                            'personalizar el menú que genera la IA.',
                            style: TextStyle(
                              color: colors.onPrimaryContainer,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── Fecha de nacimiento ──
                Text(
                  'Fecha de nacimiento',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _seleccionarFecha,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.cake_outlined),
                      suffixIcon: const Icon(Icons.calendar_today),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      hintText: 'Pulsa para seleccionar',
                    ),
                    child: Text(
                      _fechaNacimiento != null
                          ? '${_formatearFecha(_fechaNacimiento!)}  (${_calcularEdad()} años)'
                          : 'No seleccionada',
                      style: TextStyle(
                        color: _fechaNacimiento != null
                            ? colors.onSurface
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── Peso ──
                Text(
                  'Peso (kg)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pesoController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d{0,3}[,.]?\d{0,1}$'),
                    ),
                  ],
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.monitor_weight_outlined),
                    suffixText: 'kg',
                    hintText: 'Ej: 70.5',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── Instrucciones extra ──
                Text(
                  'Instrucciones para la IA',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Alergias, preferencias, restricciones, estilo de cocina…',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _instruccionesController,
                  maxLines: 5,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    prefixIcon: const Padding(
                      padding: EdgeInsets.only(bottom: 80),
                      child: Icon(Icons.edit_note),
                    ),
                    hintText:
                        'Ej: Tengo alergia a los frutos secos. '
                        'Prefiero recetas rápidas de menos de 30 min.',
                    hintMaxLines: 3,
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ── Objetivo nutricional ──
                Text(
                  'Objetivo nutricional',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Adapta las calorías y macros del menú a tu meta.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'deficit',
                      label: Text('Déficit'),
                      icon: Icon(Icons.trending_down),
                    ),
                    ButtonSegment(
                      value: 'mantenimiento',
                      label: Text('Mantener'),
                      icon: Icon(Icons.balance),
                    ),
                    ButtonSegment(
                      value: 'volumen',
                      label: Text('Volumen'),
                      icon: Icon(Icons.trending_up),
                    ),
                  ],
                  selected: {_objetivoNutricional},
                  onSelectionChanged: (Set<String> selected) {
                    setState(() => _objetivoNutricional = selected.first);
                  },
                ),
                const SizedBox(height: 8),
                _ObjetivoInfoCard(
                  objetivo: _objetivoNutricional,
                  pesoKg: double.tryParse(_pesoController.text.replaceAll(',', '.')),
                  colors: colors,
                ),

                const SizedBox(height: 12),

                // ── Botón Limpiar ──
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _fechaNacimiento = null;
                        _pesoController.clear();
                        _instruccionesController.clear();
                        _objetivoNutricional = 'mantenimiento';
                      });
                    },
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Limpiar todo'),
                  ),
                ),
              ],
            ),

      // ── FAB para guardar ──
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _guardando ? null : _guardarConfiguracion,
        icon: _guardando
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save),
        label: Text(_guardando ? 'Guardando…' : 'Guardar'),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Card informativa según el objetivo nutricional
// ─────────────────────────────────────────────

class _ObjetivoInfoCard extends StatelessWidget {
  const _ObjetivoInfoCard({
    required this.objetivo,
    required this.pesoKg,
    required this.colors,
  });

  final String objetivo;
  final double? pesoKg;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    final (String desc, IconData icono, double multiplicador) = switch (objetivo) {
      'deficit' => ('Reducción calórica (~24 kcal/kg)', Icons.local_fire_department, 24.0),
      'volumen' => ('Superávit calórico (~36 kcal/kg)', Icons.fitness_center, 36.0),
      _ => ('Mantenimiento (~30 kcal/kg)', Icons.balance, 30.0),
    };

    String kcalTexto = '';
    if (pesoKg != null && pesoKg! > 0) {
      final kcal = (pesoKg! * multiplicador).round();
      kcalTexto = '\nObjetivo estimado: ~$kcal kcal/día';
    }

    return Card(
      elevation: 0,
      color: colors.secondaryContainer.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icono, color: colors.onSecondaryContainer, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$desc$kcalTexto',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSecondaryContainer,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
