---
name: changelog
description: Genera, formatea, normaliza o actualiza un archivo CHANGELOG.md siguiendo la especificación oficial de Common Changelog (v1.0.0) sobre repos alojados en GitLab. Usar cuando el usuario pida registrar cambios de versión, redactar notas de lanzamiento (release notes), preparar un bump de versión, escribir o migrar un changelog. No usar para redactar mensajes de commit ni para crear tags o releases en GitLab.
---

# Common Changelog Skill

Esta habilidad crea o mantiene un `CHANGELOG.md` alineado con la especificación
[Common Changelog v1.0.0](https://common-changelog.org/), que es un subconjunto **estricto** de
Keep a Changelog. No mezclar convenciones: Common Changelog tiene solo 4 categorías y no usa
`[Unreleased]` ni tags `[YANKED]`.

## Principios Clave

- **Para humanos:** comunica el impacto del cambio, no el mecanismo. Ordena por importancia y omite
  lo irrelevante.
- **SemVer + orden semántico:** releases ordenados por SemVer, más reciente primero — aunque una
  versión menor se haya publicado después. Debe existir una entrada por **cada release estable**.
- **Imperativo:** cada cambio inicia con un verbo en presente (`Add`, `Fix`, `Bump`, `Deprecate`)
  y es auto-descriptivo (debe entenderse sin leer el encabezado de categoría).
- **Referencias enlazadas:** cada cambio lleva al menos una referencia; toda referencia es un enlace
  Markdown. Preferir el MR; si no hay MR, el commit.
- **Fechas ISO 8601:** `YYYY-MM-DD`, siempre.
- **Idioma:** el del proyecto (ver `AGENTS.md`); si no está definido, el de los commits.

---

## Estructura del Archivo

```markdown
# Changelog

## [2.0.0] - 2026-09-29

_If you are upgrading: please see [`UPGRADING.md`](UPGRADING.md)._

### Changed

- **Breaking:** emit `close` event after `end` ([!194](https://gitlab.com/group/project/-/merge_requests/194)) (Alice)
- Deprecate `oldAuth()` method ([`53bd922`](https://gitlab.com/group/project/-/commit/53bd922))

### Added

- Support filtering entries by name ([!28](https://gitlab.com/group/project/-/merge_requests/28))

### Fixed

- Prevent buffer overflow in `read()` ([#35](https://gitlab.com/group/project/-/issues/35)) (Alice, Henry)

## [1.0.0] - 2026-09-20

_First release._

[2.0.0]: https://gitlab.com/group/project/-/releases/v2.0.0
[1.0.0]: https://gitlab.com/group/project/-/releases/v1.0.0
```

### Reglas de formato

- **Archivo:** se llama `CHANGELOG.md`, empieza con `# Changelog` y después solo contiene releases.
- **Encabezado de release:** `## [VERSION] - FECHA`. La versión es SemVer sin prefijo `v` y debe
  corresponder a un git tag (el tag sí puede llevar `v`). `FECHA` es la fecha del release/tag. El
  enlace usa *reference-style links* acumulados al final del archivo.
- **Contenido del release:** o bien uno o más change groups, o bien un notice seguido de cero o más
  change groups. Nada más — no es un blog ni una guía de migración (eso va en su propio documento,
  enlazado desde el notice).
- **Notice:** párrafo de una sola frase (preferir cursiva) inmediatamente bajo el encabezado.
  Máximo uno por release. Los change groups solo pueden omitirse si el notice explica por qué
  (`_First release._`, `_No changes._`, `_Stable release based on [X-rc.N]._`). Si el notice trata
  sobre el código y no sobre el release, va en otro lugar (README, docs).
- **Change group:** encabezado `### <Categoría>` solo texto, seguido únicamente de una lista sin
  numerar. No dejar grupos vacíos.
- **Categorías permitidas, en este orden exacto:**
  1. `Changed` — cambios en funcionalidad existente (incluye deprecations: `Deprecate X`)
  2. `Added` — funcionalidad nueva
  3. `Removed` — funcionalidad eliminada (típicamente breaking)
  4. `Fixed` — corrección de bugs (incluye parches de seguridad)

  "Funcionalidad" incluye documentación y entornos de ejecución soportados.
- **Cada ítem** es una línea: `<cambio>` + `(<referencias>)` + `(<autores>)`.
  - Referencias en la misma línea, tras el cambio, entre paréntesis, cada una como enlace Markdown.
    Mismo tipo se agrupa con comas: `(!1, !2)`, no `(!1) (!2)`. Con >2 referencias, enlaza solo el
    mejor punto de partida (el MR sobre el issue que cerró).
  - Autores: tras las referencias, `(Alice, Henry)`, con el nombre preferido del autor según git
    (`%an`). Omitibles en proyectos de un solo contribuidor; para cambios de bots, citar a quien
    mergeó el MR.
  - Una sola línea. Excepción: si el commit no tiene cuerpo y el cambio lo requiere, añadir una
    frase tras las referencias (`… ([`15d5a9e`](<url>)). Removes the `unsafe` option.`).
- **Prefijos:** breaking changes llevan `**Breaking:** ` al inicio y van primero dentro de cada
  grupo. Subsistemas (evitarlos: debilitan SemVer): `**UI:** ` o `**Installer (breaking):** `.
- **Orden dentro del grupo:** breaking primero, luego por importancia, luego más reciente primero.

### Referencias GitLab

Base: `git remote get-url origin` sin `.git` (si es SSH, convertir a `https://<host>/<group>/<project>`).
Nunca inventar URLs: si no hay remote, preguntar la URL base o escribir sin enlaces y avisar.

| Tipo                   | Texto                    | URL                                   |
| ---------------------- | ------------------------ | ------------------------------------- |
| Commit                 | `` `53bd922` ``          | `<base>/-/commit/53bd922`             |
| Merge request          | `!194`                   | `<base>/-/merge_requests/194`         |
| Issue                  | `#35`                    | `<base>/-/issues/35`                  |
| MR/issue de otro repo  | `group/other!12`         | `<host>/group/other/-/merge_requests/12` |
| Ticket externo         | `JIRA-837`               | URL del tracker                       |
| Release (link versión) | `[X.Y.Z]`                | `<base>/-/releases/vX.Y.Z`            |

Si el proyecto no publica GitLab Releases, enlazar el tag: `<base>/-/tags/vX.Y.Z`.

---

## Flujo de Trabajo

1. **Inspeccionar el estado:**
   - `CHANGELOG.md` existente: leerlo. Si está vacío, empezar con `# Changelog`. Si no cumple el
     formato, normalizarlo (ver la sección **Migrar un Changelog Existente**).
   - Tags: `git tag --sort=-v:refname` (tomar el primero). Sin tags → el siguiente release es el
     primero documentado; preguntar al usuario desde dónde cortar el historial.
   - Remote: `git remote get-url origin` para construir las URLs.
2. **Recopilar cambios** del rango `<último-tag>..HEAD` (o el acordado):
   - MRs: `git log <rango> --first-parent --merges --format="%h %s%n%b"` — el cuerpo de los merge
     commits de GitLab contiene `See merge request <group>/<project>!N`.
   - Commits sueltos o detalle: `git log <rango> --no-merges --format="%h %an %s"`.
3. **Filtrar ruido.** Excluir: dotfiles (`.gitignore`, `.gitlab-ci.yml`, …), dependencias de
   desarrollo, cambios de estilo/formato, tweaks triviales de docs. **No** excluir: refactors
   (pueden tener efectos colaterales), cambios en runtimes soportados (aunque solo toquen dotfiles),
   cambios de estilo que usan features nuevas del lenguaje, documentación de features antes
   indocumentadas. Omitir cambios que se anulan entre sí (commit + revert) y fusionar cambios
   relacionados (fixups, bumps repetidos) en una línea con sus referencias `(a, b)`.
4. **Clasificar** cada cambio. Si los commits usan Conventional Commits, como punto de partida:

   | Commit                         | Destino                                               |
   | ------------------------------ | ----------------------------------------------------- |
   | `feat`                         | `Added` (nueva) o `Changed` (modifica existente)      |
   | `fix`                          | `Fixed`                                               |
   | `refactor`, `perf`             | `Changed`                                             |
   | `docs`                         | Ruido, salvo documentar algo nuevo → `Added`/`Changed`|
   | `chore`, `build`, `ci`, `style`, `test` | Ruido, salvo impacto al consumidor (p. ej. `chore: update bmad version v6.10` → `Bump BMAD to 6.10`) |
   | `!` o `BREAKING CHANGE:`       | Prefijo `**Breaking:** ` en su categoría              |

   Deprecations → `Changed`; parches de seguridad → `Fixed`. Si la clasificación es ambigua,
   preguntar — no inventar.
5. **Redactar** en imperativo, una línea por cambio, auto-descriptivo. Re-escribir para el
   consumidor (`feat(x): add y` → `Add y to x`) sin alejarse tanto del mensaje original que el
   autor no reconozca su cambio. Ajustar el nivel de detalle: `Bump json-parser from 2.x to 3.x`,
   no `from 2.2.0 to 3.0.1` ni solo `Bump json-parser`.
6. **Proponer versión** según SemVer:
   - Breaking → MAJOR
   - Funcionalidad nueva compatible o deprecation → MINOR
   - Solo fixes o cambios internos compatibles → PATCH
   - En `0.x`, por convención, breaking → MINOR y el resto → PATCH.
   - Prereleases (`1.0.0-rc.1`) al promover a estable, elegir una opción:
     A) copiar y consolidar su contenido como si no existieran;
     B) no crear entrada para prereleases internos (p. ej. pruebas de CI);
     C) notice `_Stable release based on [X-rc.N]._` si los prereleases ya documentaron todo.
