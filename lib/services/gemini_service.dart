import 'dart:convert';
import 'dart:developer' as dev;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

// ═══════════════════════════════════════════════
//  SERVICIO – Conexión con Gemini 2.5 Flash
//  Genera menús semanales, recetas sueltas y
//  respuestas libres usando IA generativa.
// ═══════════════════════════════════════════════

class GeminiService {
  // ── API KEY ──
  // Se lee del fichero .env en la raíz del proyecto.
  // Crea un fichero .env con: GEMINI_API_KEY=tu_clave_aqui
  static String get _apiKey => dotenv.env['GEMINI_API_KEY'] ?? '';

  // Endpoint de Gemini 2.5 Flash
  static Uri get _endpoint => Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$_apiKey',
  );

  /// Construye el prompt base incorporando la configuración del usuario
  /// (edad, peso, instrucciones extra), los ingredientes de la despensa
  /// y el historial de preferencias del usuario.
  static String buildPrompt({
    String? fechaNacimiento,
    double? pesoKg,
    String? instruccionesExtra,
    List<Map<String, dynamic>>? ingredientesDespensa,
    List<String>? recetasFavoritas,
    List<String>? recetasEvitadas,
  }) {
    final StringBuffer sb = StringBuffer();
    sb.writeln('Eres un chef nutricionista profesional. Genera un plan de menú semanal (lunes a domingo).');

    // ── Datos personales del usuario ──
    final List<String> datosPersonales = [];
    if (fechaNacimiento != null && fechaNacimiento.isNotEmpty) {
      final DateTime? fecha = DateTime.tryParse(fechaNacimiento);
      if (fecha != null) {
        final ahora = DateTime.now();
        int edad = ahora.year - fecha.year;
        if (ahora.month < fecha.month ||
            (ahora.month == fecha.month && ahora.day < fecha.day)) {
          edad--;
        }
        datosPersonales.add('tiene $edad años (fecha de nacimiento: $fechaNacimiento)');
      }
    }
    if (pesoKg != null) {
      datosPersonales.add('pesa ${pesoKg.toStringAsFixed(1)} kg');
    }

    if (datosPersonales.isNotEmpty) {
      sb.writeln();
      sb.writeln('El usuario ${datosPersonales.join(' y ')}. Ten esto en cuenta para adaptar las porciones y el aporte calórico.');
    }

    if (instruccionesExtra != null && instruccionesExtra.trim().isNotEmpty) {
      sb.writeln();
      sb.writeln('Instrucciones adicionales del usuario: $instruccionesExtra');
    }

    // ── Ingredientes disponibles en la despensa ──
    if (ingredientesDespensa != null && ingredientesDespensa.isNotEmpty) {
      sb.writeln();
      sb.writeln('El usuario ya tiene estos ingredientes en su despensa:');
      for (final ing in ingredientesDespensa) {
        final nombre = ing['nombre'] as String? ?? '';
        final cantidad = ing['cantidad'] as String? ?? '';
        final unidad = ing['unidad'] as String? ?? '';
        sb.writeln('  - $nombre: $cantidad $unidad');
      }
      sb.writeln();
      sb.writeln('PRIORIDAD: Diseña las recetas aprovechando al máximo los ingredientes que ya tiene en la despensa. '
          'Minimiza la cantidad de ingredientes nuevos que el usuario necesitará comprar. '
          'No es obligatorio usar todos los ingredientes de la despensa, pero dales preferencia siempre que encajen en un menú equilibrado.');
    }

    // ── Historial de preferencias del usuario ──
    if (recetasFavoritas != null && recetasFavoritas.isNotEmpty) {
      sb.writeln();
      sb.writeln('El usuario ha indicado que le GUSTAN estas recetas (prioriza platos similares o con ingredientes parecidos):');
      for (final r in recetasFavoritas.take(15)) {
        sb.writeln('  - $r');
      }
    }

    if (recetasEvitadas != null && recetasEvitadas.isNotEmpty) {
      sb.writeln();
      sb.writeln('El usuario ha indicado que NO le gustan o ha eliminado estas recetas (EVITA repetirlas o hacer platos muy similares):');
      for (final r in recetasEvitadas.take(15)) {
        sb.writeln('  - $r');
      }
    }

    sb.writeln();
    sb.write(_promptBase);
    return sb.toString();
  }

  /// Construye un prompt para regenerar solo un día o una comida concreta,
  /// manteniendo el contexto del menú actual.
  static String buildPromptParcial({
    required String dia,
    String? tipoComida, // null = regenerar día completo, "Almuerzo"/"Cena" = solo esa comida
    String? fechaNacimiento,
    double? pesoKg,
    String? instruccionesExtra,
    List<Map<String, dynamic>>? ingredientesDespensa,
    List<Map<String, dynamic>>? menuActual, // recetas existentes para contexto
    List<String>? recetasFavoritas,
    List<String>? recetasEvitadas,
  }) {
    final StringBuffer sb = StringBuffer();
    sb.writeln('Eres un chef nutricionista profesional.');

    // Datos personales
    final List<String> datosPersonales = [];
    if (fechaNacimiento != null && fechaNacimiento.isNotEmpty) {
      final DateTime? fecha = DateTime.tryParse(fechaNacimiento);
      if (fecha != null) {
        final ahora = DateTime.now();
        int edad = ahora.year - fecha.year;
        if (ahora.month < fecha.month ||
            (ahora.month == fecha.month && ahora.day < fecha.day)) {
          edad--;
        }
        datosPersonales.add('tiene $edad años');
      }
    }
    if (pesoKg != null) {
      datosPersonales.add('pesa ${pesoKg.toStringAsFixed(1)} kg');
    }
    if (datosPersonales.isNotEmpty) {
      sb.writeln('El usuario ${datosPersonales.join(' y ')}.');
    }

    if (instruccionesExtra != null && instruccionesExtra.trim().isNotEmpty) {
      sb.writeln('Instrucciones del usuario: $instruccionesExtra');
    }

    // Despensa
    if (ingredientesDespensa != null && ingredientesDespensa.isNotEmpty) {
      sb.writeln();
      sb.writeln('Ingredientes disponibles en la despensa:');
      for (final ing in ingredientesDespensa) {
        final nombre = ing['nombre'] as String? ?? '';
        final cantidad = ing['cantidad'] as String? ?? '';
        final unidad = ing['unidad'] as String? ?? '';
        sb.writeln('  - $nombre: $cantidad $unidad');
      }
      sb.writeln('Prioriza usar estos ingredientes.');
    }

    // Contexto del menú actual (para que no repita platos)
    if (menuActual != null && menuActual.isNotEmpty) {
      sb.writeln();
      sb.writeln('El menú semanal actual del usuario es (NO repitas estos platos):');
      for (final r in menuActual) {
        final d = r['dia'] as String? ?? '';
        final c = r['comida'] as String? ?? '';
        final jsonStr = r['json_datos'] as String? ?? '{}';
        try {
          final datos = jsonDecode(jsonStr) as Map<String, dynamic>;
          final nombre = datos['nombre'] as String? ?? '';
          sb.writeln('  - $d / $c: $nombre');
        } catch (_) {
          sb.writeln('  - $d / $c');
        }
      }
    }

    // ── Historial de preferencias del usuario ──
    if (recetasFavoritas != null && recetasFavoritas.isNotEmpty) {
      sb.writeln();
      sb.writeln('El usuario ha indicado que le GUSTAN estas recetas (prioriza platos similares):');
      for (final r in recetasFavoritas.take(10)) {
        sb.writeln('  - $r');
      }
    }
    if (recetasEvitadas != null && recetasEvitadas.isNotEmpty) {
      sb.writeln();
      sb.writeln('EVITA recetas similares a estas (no gustaron o fueron eliminadas):');
      for (final r in recetasEvitadas.take(10)) {
        sb.writeln('  - $r');
      }
    }

    sb.writeln();
    if (tipoComida != null) {
      sb.writeln('Genera UNA única comida nueva para el $dia ($tipoComida) que sea diferente a la anterior.');
      sb.writeln('Devuelve SOLO un JSON con esta estructura (sin texto extra):');
      sb.writeln(_ejemploComidaJson);
    } else {
      sb.writeln('Genera las 2 comidas (Almuerzo y Cena) para el $dia, diferentes a las anteriores.');
      sb.writeln('Devuelve SOLO un JSON con esta estructura (sin texto extra):');
      sb.writeln(_ejemploDiaJson);
    }

    sb.writeln();
    sb.writeln('Reglas: cocina mediterránea, variada, equilibrada.');
    sb.writeln('Cada ingrediente: {"nombre", "cantidad" (texto), "unidad"}.');
    sb.writeln('Incluye "nutricion": {"calorias" (int), "proteinas_g", "grasas_g", "carbohidratos_g" (double)}.');
    sb.writeln('Incluye "instrucciones", "seguridad_alimentaria" y "alternativa".');
    sb.writeln('Responde SOLO con el JSON.');

    return sb.toString();
  }

  static const String _ejemploComidaJson = '''
{
  "tipo": "Almuerzo",
  "nombre": "Nombre del plato",
  "ingredientes": [{"nombre": "...", "cantidad": "...", "unidad": "..."}],
  "nutricion": {"calorias": 520, "proteinas_g": 35.0, "grasas_g": 18.5, "carbohidratos_g": 55.0},
  "instrucciones": "1. ...",
  "seguridad_alimentaria": "...",
  "alternativa": "..."
}
''';

  static const String _ejemploDiaJson = '''
{
  "dia": "Lunes",
  "comidas": [
    {
      "tipo": "Almuerzo",
      "nombre": "...",
      "ingredientes": [{"nombre": "...", "cantidad": "...", "unidad": "..."}],
      "nutricion": {"calorias": 520, "proteinas_g": 35.0, "grasas_g": 18.5, "carbohidratos_g": 55.0},
      "instrucciones": "...",
      "seguridad_alimentaria": "...",
      "alternativa": "..."
    },
    {
      "tipo": "Cena",
      "nombre": "...",
      "ingredientes": [{"nombre": "...", "cantidad": "...", "unidad": "..."}],
      "nutricion": {"calorias": 480, "proteinas_g": 40.0, "grasas_g": 12.0, "carbohidratos_g": 45.0},
      "instrucciones": "...",
      "seguridad_alimentaria": "...",
      "alternativa": "..."
    }
  ]
}
''';

  /// Parte fija del prompt (formato JSON y reglas).
  static const String _promptBase = '''

Devuelve ÚNICAMENTE un JSON válido, sin texto adicional, con esta estructura exacta:

{
  "menu_semanal": [
    {
      "dia": "Lunes",
      "comidas": [
        {
          "tipo": "Almuerzo",
          "nombre": "Nombre del plato",
          "ingredientes": [
            {"nombre": "tomate", "cantidad": "2", "unidad": "uds"},
            {"nombre": "aceite de oliva", "cantidad": "30", "unidad": "ml"}
          ],
          "nutricion": {
            "calorias": 520,
            "proteinas_g": 35.0,
            "grasas_g": 18.5,
            "carbohidratos_g": 55.0
          },
          "instrucciones": "1. Primer paso de la receta.\\n2. Segundo paso.\\n3. Tercer paso.",
          "seguridad_alimentaria": "Consejo de conservación o manipulación segura del plato.",
          "alternativa": "Ingrediente sustituto para alérgenos o preferencias (ej. sin gluten, vegano)."
        },
        {
          "tipo": "Cena",
          "nombre": "Nombre del plato",
          "ingredientes": [
            {"nombre": "pechuga de pollo", "cantidad": "200", "unidad": "g"},
            {"nombre": "arroz", "cantidad": "100", "unidad": "g"}
          ],
          "nutricion": {
            "calorias": 480,
            "proteinas_g": 40.0,
            "grasas_g": 12.0,
            "carbohidratos_g": 45.0
          },
          "instrucciones": "1. Primer paso.\\n2. Segundo paso.",
          "seguridad_alimentaria": "Consejo de conservación o manipulación segura del plato.",
          "alternativa": "Ingrediente sustituto para alérgenos o preferencias."
        }
      ]
    }
  ]
}

Reglas:
- Incluye los 7 días de la semana completos.
- Cada día debe tener exactamente 2 comidas: Almuerzo y Cena.
- Los platos deben ser variados, equilibrados y de cocina mediterránea.
- Cada ingrediente DEBE ser un objeto con "nombre", "cantidad" (numérica como texto) y "unidad" (g, kg, ml, L, uds, cucharadas, etc.).
- Cada comida DEBE incluir el objeto "nutricion" con valores numéricos estimados realistas: "calorias" (entero, kcal totales del plato), "proteinas_g", "grasas_g" y "carbohidratos_g" (decimales, en gramos).
- El campo "instrucciones" DEBE contener los pasos detallados para cocinar el plato, separados por saltos de línea (\\n).
- El campo "seguridad_alimentaria" debe contener un consejo real y útil.
- El campo "alternativa" debe sugerir un ingrediente sustituto concreto.
- Responde SOLO con el JSON, sin markdown ni explicaciones.
''';

  /// Realiza la petición POST a Gemini y devuelve el JSON del menú
  /// como un Map de Dart, o null si algo falla.
  ///
  /// Acepta opcionalmente los datos del usuario para personalizar el prompt.
  Future<Map<String, dynamic>?> fetchMenuFromAI({
    String? fechaNacimiento,
    double? pesoKg,
    String? instruccionesExtra,
    List<Map<String, dynamic>>? ingredientesDespensa,
    List<String>? recetasFavoritas,
    List<String>? recetasEvitadas,
  }) async {
    final prompt = buildPrompt(
      fechaNacimiento: fechaNacimiento,
      pesoKg: pesoKg,
      instruccionesExtra: instruccionesExtra,
      ingredientesDespensa: ingredientesDespensa,
      recetasFavoritas: recetasFavoritas,
      recetasEvitadas: recetasEvitadas,
    );

    final result = await _callGemini(prompt);
    if (result == null) return null;

    if (!result.containsKey('menu_semanal')) {
      throw Exception(
        'JSON inesperado (falta "menu_semanal"): ${result.keys.toList()}',
      );
    }
    return result;
  }

  /// Regenera un día completo o una comida concreta.
  /// Devuelve el JSON parseado (un día o una comida).
  Future<Map<String, dynamic>?> fetchParcialFromAI({
    required String dia,
    String? tipoComida,
    String? fechaNacimiento,
    double? pesoKg,
    String? instruccionesExtra,
    List<Map<String, dynamic>>? ingredientesDespensa,
    List<Map<String, dynamic>>? menuActual,
    List<String>? recetasFavoritas,
    List<String>? recetasEvitadas,
  }) async {
    final prompt = buildPromptParcial(
      dia: dia,
      tipoComida: tipoComida,
      fechaNacimiento: fechaNacimiento,
      pesoKg: pesoKg,
      instruccionesExtra: instruccionesExtra,
      ingredientesDespensa: ingredientesDespensa,
      menuActual: menuActual,
      recetasFavoritas: recetasFavoritas,
      recetasEvitadas: recetasEvitadas,
    );
    return await _callGemini(prompt);
  }

  /// Método compartido que envía un prompt a Gemini y devuelve el JSON parseado.
  Future<Map<String, dynamic>?> _callGemini(String prompt) async {
    return await _callGeminiRaw(prompt, forceJson: true);
  }

  /// Genera una receta suelta a partir de ingredientes libres.
  /// Devuelve un Map con la receta (mismo formato que una comida del menú).
  Future<Map<String, dynamic>?> fetchRecetaSuelta({
    required List<String> ingredientes,
    String? instruccionesExtra,
  }) async {
    final sb = StringBuffer();
    sb.writeln('Eres un chef profesional creativo.');
    sb.writeln();
    sb.writeln('El usuario tiene estos ingredientes:');
    for (final ing in ingredientes) {
      sb.writeln('  - $ing');
    }
    if (instruccionesExtra != null && instruccionesExtra.trim().isNotEmpty) {
      sb.writeln();
      sb.writeln('Petición extra del usuario: $instruccionesExtra');
    }
    sb.writeln();
    sb.writeln('Genera UNA receta que aproveche al máximo esos ingredientes.');
    sb.writeln('Puedes añadir algún ingrediente básico extra (aceite, sal, etc.) si es necesario.');
    sb.writeln();
    sb.writeln('Devuelve SOLO un JSON con esta estructura exacta (sin texto extra):');
    sb.writeln('''
{
  "nombre": "Nombre del plato",
  "ingredientes": [
    {"nombre": "tomate", "cantidad": "2", "unidad": "uds"}
  ],
  "nutricion": {
    "calorias": 520,
    "proteinas_g": 35.0,
    "grasas_g": 18.5,
    "carbohidratos_g": 55.0
  },
  "instrucciones": "1. Primer paso.\\n2. Segundo paso.\\n3. Tercer paso.",
  "seguridad_alimentaria": "Consejo de conservación o manipulación segura.",
  "alternativa": "Ingrediente sustituto para alérgenos o preferencias.",
  "tiempo_preparacion": "25 min",
  "dificultad": "Fácil"
}
''');
    sb.writeln('Reglas:');
    sb.writeln('- La receta debe ser realista, equilibrada y sabrosa.');
    sb.writeln('- Incluye valores nutricionales estimados realistas.');
    sb.writeln('- Responde SOLO con el JSON.');

    return await _callGemini(sb.toString());
  }

  /// Envía una pregunta libre al chef IA y devuelve texto plano (Markdown).
  Future<String?> fetchRespuestaLibre(String pregunta) async {
    final sb = StringBuffer();
    sb.writeln('Eres un chef nutricionista profesional y experto en seguridad alimentaria.');
    sb.writeln('Responde de forma clara, concisa y útil.');
    sb.writeln('Usa formato Markdown con negritas, listas y emojis cuando sea útil.');
    sb.writeln('Si la pregunta no tiene relación con cocina, alimentación o nutrición, '
        'indica amablemente que solo puedes ayudar con temas culinarios.');
    sb.writeln();
    sb.writeln('Pregunta del usuario:');
    sb.writeln(pregunta);

    return await _callGeminiTexto(sb.toString());
  }

  /// Envía un prompt a Gemini y devuelve la respuesta como texto plano.
  Future<String?> _callGeminiTexto(String prompt) async {
    return await _callGeminiRaw(prompt, forceJson: false) as String?;
  }

  /// Capa interna unificada. Si [forceJson] es true devuelve Map, si no, String.
  Future<dynamic> _callGeminiRaw(String prompt, {required bool forceJson}) async {
    // Verificación temprana de la API key
    if (_apiKey.isEmpty) {
      throw Exception(
        'API key no configurada. Crea un fichero .env en la raíz del proyecto con:\nGEMINI_API_KEY=tu_clave_aqui',
      );
    }

    try {
      // Cuerpo de la petición según la especificación de Gemini
      // Configuración de generación
      final genConfig = <String, dynamic>{
        'temperature': 0.7,
        'topP': 0.95,
        'maxOutputTokens': 16384,
      };
      if (forceJson) {
        genConfig['responseMimeType'] = 'application/json';
      }

      final body = jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': genConfig,
      });

      // Petición POST a la API con un solo reintento si hay 429 (rate limit)
      http.Response response = await http.post(
        _endpoint,
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      // Si la API devuelve 429, esperar 30 s y reintentar UNA sola vez
      if (response.statusCode == 429) {
        await Future.delayed(const Duration(seconds: 30));
        response = await http.post(
          _endpoint,
          headers: {'Content-Type': 'application/json'},
          body: body,
        );
      }

      // Si sigue devolviendo 429, dar un mensaje claro al usuario
      if (response.statusCode == 429) {
        throw Exception(
          'Cuota de la API agotada. Espera 1 minuto e inténtalo de nuevo.',
        );
      }

      if (response.statusCode == 200) {
        // Parsear la respuesta de Gemini
        dev.log('── Respuesta HTTP 200 recibida ──', name: 'GeminiService');
        dev.log('Body (primeros 500 chars): ${response.body.substring(0, response.body.length > 500 ? 500 : response.body.length)}', name: 'GeminiService');
        final Map<String, dynamic> data = jsonDecode(response.body);

        // Extraer el texto generado por el modelo.
        // Gemini 2.5 Flash es un modelo "thinking" que puede devolver
        // varias parts: unas con "thought:true" (razonamiento interno)
        // y otras con la respuesta final. Solo nos interesa la respuesta.
        final List<dynamic> parts =
            data['candidates'][0]['content']['parts'] as List<dynamic>;

        dev.log('Número de parts: ${parts.length}', name: 'GeminiService');
        for (int j = 0; j < parts.length; j++) {
          final p = parts[j] as Map<String, dynamic>;
          final isThought = p['thought'] == true;
          final preview = (p['text'] as String? ?? '').substring(0, (p['text'] as String? ?? '').length > 120 ? 120 : (p['text'] as String? ?? '').length);
          dev.log('  Part[$j] thought=$isThought preview: $preview', name: 'GeminiService');
        }

        String? textoGenerado;
        // Recorrer las parts desde la última (la respuesta real),
        // ignorando las que son "thought" (razonamiento interno).
        for (int i = parts.length - 1; i >= 0; i--) {
          final part = parts[i] as Map<String, dynamic>;
          // Saltar parts de pensamiento
          if (part['thought'] == true) continue;
          final t = part['text'] as String?;
          if (t != null && t.trim().isNotEmpty) {
            textoGenerado = t.trim();
            break;
          }
        }

        if (textoGenerado == null) {
          throw Exception(
            'La IA no devolvió texto. Respuesta: ${parts.last}',
          );
        }

        // Comprobar si la respuesta fue truncada (finishReason != STOP)
        final String finishReason =
            (data['candidates'][0]['finishReason'] as String?) ?? 'UNKNOWN';
        dev.log('finishReason: $finishReason', name: 'GeminiService');

        if (finishReason == 'MAX_TOKENS') {
          throw Exception(
            'La respuesta de la IA fue truncada (se quedó sin tokens). '
            'Inténtalo de nuevo.',
          );
        }

        dev.log('Texto crudo seleccionado (primeros 300 chars): ${textoGenerado.substring(0, textoGenerado.length > 300 ? 300 : textoGenerado.length)}', name: 'GeminiService');

        // Si no se pide JSON, devolver el texto tal cual
        if (!forceJson) {
          return textoGenerado;
        }

        // Limpiar posible envoltura markdown (```json ... ```)
        textoGenerado = _limpiarJson(textoGenerado);
        dev.log('Texto limpio (primeros 300 chars): ${textoGenerado.substring(0, textoGenerado.length > 300 ? 300 : textoGenerado.length)}', name: 'GeminiService');

        // Convertir el texto JSON del modelo a un Map de Dart
        final Map<String, dynamic> menu;
        try {
          menu = jsonDecode(textoGenerado) as Map<String, dynamic>;
        } catch (e) {
          dev.log('ERROR jsonDecode: $e', name: 'GeminiService', error: e);
          dev.log('Texto completo que falló:\n$textoGenerado', name: 'GeminiService');
          throw Exception(
            'La respuesta de la IA se cortó y el JSON está incompleto. '
            'Inténtalo de nuevo.',
          );
        }

        return menu;
      } else {
        // Error HTTP – mostrar código y cuerpo para depuración
        throw Exception(
          'Error ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e, stack) {
      dev.log('ERROR en _callGeminiRaw: $e', name: 'GeminiService', error: e, stackTrace: stack);
      rethrow;
    }
  }

  /// Elimina envolturas de markdown (```json ... ```) u otros
  /// caracteres no-JSON que el modelo pueda añadir.
  static String _limpiarJson(String texto) {
    var limpio = texto.trim();

    // Quitar bloques de código markdown: ```json\n...\n```
    final regexBloque = RegExp(r'^```(?:json)?\s*\n?([\s\S]*?)\n?\s*```$');
    final match = regexBloque.firstMatch(limpio);
    if (match != null) {
      limpio = match.group(1)!.trim();
    }

    // Si aún no empieza con { o [, intentar encontrar el primer { o [
    if (!limpio.startsWith('{') && !limpio.startsWith('[')) {
      final inicio = limpio.indexOf('{');
      if (inicio != -1) {
        limpio = limpio.substring(inicio);
      }
    }

    return limpio;
  }
}
