# Portapapeles para macOS

Gestor de historial de copiado ligero, moderno y nativo para macOS, desarrollado con **Swift**, **SwiftUI** y **SwiftData**. Diseñado para maximizar la productividad diaria manteniendo un consumo mínimo de recursos del sistema.

---

## Características

- **Acceso rápido y global:** Atajo de teclado configurable (`⌘⇧V` por defecto) para abrir la ventana flotante sobre cualquier aplicación activa.
- **Historial dual (Texto e Imágenes):** Guarda, filtra (`Todo`, `Texto`, `Imágenes`, `Fijados`) y deduplica fragmentos de texto e imágenes copiadas.
- **Elementos fijados (Pin) y Vista previa:** Fija textos o imágenes frecuentes para conservarlos siempre disponibles y abre su vista previa completa con contador de caracteres antes de pegar.
- **Pegado automático y atajos `⌘1`–`⌘9`:** Navega con teclado (`↑`/`↓`, `Enter`, `Esc`) o pega al instante los primeros 9 elementos con `⌘1`–`⌘9`.
- **Almacenamiento local seguro:** Toda la información se persiste localmente mediante **SwiftData**, respetando tipos confidenciales de gestores de contraseñas (`ConcealedType` / `1Password`).
- **Optimización de memoria:** Renderizado fluido mediante caché en memoria (`NSCache`) para miniaturas de imágenes y compresión automática.
- **Barra de menú (`MenuBarExtra`) y Ajustes:** Control rápido para pausar/reanudar el monitoreo (Modo incógnito), inicio automático al iniciar sesión (`SMAppService`), límite configurable de historial y verificación de permisos de Accesibilidad.

---

## Arquitectura y Tecnologías

El proyecto fue desarrollado bajo una arquitectura modular en Swift, aprovechando las APIs nativas de Apple:

- **Lenguaje:** Swift
- **Interfaz de usuario:** SwiftUI & AppKit (`NSPanel`, `NSHostingController`)
- **Persistencia:** SwiftData (`@Model`, `ModelContainer`)
- **Integración con el sistema:** `NSPasteboard`, `CoreGraphics` (`CGEvent`), `ServiceManagement` (`SMAppService`)
- **Atajos globales:** [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)

---

## Requisitos

- macOS 14.0 (Sonoma) o superior.
- Xcode 15.0 o superior (si vas a compilar desde el código fuente).

---

## Cómo instalarla y probarla en tu Mac

### Opción 1: Instalar directamente en `/Applications` desde la terminal (Recomendada)

Si tienes Xcode instalado, puedes compilar la versión **Release** e instalarla en tu carpeta de Aplicaciones con estos comandos:

```bash
# 1. Clonar el repositorio
git clone https://github.com/fredyvaron/portapapeles-macos.git
cd portapapeles-macos

# 2. Compilar la versión Release en una carpeta temporal
xcodebuild -project Portapapeles.xcodeproj \
  -scheme Portapapeles \
  -configuration Release \
  -derivedDataPath ./build \
  build

# 3. Copiar la app a /Applications y limpiarla del directorio temporal
cp -R ./build/Build/Products/Release/Portapapeles.app /Applications/
rm -rf ./build

# 4. Abrir la aplicación
open /Applications/Portapapeles.app
```

### Opción 2: Ejecutar desde Xcode

1. Clona el repositorio y abre el proyecto:
   ```bash
   git clone https://github.com/fredyvaron/portapapeles-macos.git
   cd portapapeles-macos
   open Portapapeles.xcodeproj
   ```
2. Selecciona **My Mac** como destino de ejecución y presiona `⌘ + R` para probarla en vivo.
3. Si quieres conservarla instalada: ve a **Product > Build For > Profiling** (o compila en *Release*), luego abre **Product > Show Build Folder in Finder**, entra a `Products/Release/` y arrastra `Portapapeles.app` hacia tu carpeta **Aplicaciones**.

> **Nota sobre seguridad en macOS (si descargas el `.app` compilado):**  
> Como la app se distribuye de forma abierta sin firma de pago de Apple Developer, si macOS muestra un aviso al abrirla por primera vez, ve a **Configuración del Sistema > Privacidad y seguridad** y haz clic en **Abrir de todos modos** (o ejecuta `xattr -cr /Applications/Portapapeles.app`).

---

## Configuración inicial tras abrir la app

1. **Ubica el ícono en la barra de menú:** Verás un ícono de portapapeles en la barra superior de macOS (junto al reloj).
2. **Abre el historial:** Presiona **`⌘ + Shift + V`** desde cualquier aplicación (puedes cambiar este atajo haciendo clic en el ícono de engranaje **⚙️ > Ajustes**).
3. **Activa el permiso de Accesibilidad (para pegado automático):**
   - La primera vez que selecciones un elemento para pegar, o desde **Ajustes (⚙️) > Permisos de Accesibilidad > Abrir Ajustes**, habilita **Portapapeles** en *Configuración del Sistema > Privacidad y seguridad > Accesibilidad*.
4. **Inicio automático (opcional):** En **Ajustes (⚙️)** puedes activar **Abrir al iniciar sesión** para tener tu historial disponible siempre que enciendas tu Mac.

---

## Uso rápido

| Acción | Atajo / Gesto |
| :--- | :--- |
| Abrir o cerrar historial | `⌘⇧V` (configurable) |
| Navegar entre elementos | `↑` / `↓` |
| Pegar elemento seleccionado | `Enter` o clic |
| Pegado instantáneo | `⌘1` – `⌘9` |
| Fijar o previsualizar completo | Íconos `📌` / `👁️` o clic derecho |
| Pausar historial (Modo incógnito) | Botón **Pausar** en la parte inferior |

---

## Licencia

Este proyecto está bajo la Licencia MIT. Consulta el archivo [LICENSE](LICENSE) para más detalles.