7. **Presentar el borrador** (entrada + versión + fecha) al usuario y esperar aprobación antes de
   escribir el archivo.
8. **Escribir la entrada** en la posición que le corresponde por SemVer (arriba si es la mayor; no
   existe `[Unreleased]`). Añadir el reference link al final del archivo, respetando el mismo orden.
9. **Validar** con el checklist. Recordar al usuario: **commitear el changelog antes de crear el
   git tag**. Esta skill no crea tags, releases ni hace push.

---

## Migrar un Changelog Existente

Reescribir un changelog está permitido. Al normalizar desde Keep a Changelog u otro formato:

- `[Unreleased]` → convertir en la nueva entrada versionada o eliminar si no hay release.
- `Deprecated` → `Changed` con ítems `Deprecate …`.
- `Security` → `Fixed`.
- `[YANKED]` → notice en ese release (ver abajo).
- Otras categorías (`Improved`, `Docs`, …) → reclasificar en las 4 permitidas.
- Encabezados `## v1.2.0`, `## 1.2.0 (2020/05/01)` → `## [1.2.0] - 2020-05-01` + reference link.
- Ítems sin verbo imperativo o sin referencias → reescribir; buscar la referencia en `git log`.

**Releases yanked:** si el release estuvo público más de unas horas, conservar su entrada **con su
lista de cambios** y añadir un notice explicativo, p. ej.
`_This release was never published due to security issues ([#123](<url>))._`

