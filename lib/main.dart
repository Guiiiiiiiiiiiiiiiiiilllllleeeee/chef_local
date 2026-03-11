import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

// Importa las pantallas desde sus propios archivos
import 'screens/home_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/shopping_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/assistant_screen.dart';

// ─────────────────────────────────────────────
// Punto de entrada de la aplicación Chef Local
// ─────────────────────────────────────────────
void main() async {
  // Asegurar que el binding esté listo antes de configurar la BD
  WidgetsFlutterBinding.ensureInitialized();

  // Cargar variables de entorno desde .env
  await dotenv.load(fileName: '.env');

  // Inicializar sqflite según la plataforma
  if (kIsWeb) {
    // Web: usa IndexedDB/WASM como backend (persistente entre sesiones)
    databaseFactory = databaseFactoryFfiWeb;
  } else if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    // Desktop: usa FFI nativo
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  // Android/iOS: sqflite funciona sin configuración extra

  runApp(const ChefLocalApp());
}

/// Widget raíz: configura Material 3 con tema verde esmeralda.
class ChefLocalApp extends StatelessWidget {
  const ChefLocalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chef Local',
      debugShowCheckedModeBanner: false,

      // Tema claro – Material 3 con color semilla verde esmeralda
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2E7D32), // verde esmeralda
        brightness: Brightness.light,
      ),

      // Tema oscuro automático
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2E7D32),
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,

      home: const HomeScreen(),
    );
  }
}

// ═══════════════════════════════════════════════
//  PANTALLA PRINCIPAL – Scaffold + BottomNavBar
// ═══════════════════════════════════════════════

/// Controla la navegación entre las 5 pestañas.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Índice de la pestaña activa
  int _currentIndex = 0;

  // Pantallas asociadas a cada pestaña
  static final List<Widget> _screens = <Widget>[
    const MenuScreen(),
    const DespensaScreen(),
    const CompraScreen(),
    const AssistantScreen(),
    const SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Muestra la pantalla correspondiente a la pestaña seleccionada
      body: _screens[_currentIndex],

      // Barra de navegación inferior con 3 destinos
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (int index) {
          setState(() => _currentIndex = index);
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Menú',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Despensa',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Compra',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Chef IA',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════
//  PESTAÑA 1 – Menú
//  → Movido a lib/screens/home_screen.dart
// ═══════════════════════════════════════════════

// ═══════════════════════════════════════════════
//  PESTAÑA 2 – Despensa
//  → Movido a lib/screens/inventory_screen.dart
// ═══════════════════════════════════════════════

// ═══════════════════════════════════════════════
//  PESTAÑA 3 – Compra
//  → Movido a lib/screens/shopping_screen.dart
// ═══════════════════════════════════════════════
