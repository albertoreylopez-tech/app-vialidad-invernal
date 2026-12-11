# ❄️ Vialidad Invernal (v5.0)

Aplicación móvil desarrollada en **Flutter (Dart)** como sistema físico de apoyo a la decisión operativa para equipos de conservación de carreteras, vialidad invernal y optimización de fundentes.

Permite supervisar previsiones meteorológicas hiperlocales por coordenadas exactas en cada punto de un sector, estimar la **temperatura real de la superficie del pavimento ($T_{\text{firme}}$)** según su tipología constructiva y microclimática, distinguir entre **heladas secas sin riesgo deslizante** y **placas de hielo por humedad o lluvia previa**, y emitir partes técnicos de alta nitidez listos para **Telegram** (y reenvío directo a WhatsApp).

> **Proyecto educativo y técnico:** Esta aplicación ha sido diseñada y evolucionada mediante programación asistida por Inteligencia Artificial como caso de estudio abierto sobre la creación de herramientas reales de ingeniería de conservación de carreteras.

---

## 🚀 Funcionalidades principales (v5.0)

* **Consulta agrupada anti-saturación:** Descarga en una única petición HTTP a [Open-Meteo](https://open-meteo.com/) (modelos de alta resolución ECMWF, DWD y AEMET) todas las ubicaciones del sector (`past_days=1` + predicción horaria), evitando bloqueos por ráfaga (`HTTP 429`).
* **Tipología combinable de emplazamiento:** Al crear o editar (`✏️`) cada punto del recorrido se define su comportamiento térmico:
  * **Soporte principal:** `🛣️ Calzada normal` (amortiguada por la inercia térmica del terreno) o `🌉 Estructura` (puente, viaducto o paso superior expuesto por ambas caras).
  * **Microclima local (acumulables):** `🏔️ Isla fría — Vaguada` (embolsamiento nocturno de aire frío) y `🌑 Isla fría — Umbría` (menor insolación diurna y `+1 h` extra de vigilancia tras el amanecer).
* **Motor físico de pavimento y punto de escarcha:**
  * Calcula hora a hora la **Temperatura Estimada de Firme ($T_{\text{firme}}$)** modulando el enfriamiento radiativo según la **nubosidad baja** y el **viento medio sostenido** (con tope máximo acumulado configurable, recomendado en `3.0 °C`).
  * Calcula el **Punto de Escarcha sobre hielo ($T_f$)** bajo cero y evalúa la **calzada mojada** tanto por lluvia en la tarde previa (6 h antes del inicio nocturno) como por precipitación nocturna sin evaporación solar.
* **Ventana temporal dinámica:** Analiza la franja nocturna configurada (recomendado `22:00` a `09:00 h`). Si se detecta **nieve, lluvia engelante o cencellada** desde el momento de actualizar el parte antes del inicio nocturno, la ventana y la gráfica se adelantan automáticamente a la hora actual.
* **Semáforo inteligente y recomendación de fundentes:**
  * **🔴 Rojo:** Nieve, lluvia engelante, cencellada o helada con agua/escarcha con $T_{\text{firme}} < -5.0\text{ }^\circ\text{C}$ (advirtiendo de la menor rapidez del $\text{NaCl}$ solo y sugiriendo valorar mezcla con $\text{CaCl}_2$).
  * **🟠 Naranja:** Riesgo real de placa deslizante o escarcha ($-5.0\text{ }^\circ\text{C} \le T_{\text{firme}} \le 0.0\text{ }^\circ\text{C}$ con calzada mojada o condensación activa), diferenciando cuándo basta un **preventivo selectivo en estructuras/islas frías** frente a un **preventivo general con $\text{NaCl}$ / salmuera**.
  * **🟡 Amarillo:** Distingue entre **Precaución por humedad** ($0 < T_{\text{firme}} \le 2.0\text{ }^\circ\text{C}$ húmedo) y **Helada seca pura** ($T_{\text{firme}} \le 0.0\text{ }^\circ\text{C}$ sin lluvia previa ni condensación), evitando falsas alarmas de salida y ahorrando fundente cuando el asfalto conserva buen agarre.
  * **🟢 Verde:** $T_{\text{firme}} > 2.0\text{ }^\circ\text{C}$ sin fenómenos adversos.
* **Infografías individuales con minigráfica de doble curva:**
  * Genera **1 lámina PNG independiente por ubicación** (cabecera completa en Pág. 1 y pie compacto en Pág. 2..N).
  * Incluye **curva gruesa azul ($T_{\text{aire}}$)**, **curva gruesa negra ($T_{\text{firme}}$)**, escala ampliada de HR (`80%–100%`), barras de lluvia/nieve y banda cian inferior de presencia de agua/escarcha en firme.
* **Gestión avanzada de rutas y modo Offline:** Edición completa, reordenación, importación/exportación en `.csv` (con 4.ª columna de tipo de terreno retrocompatible con CSV de 3 columnas) y `.json`, además de caché local de emergencia sin conexión.

---

## 💡 Recomendación operativa para configurar itinerarios

Para exprimir al máximo la discriminación térmica de la v5.0 en llanura y media montaña, se recomienda **incluir los puentes o viaductos cercanos a las poblaciones principales**, o incluso **duplicar un punto de control clave** (dando de alta uno como *Calzada normal* y otro como *Estructura*). De un solo vistazo en el parte sabrás qué noches exigen tratar únicamente tableros de puentes y puntos singulares y qué noches requieren extender preventivo en toda la red.

---

## 🛠️ Arquitectura del proyecto

```text
lib/
├── main.dart               # Interfaz principal, Configuración física v5.0, Gestor de Itinerarios y renderizado seguro de láminas
├── modelos.dart            # Modelos de datos (ConfiguracionVialidad, PuntoRuta con tipología, PrediccionPunto)
├── servicio_clima.dart     # Petición agrupada a Open-Meteo, motor físico de Tfirme, punto de escarcha y matriz de alertas
├── grafica_clima.dart      # Minigráfica vectorial CustomPainter (doble curva Aire/Firme, escala HR semi-fija y precipitaciones)
├── servicio_telegram.dart  # Envío de álbumes ordenados con control anti-429, bloques de texto y copias de seguridad
└── pantalla_ayuda.dart     # Guía operativa integrada en la aplicación

📦 Compilación del APK
El repositorio compila automáticamente el instalador Android (app-release.apk) en la nube mediante GitHub Actions en cada push a la rama main:

Realiza un fork o clona este repositorio.

Accede a la pestaña Actions en GitHub y selecciona la última ejecución completada.

Descarga el archivo app-vialidad-release desde la sección Artifacts.

Para compilarlo en local con el SDK de Flutter instalado:

flutter pub get
flutter build apk --release
```

⚠️ Aviso operativo
Esta aplicación es una herramienta de apoyo a la decisión basada en modelos meteorológicos numéricos y estimación termodinámica superficial; no sustituye a los avisos oficiales de AEMET, a sensores RWIS instalados en calzada ni a la inspección directa en carretera.

**PLUS**: versión web móvil implementada (se guardan las ubicaciones de los recorridos y los parámetros de configuración, incluidas las claves de Telegram, en el almacenamiento local del teléfono (Android Chrome). URL: https://albertoreylopez-tech.github.io/app-vialidad-invernal/

📄 Autoría y licencia
(c) 2026 Alberto Rey López - Jefe Coex AB-01

Distribuido bajo licencia MIT (ver archivo LICENSE). El código fuente es público y puede utilizarse, modificarse y adaptarse libremente citando expresamente al creador de la idea primigenia.

