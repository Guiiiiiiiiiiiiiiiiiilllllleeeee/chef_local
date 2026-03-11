# Chef Local 🍳

Aplicación Flutter para generar menús semanales con IA (Gemini) y gestionar tu despensa y lista de la compra.

## Funcionalidades

- **Menú Semanal** – Genera un plan de comidas (almuerzo + cena) con IA, incluyendo ingredientes con cantidades exactas e instrucciones de cocina.
- **Lista de la Compra** – Los ingredientes del menú se añaden automáticamente. Marca los que compres y finaliza para moverlos a la despensa.
- **Despensa** – Inventario de lo que ya tienes en casa.
- **Ajustes** – Personaliza el menú según tu edad, peso e indicaciones especiales.

## Requisitos

- Flutter SDK `^3.11.0`
- Una API key de [Google AI Studio](https://aistudio.google.com/apikey) (Gemini)

## Instalación

```bash
git clone https://github.com/Guiiiiiiiiiiiiiiiiiilllllleeeee/chef_local.git
cd chef_local
flutter pub get
```

## Configuración

Copia el fichero de ejemplo y añade tu clave API:

```bash
cp .env.example .env
```

Edita `.env` y sustituye `tu_clave_aqui` por tu API key de Gemini.

## Ejecución

```bash
flutter run
```

Para compilar un APK:

```bash
flutter build apk
```

## Estructura del proyecto

```
lib/
├── main.dart                  # Punto de entrada + navegación
├── screens/
│   ├── home_screen.dart       # Menú semanal
│   ├── inventory_screen.dart  # Despensa
│   ├── shopping_screen.dart   # Lista de la compra
│   ├── assistant_screen.dart  # Asistente IA
│   └── settings_screen.dart   # Configuración del usuario
└── services/
    ├── database_helper.dart   # SQLite (sqflite)
    └── gemini_service.dart    # Conexión con Gemini API
```

## Licencia

MIT
