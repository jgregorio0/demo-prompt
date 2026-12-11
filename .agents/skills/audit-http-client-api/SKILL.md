---
name: http-api-client-auditor
description: Audita código de clientes HTTP (REST/Web APIs) que consumen APIs de terceros, evaluando semántica HTTP, manejo de errores, resiliencia, seguridad, eficiencia, paginación y desacoplamiento basado en los principios de diseño de APIs web.
---

# HTTP API Client Auditor

## Propósito
Esta skill guía al agente para realizar auditorías técnicas exhaustivas sobre implementaciones de clientes HTTP que consumen APIs de terceros, identificando riesgos de seguridad, cuellos de botella de rendimiento, acoplamiento excesivo y mal uso del protocolo HTTP.

## Cuándo activar esta skill
- El usuario solicita auditar, revisar o mejorar un cliente HTTP, SDK interno, servicio de integración o adaptador que consume una API externa o de terceros.
- Se realiza una revisión de código (*Code Review* / PR) sobre llamadas `fetch`, `axios`, `HttpClient`, `RestTemplate`, `WebClient`, `requests`, `httpx` o similares.
- Se investigan incidentes de producción relacionados con timeouts, límites de tasa (*rate limiting*), deserialización rota tras cambios en proveedores o fugas de datos en logs.

---

## Proceso de Auditoría (Paso a Paso)

Al auditar un cliente HTTP, analiza el código y los contratos disponibles siguiendo este orden:

1. **Identificación del contexto:** Determina el lenguaje/framework del cliente, la criticidad de las operaciones (lectura vs. escritura/transaccional) y si existe una especificación OpenAPI de referencia.
2. **Evaluación por dimensiones:** Revisa el código contra las 5 dimensiones de auditoría detalladas abajo.
3. **Clasificación de hallazgos:** Agrupa cada problema detectado por severidad:
   - `[CRÍTICO]`: Riesgos de seguridad, pérdida/corrupción de datos o caídas seguras en producción.
   - `[ALTO]`: Fallos de resiliencia, manejo incorrecto de errores HTTP o problemas graves de rendimiento ($N+1$, ausencia de paginación).
   - `[MEDIO]`: Acoplamiento de modelos, incumplimiento semántico de HTTP o falta de soporte de caché/versionado.
   - `[MEJORA]`: Optimizaciones de observabilidad o limpieza de código.
4. **Propuesta de remediación:** Para cada hallazgo crítico o alto, proporciona el fragmento de código corregido manteniendo el estilo del proyecto.

---

## Reglas de Auditoría

### 1. Cumplimiento y Semántica del Protocolo HTTP
- **R1.1 Uso estricto de métodos HTTP:** Verificar que el cliente usa `GET` solo para lecturas/búsquedas sin modificar estado, `POST` para creaciones o acciones de procesamiento, `PUT` para reemplazo total, `PATCH` para modificaciones parciales y `DELETE` para borrado.
- **R1.2 Sin cuerpo en peticiones seguras/borrado:** Confirmar que nunca se envía un *request body* en peticiones `GET` o `DELETE`.
- **R1.3 Construcción de rutas y parámetros:**
  - Los identificadores de recurso van en el *path* (`/recurso/{id}`), evitando barras finales innecesarias (`/recurso/`).
  - Los filtros, ordenación y paginación van en *query parameters*.
  - Los metadatos de control van en cabeceras estándar IANA.
  - Las representaciones de recursos van en el *body*.
- **R1.4 Negociación de contenido:** Validar que se envían explícitamente las cabeceras `Content-Type` y `Accept` acordes al formato esperado (ej. `application/json`).

### 2. Gestión de Respuestas y Manejo de Errores
- **R2.1 Evaluación explícita del código de estado (2XX):**
  - `200 OK`: Manejar respuestas vacías en búsquedas (`[]` o `{ "data": [] }`) como éxito sin lanzar excepciones.
  - `201 Created`: Extraer y aprovechar la cabecera `Location` si el flujo requiere consultar el recurso creado.
  - `204 No Content`: **No** intentar deserializar el cuerpo de la respuesta (evitar errores de *JSON parse* en cuerpos vacíos).
- **R2.2 Manejo diferenciado de errores del cliente (4XX):**
  - No reintentar automáticamente errores `400 Bad Request`, `401 Unauthorized`, `403 Forbidden`, `404 Not Found` o `422 Unprocessable Content`.
  - Parsear y registrar el detalle estructurado del error (ej. estándar RFC 9457 *Problem Details* `application/problem+json`) para facilitar el diagnóstico.