---

## Checklist de Validación

- [ ] El archivo se llama `CHANGELOG.md`, empieza con `# Changelog` y solo contiene releases
- [ ] Hay una entrada por cada release estable, ordenadas por SemVer descendente (no por fecha)
- [ ] Cada encabezado es `## [X.Y.Z] - YYYY-MM-DD`, la versión coincide con un tag y tiene su
      reference link al final del archivo
- [ ] Solo categorías `Changed`/`Added`/`Removed`/`Fixed`, en ese orden, encabezados solo texto,
      sin grupos vacíos, seguidas solo de listas sin numerar
- [ ] Cada ítem: verbo imperativo + `(<referencias>)` + autores opcionales, en una línea
- [ ] Cada referencia es un enlace Markdown con formato GitLab (`!N` MRs, `#N` issues, commits)
- [ ] Breaking changes con `**Breaking:** ` y primeros en su grupo
- [ ] Máximo un notice por release, una frase, antes de los grupos; releases sin grupos tienen notice
- [ ] Sin estilo Conventional Commits (`feat:`, `fix:`), sin copiar `git log` verbatim
- [ ] Releases yanked conservan su entrada y su lista de cambios, con notice explicativo
- [ ] La versión propuesta es coherente con SemVer respecto al contenido (breaking → MAJOR)
