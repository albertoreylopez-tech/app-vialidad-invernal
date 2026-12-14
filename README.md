# ❄️ Vialidad Invernal — Previsión Térmica de Firme y Alertas en Carretera (`v.6.0.2`)

Aplicación multiplataforma (**Web / PWA instalable y Android APK**) diseñada para la vigilancia meteorológica de sectores de conservación de carreteras, estimación nocturna de temperatura de pavimento ($T_{\text{firme}}$), detección de riesgo de hielo/escarcha/nieve y toma de decisiones sobre tratamientos preventivos con fundentes.

---

## 🚀 Acceso e instalación inmediata

### Opción recomendada: Aplicación Web Instalable (PWA — Android, iPhone y PC)
* **URL directa:** [https://albertoreylopez-tech.github.io/app-vialidad-invernal/](https://albertoreylopez-tech.github.io/app-vialidad-invernal/)

Funciona a pantalla completa con su propio icono personalizado, sin avisos de seguridad y **con actualización automática transparente** cada vez que se publica una mejora:
* **En Android (Google Chrome):** Abre el enlace, pulsa el aviso inferior **«Instalar aplicación»** (o toca el menú **⋮** arriba a la derecha → **«Instalar y crear acceso directo»** / **«Añadir a pantalla de inicio»** → **«Instalar»**).
* **En iPhone / iPad (Safari):** Abre el enlace en Safari, pulsa el botón **Compartir** (cuadrado con flecha hacia arriba) → **«Añadir a pantalla de inicio»** → **«Añadir»**.

### Opción clásica: Instalador nativo Android (`.apk`)
* **Descarga de versiones:** [GitHub Releases](https://github.com/albertoreylopez-tech/app-vialidad-invernal/releases) (desplegable *Assets* de la última versión).

---

## 🧠 Capacidades técnicas principales

1. **Modelo físico de temperatura de pavimento ($T_{\text{firme}}$):**
   * Calcula el enfriamiento radiativo nocturno de la calzada por debajo de la temperatura oficial del aire a 2 m.
   * Aplica frenos atmosféricos dinámicos hora a hora según **nubosidad baja** (efecto manta infrarroja) y **velocidad del viento** (mezcla turbulenta).
2. **Caracterización microclimática por punto de ruta:**
   * Diferencia entre **calzada normal** (con inercia geotérmica) y **estructuras / puentes / viaductos** (enfriamiento acelerado por ambas caras).
   * Permite marcar condicionantes combinables de **vaguada / fondo de valle** (embolsamiento de aire frío) y **umbría** (penalización térmica y ampliación automática de la ventana de vigilancia tras el amanecer).
3. **Cruce termodinámico de humedad, lluvia previa y escarcha:**
   * Cálculo horario del **Punto de Escarcha** para detectar formación de hielo negro por deposición directa de vapor sin precipitación.
   * **Memoria hídrica vespertina:** Evalúa la lluvia acumulada en las horas previas de la tarde para alertar de placas por congelación de calzada mojada residual.
   * Detección específica de **nieve**, **lluvia engelante**, **cencellada** y distinción frente a **helada seca sin placa** (para evitar gasto innecesario de fundentes).
4. **Semáforo operativo (🟢 / 🟡 / 🟠 / 🔴) y minigráficas horarias:**
   * Doble curva térmica nocturna (aire vs. firme estimado), umbral de saturación, barras de precipitación, cronograma de fenómenos y recomendación operativa de fundentes.
5. **Gestión e intercambio de itinerarios:**
   * Creación, reordenación y búsqueda geográfica de ubicaciones.
   * Importación y exportación de rutas individuales o copias completas en formato **`.json`** y **`.csv`**.

---

## 📤 Novedades serie `v.6.0` (`v.6.0.2`) — Difusión multicanal «Enviar y/o Descargar Parte»

El sistema de comunicación permite distribuir el parte ejecutivo escrito y las láminas gráficas de alta resolución (1 ficha PNG por ubicación) por **tres vías complementarias**, sin depender de una única plataforma:

1. **Compartir nativo por álbumes (WhatsApp, Correo electrónico, otras Apps):**
   * Envía las fichas PNG y el resumen escrito mediante la bandeja nativa del móvil, generando automáticamente el **asunto del correo**.
   * **Paginación inteligente por álbumes (bloques de hasta 10 fichas):** Permite compartir itinerarios extensos (12, 30 o 50+ ubicaciones) en álbumes correlativos sin recortes ni bloqueos de límite de archivos del navegador móvil, marcando visualmente con `✅` cada álbum enviado.
   * Incluye opción auxiliar de guardado directo para navegadores de escritorio (PC).
2. **Descarga directa al dispositivo y Corta-Pega:**
   * Guarda todas las fichas en el teléfono u ordenador con nomenclatura trazable y biunívoca congelada por lote: `AAAAMMDDHHMM_recXX_ubYY.png` (fecha/hora de generación, número de recorrido y orden de ubicación).
   * Escritura secuencial temporizada para garantizar la ordenación cronológica exacta en la galería de imágenes de Android (*MediaStore*).
   * Botón directo para copiar el parte íntegro al portapapeles de un toque.
3. **Envío automático a Canal/Grupo de Telegram (opcional):**
   * Integración directa mediante Bot API con división automática en álbumes y bloques de texto para equipos que trabajen con canales automatizados de guardia.

---

## 👤 Autoría
Desarrollado por **Alberto Rey López** mediante arquitectura Flutter multiplataforma y despliegue automatizado CI/CD en GitHub Actions.
