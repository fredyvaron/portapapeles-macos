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

## Requisitos de Ejecución

- macOS 14.0 (Sonoma) o superior.
- Xcode 15.0 o superior.
- **Permisos del sistema:** La función de pegado automático requiere otorgar permisos de **Accesibilidad** a la aplicación en *Configuración del Sistema > Privacidad y seguridad > Accesibilidad* (con acceso directo desde Ajustes de la app).

---

## Instalación y Compilación

1. Clona este repositorio:
   ```bash
   git clone https://github.com/fredyvaron/portapapeles-macos.git
   cd portapapeles-macos
   ```
2. Abre el proyecto en Xcode:
   ```bash
   open Portapapeles.xcodeproj
   ```
3. Selecciona tu Mac como destino de ejecución y presiona `Cmd + R` para compilar y ejecutar.

---

## Licencia

Este proyecto está bajo la Licencia MIT. Consulta el archivo [LICENSE](LICENSE) para más detalles.
