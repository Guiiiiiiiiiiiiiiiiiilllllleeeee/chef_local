import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/gemini_service.dart';

// ═══════════════════════════════════════════════
//  PANTALLA – Asistente de cocina (2 modos)
//  Tab 1: "¿Qué cocino?" → Ingredientes → Receta
//  Tab 2: "Pregunta al Chef" → Prompt libre → Respuesta
// ═══════════════════════════════════════════════

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen>
    with TickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asistente Chef'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.restaurant), text: '¿Qué cocino?'),
            Tab(icon: Icon(Icons.chat), text: 'Pregunta al Chef'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _RecetaSueltaTab(),
          _PreguntaLibreTab(),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════
//  TAB 1 – "¿Qué cocino?" (Receta suelta)
// ═══════════════════════════════════════════════

class _RecetaSueltaTab extends StatefulWidget {
  const _RecetaSueltaTab();

  @override
  State<_RecetaSueltaTab> createState() => _RecetaSueltaTabState();
}

class _RecetaSueltaTabState extends State<_RecetaSueltaTab>
    with AutomaticKeepAliveClientMixin {
  final GeminiService _gemini = GeminiService();
  final TextEditingController _ingredienteCtrl = TextEditingController();
  final TextEditingController _extraCtrl = TextEditingController();
  final List<String> _ingredientes = [];
  bool _cargando = false;
  Map<String, dynamic>? _receta;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _ingredienteCtrl.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  void _agregarIngrediente() {
    final texto = _ingredienteCtrl.text.trim();
    if (texto.isEmpty) return;
    // Permitir separar por comas
    final partes = texto.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);
    setState(() {
      for (final parte in partes) {
        if (!_ingredientes.contains(parte.toLowerCase())) {
          _ingredientes.add(parte.toLowerCase());
        }
      }
    });
    _ingredienteCtrl.clear();
  }

  void _eliminarIngrediente(int index) {
    setState(() {
      _ingredientes.removeAt(index);
    });
  }

  Future<void> _generarReceta() async {
    if (_ingredientes.isEmpty) {
      setState(() => _error = 'Añade al menos un ingrediente');
      return;
    }

    setState(() {
      _cargando = true;
      _error = null;
      _receta = null;
    });

    try {
      final result = await _gemini.fetchRecetaSuelta(
        ingredientes: _ingredientes,
        instruccionesExtra:
            _extraCtrl.text.trim().isNotEmpty ? _extraCtrl.text.trim() : null,
      );
      if (result == null) {
        setState(() => _error = 'La IA no devolvió datos. Inténtalo de nuevo.');
      } else {
        setState(() => _receta = result);
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          // ── Entrada de ingredientes ──
          Text(
            '¿Qué tienes en la cocina?',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.primary,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Escribe ingredientes y la IA creará una receta para ti.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 16),

          // Campo de entrada + botón añadir
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ingredienteCtrl,
                  decoration: InputDecoration(
                    hintText: 'Ej: pollo, arroz, pimiento...',
                    prefixIcon: const Icon(Icons.add_shopping_cart),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _agregarIngrediente(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: _agregarIngrediente,
                icon: const Icon(Icons.add),
                label: const Text('Añadir'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Chips de ingredientes
          if (_ingredientes.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: List.generate(_ingredientes.length, (i) {
                return InputChip(
                  label: Text(_ingredientes[i]),
                  onDeleted: () => _eliminarIngrediente(i),
                  avatar: const Icon(Icons.egg_alt, size: 18),
                  deleteIconColor: colors.error,
                );
              }),
            ),

          if (_ingredientes.isNotEmpty) ...[
            const SizedBox(height: 16),

            // Campo opcional de instrucciones extra
            TextField(
              controller: _extraCtrl,
              decoration: InputDecoration(
                hintText: 'Algo más? Ej: "sin gluten", "rápido"... (opcional)',
                prefixIcon: const Icon(Icons.note_alt_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 16),

            // Botón generar
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _cargando ? null : _generarReceta,
                icon: _cargando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(
                    _cargando ? 'Cocinando ideas...' : '¿Qué puedo cocinar?'),
              ),
            ),
          ],

          // ── Error ──
          if (_error != null) ...[
            const SizedBox(height: 16),
            Card(
              color: colors.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: colors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(color: colors.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // ── Resultado: la receta ──
          if (_receta != null) ...[
            const SizedBox(height: 24),
            _RecetaSueltaCard(receta: _receta!, colors: colors),
          ],

          // ── Estado vacío inicial ──
          if (_ingredientes.isEmpty && _receta == null && _error == null) ...[
            const SizedBox(height: 48),
            _EstadoVacioAsistente(
              icono: Icons.soup_kitchen,
              titulo: 'Tu chef personal',
              subtitulo:
                  'Dime qué ingredientes tienes y te sugiero una receta perfecta.',
              colors: colors,
            ),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════
//  TAB 2 – "Pregunta al Chef" (Prompt libre)
// ═══════════════════════════════════════════════

class _PreguntaLibreTab extends StatefulWidget {
  const _PreguntaLibreTab();

  @override
  State<_PreguntaLibreTab> createState() => _PreguntaLibreTabState();
}

class _PreguntaLibreTabState extends State<_PreguntaLibreTab>
    with AutomaticKeepAliveClientMixin {
  final GeminiService _gemini = GeminiService();
  final TextEditingController _preguntaCtrl = TextEditingController();
  bool _cargando = false;
  String? _respuesta;
  String? _error;

  // Sugerencias de preguntas rápidas
  static const List<_SugerenciaPregunta> _sugerencias = [
    _SugerenciaPregunta(
      '¿Cuánto dura el pollo en la nevera?',
      Icons.kitchen,
    ),
    _SugerenciaPregunta(
      '¿Cómo hacer una tortilla española perfecta?',
      Icons.egg,
    ),
    _SugerenciaPregunta(
      'Sustitutos del huevo para veganos',
      Icons.spa,
    ),
    _SugerenciaPregunta(
      '¿Es seguro recalentar arroz?',
      Icons.warning_amber,
    ),
    _SugerenciaPregunta(
      'Menú alto en proteínas para gym',
      Icons.fitness_center,
    ),
    _SugerenciaPregunta(
      'Cena rápida en 15 minutos',
      Icons.timer,
    ),
  ];

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _preguntaCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviarPregunta([String? preguntaFija]) async {
    final pregunta = preguntaFija ?? _preguntaCtrl.text.trim();
    if (pregunta.isEmpty) return;

    setState(() {
      _cargando = true;
      _error = null;
      _respuesta = null;
    });

    try {
      final result = await _gemini.fetchRespuestaLibre(pregunta);
      if (result == null || result.trim().isEmpty) {
        setState(() => _error = 'La IA no devolvió respuesta.');
      } else {
        setState(() => _respuesta = result);
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          Text(
            'Pregunta al Chef IA',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.primary,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Recetas, trucos de cocina, seguridad alimentaria, nutrición...',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 16),

          // Campo de pregunta
          TextField(
            controller: _preguntaCtrl,
            decoration: InputDecoration(
              hintText: '¿Qué quieres saber?',
              prefixIcon: const Icon(Icons.chat_bubble_outline),
              suffixIcon: IconButton(
                onPressed: _cargando ? null : () => _enviarPregunta(),
                icon: _cargando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.send, color: colors.primary),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            textCapitalization: TextCapitalization.sentences,
            maxLines: 3,
            minLines: 1,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _enviarPregunta(),
          ),
          const SizedBox(height: 12),

          // Sugerencias rápidas
          if (_respuesta == null && _error == null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Sugerencias',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurfaceVariant,
                    ),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _sugerencias.map((s) {
                return ActionChip(
                  avatar: Icon(s.icono, size: 18),
                  label: Text(s.texto, style: const TextStyle(fontSize: 12)),
                  onPressed: _cargando
                      ? null
                      : () {
                          _preguntaCtrl.text = s.texto;
                          _enviarPregunta(s.texto);
                        },
                );
              }).toList(),
            ),
          ],

          // ── Cargando ──
          if (_cargando) ...[
            const SizedBox(height: 32),
            const Center(
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('El chef está pensando...'),
                ],
              ),
            ),
          ],

          // ── Error ──
          if (_error != null) ...[
            const SizedBox(height: 16),
            Card(
              color: colors.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: colors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(color: colors.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // ── Respuesta ──
          if (_respuesta != null) ...[
            const SizedBox(height: 20),
            _RespuestaCard(respuesta: _respuesta!, colors: colors),
          ],

          // ── Estado vacío ──
          if (!_cargando &&
              _respuesta == null &&
              _error == null &&
              _preguntaCtrl.text.isEmpty) ...[
            const SizedBox(height: 24),
            _EstadoVacioAsistente(
              icono: Icons.auto_awesome,
              titulo: 'Tu chef IA',
              subtitulo:
                  'Pregúntame cualquier cosa sobre cocina, nutrición o seguridad alimentaria.',
              colors: colors,
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Modelo de sugerencia
// ─────────────────────────────────────────────

class _SugerenciaPregunta {
  final String texto;
  final IconData icono;
  const _SugerenciaPregunta(this.texto, this.icono);
}

// ─────────────────────────────────────────────
//  Card de receta suelta
// ─────────────────────────────────────────────

class _RecetaSueltaCard extends StatelessWidget {
  const _RecetaSueltaCard({
    required this.receta,
    required this.colors,
  });

  final Map<String, dynamic> receta;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    final nombre = receta['nombre'] as String? ?? 'Receta';
    final instrucciones = receta['instrucciones'] as String? ?? '';
    final seguridad = receta['seguridad_alimentaria'] as String? ?? '';
    final alternativa = receta['alternativa'] as String? ?? '';
    final tiempo = receta['tiempo_preparacion'] as String? ?? '';
    final dificultad = receta['dificultad'] as String? ?? '';
    final ingredientes = receta['ingredientes'] as List<dynamic>? ?? [];
    final nutricion = receta['nutricion'] as Map<String, dynamic>?;

    final int kcal = (nutricion?['calorias'] as num?)?.toInt() ?? 0;
    final double prot = (nutricion?['proteinas_g'] as num?)?.toDouble() ?? 0;
    final double grasa = (nutricion?['grasas_g'] as num?)?.toDouble() ?? 0;
    final double carbs =
        (nutricion?['carbohidratos_g'] as num?)?.toDouble() ?? 0;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Nombre + badges
            Row(
              children: [
                Icon(Icons.restaurant, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nombre,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                        ),
                  ),
                ),
              ],
            ),
            if (tiempo.isNotEmpty || dificultad.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (tiempo.isNotEmpty)
                    _InfoChip(
                        icon: Icons.timer, label: tiempo, color: colors.tertiary),
                  if (dificultad.isNotEmpty)
                    _InfoChip(
                        icon: Icons.signal_cellular_alt,
                        label: dificultad,
                        color: colors.secondary),
                ],
              ),
            ],

            // Nutrición
            if (kcal > 0) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _NutriChip(label: '$kcal kcal', color: colors.primary),
                  _NutriChip(
                      label: '${prot.toStringAsFixed(0)}g prot',
                      color: colors.tertiary),
                  _NutriChip(
                      label: '${grasa.toStringAsFixed(0)}g grasa',
                      color: colors.error),
                  _NutriChip(
                      label: '${carbs.toStringAsFixed(0)}g carbs',
                      color: colors.secondary),
                ],
              ),
            ],

            const Divider(height: 28),

            // Ingredientes
            if (ingredientes.isNotEmpty) ...[
              _SeccionHeader(
                icon: Icons.shopping_basket,
                label: 'Ingredientes',
                color: colors.primary,
              ),
              const SizedBox(height: 6),
              ...ingredientes.map((ing) {
                if (ing is Map<String, dynamic>) {
                  final n = ing['nombre'] as String? ?? '';
                  final c = ing['cantidad'] as String? ?? '';
                  final u = ing['unidad'] as String? ?? '';
                  return Padding(
                    padding: const EdgeInsets.only(left: 20, bottom: 3),
                    child: Row(
                      children: [
                        Icon(Icons.fiber_manual_record,
                            size: 6, color: colors.onSurfaceVariant),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('$c $u de $n',
                              style: Theme.of(context).textTheme.bodyMedium),
                        ),
                      ],
                    ),
                  );
                }
                return const SizedBox.shrink();
              }),
              const SizedBox(height: 12),
            ],

            // Instrucciones
            if (instrucciones.isNotEmpty) ...[
              _SeccionHeader(
                icon: Icons.menu_book,
                label: 'Instrucciones',
                color: colors.tertiary,
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Text(
                  instrucciones.replaceAll('\\n', '\n'),
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(height: 1.6),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Seguridad alimentaria
            if (seguridad.isNotEmpty) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield, size: 16, color: colors.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      seguridad,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: colors.error),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],

            // Alternativa
            if (alternativa.isNotEmpty) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.swap_horiz, size: 16, color: colors.tertiary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      alternativa,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: colors.tertiary),
                    ),
                  ),
                ],
              ),
            ],

            // Botón copiar
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  final texto = _recetaATexto(receta);
                  Clipboard.setData(ClipboardData(text: texto));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Receta copiada al portapapeles 📋'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copiar receta'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _recetaATexto(Map<String, dynamic> receta) {
    final sb = StringBuffer();
    sb.writeln('🍳 ${receta['nombre'] ?? 'Receta'}');
    sb.writeln();

    final tiempo = receta['tiempo_preparacion'] as String? ?? '';
    final dificultad = receta['dificultad'] as String? ?? '';
    if (tiempo.isNotEmpty) sb.writeln('⏱ Tiempo: $tiempo');
    if (dificultad.isNotEmpty) sb.writeln('📊 Dificultad: $dificultad');

    final nut = receta['nutricion'] as Map<String, dynamic>?;
    if (nut != null) {
      sb.writeln(
          '🔥 ${nut['calorias']} kcal | P: ${nut['proteinas_g']}g | G: ${nut['grasas_g']}g | C: ${nut['carbohidratos_g']}g');
    }
    sb.writeln();

    final ingredientes = receta['ingredientes'] as List<dynamic>? ?? [];
    if (ingredientes.isNotEmpty) {
      sb.writeln('🧂 Ingredientes:');
      for (final ing in ingredientes) {
        if (ing is Map<String, dynamic>) {
          sb.writeln(
              '  - ${ing['cantidad']} ${ing['unidad']} de ${ing['nombre']}');
        }
      }
      sb.writeln();
    }

    final instrucciones = receta['instrucciones'] as String? ?? '';
    if (instrucciones.isNotEmpty) {
      sb.writeln('📝 Instrucciones:');
      sb.writeln(instrucciones.replaceAll('\\n', '\n'));
    }

    return sb.toString();
  }
}

// ─────────────────────────────────────────────
//  Card de respuesta libre del Chef IA
// ─────────────────────────────────────────────

class _RespuestaCard extends StatelessWidget {
  const _RespuestaCard({
    required this.respuesta,
    required this.colors,
  });

  final String respuesta;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.primaryContainer,
                  child: Icon(Icons.auto_awesome, color: colors.onPrimaryContainer),
                ),
                const SizedBox(width: 10),
                Text(
                  'Chef IA',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Renderizar respuesta como texto (soporta saltos de línea básicos)
            _MarkdownLiteText(text: respuesta),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: respuesta));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Respuesta copiada al portapapeles 📋'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copiar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Texto Markdown lite (negritas, listas, emojis)
//  Sin dependencia externa — parseo básico.
// ─────────────────────────────────────────────

class _MarkdownLiteText extends StatelessWidget {
  const _MarkdownLiteText({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final widgets = <Widget>[];

    for (final line in lines) {
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 8));
        continue;
      }

      // Títulos simples (## o ###)
      if (line.startsWith('### ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(
            line.substring(4),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ));
        continue;
      }
      if (line.startsWith('## ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(
            line.substring(3),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ));
        continue;
      }
      if (line.startsWith('# ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(
            line.substring(2),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ));
        continue;
      }

      // Lista con viñeta (- o *)
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
              Expanded(child: _buildRichLine(context, trimmed.substring(2))),
            ],
          ),
        ));
        continue;
      }

      // Lista numerada (1. 2. …)
      final numMatch = RegExp(r'^(\d+)\.\s').firstMatch(trimmed);
      if (numMatch != null) {
        final num = numMatch.group(1)!;
        final rest = trimmed.substring(numMatch.end);
        widgets.add(Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$num. ',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Expanded(child: _buildRichLine(context, rest)),
            ],
          ),
        ));
        continue;
      }

      // Párrafo normal
      widgets.add(Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: _buildRichLine(context, line),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  /// Renderiza negritas (**texto**) dentro de un span.
  Widget _buildRichLine(BuildContext context, String line) {
    final spans = <InlineSpan>[];
    final regex = RegExp(r'\*\*(.+?)\*\*');
    int lastEnd = 0;

    for (final match in regex.allMatches(line)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: line.substring(lastEnd, match.start)));
      }
      spans.add(TextSpan(
        text: match.group(1),
        style: const TextStyle(fontWeight: FontWeight.bold),
      ));
      lastEnd = match.end;
    }
    if (lastEnd < line.length) {
      spans.add(TextSpan(text: line.substring(lastEnd)));
    }

    return RichText(
      text: TextSpan(
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
        children: spans,
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Widgets auxiliares
// ─────────────────────────────────────────────

class _EstadoVacioAsistente extends StatelessWidget {
  const _EstadoVacioAsistente({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.colors,
  });

  final IconData icono;
  final String titulo;
  final String subtitulo;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 72, color: colors.primary.withValues(alpha: 0.3)),
          const SizedBox(height: 16),
          Text(
            titulo,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            subtitulo,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(color: colors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _SeccionHeader extends StatelessWidget {
  const _SeccionHeader({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}

class _NutriChip extends StatelessWidget {
  const _NutriChip({required this.label, required this.color});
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