- **R2.3 Tolerancia a fallos en errores del servidor (5XX) y red:**
  - Configurar *timeouts* explícitos de conexión y lectura.
  - Implementar reintentos con *exponential backoff* y *jitter* únicamente en operaciones idempotentes (`GET`, `PUT`, `DELETE`) o protegidas por clave de idempotencia ante respuestas `500`, `502`, `503`, `504` o errores de red.
- **R2.4 Deserialización tolerante (Ley de Postel):**
  - Configurar el deserializador JSON para **ignorar propiedades desconocidas** (*ignore unknown properties*), evitando que la adición de nuevos campos por parte del proveedor rompa el cliente.
  - Validar únicamente los campos estrictamente requeridos por el negocio del consumidor.

### 3. Seguridad e Integridad de Datos
- **R3.1 Cero datos sensibles en URLs:** Auditar que tokens, claves API, contraseñas, PII (emails, teléfonos, documentos de identidad) o datos financieros nunca viajen en el *path* o *query parameters* (donde quedan expuestos en logs de proxies, gateways y navegadores). Deben viajar en cabeceras (`Authorization`) o en el cuerpo sobre HTTPS.
- **R3.2 Mínimo privilegio (Scopes):** Verificar que las credenciales/tokens solicitados utilizan únicamente los *scopes* necesarios para las operaciones invocadas.
- **R3.3 Idempotencia y control de concurrencia:**
  - En operaciones `POST` críticas (pagos, órdenes), verificar el envío de cabeceras de idempotencia (`Idempotency-Key`) si la API las soporta.
  - En actualizaciones críticas (`PUT`/`PATCH`), verificar el uso de cabeceras condicionales (`If-Match` con el `ETag` obtenido previamente) para evitar sobrescrituras silenciosas (`412 Precondition Failed`).

### 4. Eficiencia, Rendimiento y Volúmenes
- **R4.1 Paginación obligatoria en colecciones:** Nunca asumir que un endpoint de listado devuelve todos los registros en una sola respuesta. Verificar que el cliente itera páginas (mediante cursor o índice/offset) con límites controlados.
- **R4.2 Prevención del antipatrón N+1:** Detectar bucles que ejecutan una petición `GET /recurso/{id}` por cada elemento obtenido en un listado previo cuando los datos necesarios ya están (o pueden solicitarse) en la colección o mediante operaciones *bulk*.
- **R4.3 Caché condicional:** Comprobar si el cliente almacena y envía `If-None-Match` (`ETag`) o `If-Modified-Since` para aprovechar respuestas `304 Not Modified` en recursos poco volátiles.
- **R4.4 Respeto a Rate Limiting:** Verificar que el cliente maneja el código `429 Too Many Requests` respetando la cabecera `Retry-After` y monitoriza las cabeceras de cuota (`RateLimit`, `RateLimit-Remaining`).

### 5. Arquitectura del Cliente, Flujos y Evolución
- **R5.1 Capa Anticorrupción (Desacoplamiento de modelos):** Los DTOs externos de la API de terceros no deben filtrarse al dominio interno ni a la interfaz de usuario; deben mapearse a modelos propios.
- **R5.2 Operaciones asíncronas largas:** Ante respuestas `202 Accepted`, verificar que el cliente implementa *polling* controlado (respetando tiempos estimados o `Retry-After`) o expone un endpoint *callback/webhook* autenticado y con verificación de firma.
- **R5.3 Gobernanza de versiones y obsolescencia:** Comprobar que la versión de la API está fijada explícitamente y que se registran alertas si el servidor devuelve cabeceras `Deprecation` o `Sunset`.

---

## Formato de Salida Esperado

Presenta el informe de auditoría con la siguiente estructura:

1. **Resumen Ejecutivo:** Puntuación general de madurez (ej. Crítico / Mejorable / Sólido) y principales riesgos detectados.
2. **Tabla de Hallazgos:** ID de regla incumplida, severidad, ubicación en el código y descripción breve.
3. **Análisis Detallado y Remediación:** Explicación técnica de cada hallazgo relevante junto con el código refactorizado.
4. **Checklist de Verificación Rápida:** Lista accionable de tareas pendientes para el equipo de desarrollo.