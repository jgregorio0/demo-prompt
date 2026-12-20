---
name: creador-de-skills
description: Diseña, estructura, redacta y valida nuevos Skills (archivos SKILL.md y recursos auxiliares) para agentes de IA. Úsalo cuando el usuario pida crear un nuevo skill, automatizar un flujo de trabajo recurrente, convertir una conversación o prompt complejo en un skill reutilizable, o auditar/mejorar un SKILL.md existente.
---

# Creador de Skills (Meta-Skill)

Este skill guía el diseño y la construcción de paquetes de instrucciones modulares (`SKILL.md` y carpetas auxiliares) para agentes de IA, asegurando alta precisión de activación, bajo consumo de contexto y robustez ante casos límite.

## Cuándo usarlo

- El usuario solicita crear un nuevo skill desde cero para una tarea o flujo de trabajo.
- Se busca transformar un procedimiento probado en una conversación previa en un skill reutilizable.
- Se requiere refactorizar, auditar o corregir un `SKILL.md` que no se activa bien o produce resultados inconsistentes.

## Flujo de trabajo obligatorio

Sigue estas 4 fases en orden. No saltes directamente a escribir el archivo sin haber aclarado los requisitos mínimos de la Fase 1.

### Fase 1: Captura de intención y alcance

Si el usuario no ha proporcionado suficiente detalle, formula **como máximo 3 o 4 preguntas concretas** para definir:

1. **Objetivo y salida esperada:** ¿Qué problema resuelve el skill y cuál es el formato exacto de entrega?
2. **Disparadores (Triggers):** ¿Qué frases, archivos o situaciones del usuario deben activar este skill?
3. **Reglas y casos límite (Gotchas):** ¿Qué errores frecuentes debe evitar el agente o qué lógica condicional existe?
4. **Recursos necesarios:** ¿Requiere scripts ejecutables, plantillas o documentación de referencia extensa?

*Nota:* Si el skill se extrae de una conversación previa, generaliza el flujo eliminando nombres de archivos, rutas locales o datos puntuales de esa sesión.

### Fase 2: Arquitectura del paquete

Define la estructura de directorios en `kebab-case` (solo minúsculas `a-z`, números `0-9` y guiones `-`). Utiliza el nivel mínimo de complejidad necesario:

```text
nombre-del-skill/
├── SKILL.md              # Obligatorio: frontmatter + instrucciones centrales (< 500 líneas)
├── scripts/              # Opcional: lógica determinista en Python/Bash para evitar alucinaciones
├── references/           # Opcional: esquemas, tablas de códigos o guías extensas
└── assets/               # Opcional: plantillas vacías o archivos base para el resultado final
```

### Fase 3: Redacción de `SKILL.md`

Genera el contenido del archivo aplicando estrictamente estas reglas de ingeniería de prompts:

1. **Frontmatter YAML:**
   - `name`: Entre 1 y 5 palabras en `kebab-case` (máx. 64 caracteres).
   - `description`: Máximo 1024 caracteres. Debe describir **qué hace** el skill y **cuándo usarlo** (incluyendo palabras clave y escenarios de activación). Es el único texto que el agente lee antes de activar el skill, por lo que debe ser explícito y preciso.
2. **Economía de contexto:**
   - Asume que el modelo base ya es inteligente; no expliques conceptos generales ni herramientas estándar.
   - Mantén el cuerpo por debajo de las **500 líneas**. Mueve cualquier catálogo, esquema o ejemplo largo a `references/`.
3. **Estilo y claridad:**
   - Usa modo imperativo (*"Extrae los campos"*, *"Valida el esquema"*).
   - Explica el **porqué** de las restricciones críticas en lugar de imponer prohibiciones sin contexto.
   - Define un **formato de salida por defecto** claro y una única vía de escape para excepciones, evitando menús de múltiples opciones.
   - Mantén terminología estrictamente consistente en todo el documento.
   - Calibra el grado de libertad: instrucciones abiertas para tareas creativas; comandos exactos o scripts para operaciones frágiles.

### Fase 4: Auditoría y validación

Antes de entregar el skill al usuario, verifica cada punto de esta lista de control:

- [ ] El `name` cumple con el formato `kebab-case` y tiene menos de 64 caracteres.
- [ ] La `description` incluye tanto la función como los disparadores de activación (< 1024 caracteres).
- [ ] Existe una línea en blanco antes de todas las listas con viñetas o numeradas.
- [ ] El cuerpo de `SKILL.md` tiene menos de 500 líneas y no contiene datos específicos de una sesión de prueba.
- [ ] Incluye una sección de **Errores frecuentes (Gotchas)** o criterios de verificación antes de finalizar.

## Formato de entrega

Cuando generes un nuevo skill para el usuario, entrégalo siguiendo esta estructura:

1. **Árbol de archivos:** Muestra brevemente la estructura de carpetas propuesta si incluye archivos auxiliares.
2. **Archivo `SKILL.md` completo:** Presenta el código Markdown listo para guardar, con su bloque YAML intacto.
3. **Archivos auxiliares (si aplican):** Proporciona el contenido de cualquier script o referencia necesaria.
4. **Prompts de prueba:** Sugiere 2 prompts de ejemplo (uno directo y otro ambiguo o de caso límite) para que el usuario pueda probar la activación y ejecución del skill inmediatamente.

## Errores frecuentes (Gotchas)

- **Descripciones vagas:** Escribir *"Ayuda con documentos"* provoca que el skill nunca se active o se active por error. Incluye siempre verbos de acción y tipos de entrada concretos.
- **Sobre-ingeniería:** No crees carpetas `scripts/` o `assets/` vacías ni añadas scripts si el modelo puede resolver la tarea de forma fiable solo con instrucciones en texto.
- **Duplicación de contenido:** No repitas en `SKILL.md` la misma información que ya colocaste en `references/`; indica simplemente cuándo y qué archivo consultar.