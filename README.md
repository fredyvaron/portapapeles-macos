# Portapapeles para macOS

Gestor de historial de copiado ligero, moderno y nativo para macOS, desarrollado con **Swift**, **SwiftUI** y **SwiftData**. Diseñado para maximizar la productividad diaria manteniendo un consumo mínimo de recursos del sistema.

---

## Características

- **Acceso rápido y global:** Atajo de teclado configurable para abrir la ventana flotante sobre cualquier aplicación activa.
- **Historial dual (Texto e Imágenes):** Guarda y organiza fragmentos de texto enriquecido e imágenes copiadas.
- **Pegado automático asistido:** Al seleccionar un elemento de la lista, se envía directamente al campo de texto de la aplicación en uso.
- **Almacenamiento local seguro:** Toda la información se persiste localmente en el equipo mediante **SwiftData**, sin conexiones a servidores externos ni envío de datos a la red.
- **Optimización de memoria:** Renderizado fluido mediante caché en memoria (`NSCache`) para miniaturas de imágenes.
- **Barra de menú (`MenuBarExtra`):** Control rápido para pausar o reanudar el guardado de historial cuando lo necesites.

---

## Arquitectura y Tecnologías

El proyecto fue desarrollado bajo una arquitectura modular en Swift, aprovechando las APIs más recientes de Apple:

- **Lenguaje:** Swift 5.9+
- **Interfaz de usuario:** SwiftUI & AppKit (`NSPanel`, `NSHostingController`)
- **Persistencia:** SwiftData (`@Model`, `ModelContainer`)
- **Integración con el sistema:** `NSPasteboard`, `CoreGraphics` para eventos de pegado
- **Atajos globales:** [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)

---

## Requisitos de Ejecución

- macOS 14.0 (Sonoma) o superior.
- Xcode 15.0 o superior.
- **Permisos del sistema:** La función de pegado automático requiere otorgar permisos de **Accesibilidad** a la aplicación en *Ajustes del Sistema > Privacidad y Seguridad > Accesibilidad*.

---

## Instalación y Compilación

1. Clona este repositorio:
   ```bash
   git clone https://github.com/fredyalbertovaron/portapapeles-macos.git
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
