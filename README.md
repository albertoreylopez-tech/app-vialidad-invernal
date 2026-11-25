\# ❄️ Vialidad Invernal (v3.0)



Aplicación móvil desarrollada en \*\*Flutter (Dart)\*\* como herramienta de apoyo operativo para equipos de conservación de carreteras y vialidad invernal.



Permite supervisar previsiones meteorológicas hiperlocales por coordenadas exactas en cada ubicación de un sector, detectar fenómenos críticos durante la franja nocturna y de madrugada, y generar partes técnicos listos para su envío por \*\*Telegram\*\* (y reenvío rápido a WhatsApp).



> \*\*Proyecto educativo:\*\* Esta aplicación ha sido diseñada y desarrollada mediante programación asistida por Inteligencia Artificial como caso de estudio abierto sobre la creación de herramientas técnicas reales para conservación de carreteras.



\---



\## 🚀 Funcionalidades principales



\* \*\*Previsión hiperlocal en tiempo real:\*\* Consulta la API pública de \[Open-Meteo](https://open-meteo.com/) (modelos ECMWF, DWD y AEMET) usando latitud y longitud exactas, con fechas y horas en \*\*hora oficial local\*\*.

\* \*\*Franja horaria configurable:\*\* Permite definir la ventana nocturna y de madrugada desde la tarde-noche del día en curso hasta la mañana del día siguiente (por defecto, de `22:00` a `09:00 h`).

\* \*\*Semáforo térmico personalizable:\*\* Clasifica cada ubicación en \*\*Verde\*\*, \*\*Amarillo\*\*, \*\*Naranja\*\* o \*\*Rojo\*\* según tres umbrales de temperatura ajustables en Configuración (por defecto: `2.0 °C`, `0.0 °C` y `-5.0 °C`).

\* \*\*Escaneo completo de fenómenos críticos (Alerta Roja automática):\*\* Recorre todas las horas de la franja configurada buscando \*\*nieve\*\* (con acumulado total), \*\*lluvia engelante\*\* o \*\*cencellada (niebla engelante)\*\*. Si detecta alguno, fuerza el nivel \*\*Rojo\*\* y muestra la ventana horaria envolvente (de primera a última hora afectada), independientemente de la temperatura mínima.

\* \*\*Envío selectivo por Telegram:\*\* Al emitir el parte permite elegir entre:

&#x20; \* \*\*Solo texto:\*\* Resumen ejecutivo con la ubicación más fría y listado completo (recomendado en noches sin alertas).

&#x20; \* \*\*Fotos + texto:\*\* Genera automáticamente láminas gráficas proporcionadas (2 ubicaciones por imagen) en formato álbum junto al parte escrito (recomendado si existen alertas Naranjas o Rojas).

\* \*\*Gestión completa de itinerarios:\*\* Creación de sectores, búsqueda de ubicaciones por nombre o coordenadas, reordenación arrastrando o con flechas, e \*\*Importar / Exportar\*\* copias de seguridad en `.csv`, `.txt` o `.json` (en el dispositivo o vía Telegram).

\* \*\*Modo sin conexión (caché de emergencia):\*\* Si falla la red o el servidor meteorológico, conserva la última previsión descargada indicando el estado `OFFLINE` y el motivo concreto del fallo.



\---



\## 🛠️ Arquitectura del proyecto



```text

lib/

├── main.dart               # Interfaz principal, Ajustes, Ayuda, Gestor de Itinerarios y captura de láminas

├── modelos.dart            # Estructuras de datos (Itinerario, PuntoRuta, ConfiguracionVialidad, PrediccionPunto)

├── servicio\_clima.dart     # Conexión con Open-Meteo, geocodificación, cálculo de mínimas y escaneo de fenómenos

└── servicio\_telegram.dart  # Envío de álbumes de imágenes, mensajes de texto y copias de seguridad vía Bot API

```



\---



\## 📦 Compilación del APK



El repositorio está preparado para compilar el instalador Android (`app-release.apk`) automáticamente en la nube mediante \*\*GitHub Actions\*\* en cada `push` a la rama `main`:



1\. Realiza un \*fork\* o clona este repositorio.

2\. Accede a la pestaña \*\*Actions\*\* en GitHub y ejecuta el flujo de compilación.

3\. Descarga el archivo `app-vialidad-release` desde la sección \*\*Artifacts\*\*.



Para compilarlo en local con el SDK de Flutter instalado:



```bash

flutter pub get

flutter build apk --release

```



\---



\## ⚠️ Aviso operativo



Esta aplicación es una herramienta de apoyo basada en modelos meteorológicos numéricos y \*\*no sustituye a los avisos oficiales de AEMET ni a la vigilancia directa en carretera\*\*.



\---



\## 📄 Autoría y licencia



\*\*(c) 2026 Alberto Rey López - Jefe Coex AB-01\*\*



Distribuido bajo licencia \*\*MIT\*\* (ver archivo \[`LICENSE`](LICENSE)). El código fuente es público y puede utilizarse, modificarse y adaptarse libremente siempre que se cite expresamente al creador de la idea primigenia.

