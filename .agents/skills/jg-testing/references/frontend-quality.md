# Frontend quality: visual, performance and accessibility

## 1. Visual testing

Locator-based UI tests do not verify layout, styling or rendering, and humans miss changes (change blindness).

Automate visual testing when: the UI is customer-facing or revenue-critical; the browser/device/resolution matrix is wide (automate the ~80% usage tier, cover the rest with targeted bug bashes); you maintain a design system or component library; you re-platform, refactor or localize layouts.

Frontend test balance:

| Test | Purpose |
|---|---|
| Unit and component (Jest, Testing Library) | Behavior and state; little visual value |
| Snapshot | DOM structure regression of small, stable components; not a substitute for rendered screenshots |
| Visual | Screenshot or DOM comparison of integrated views and critical flows |
| Cross-browser | Compatibility linting (`stylelint-no-unsupported-browser-features`, `eslint-plugin-caniuse`), transpilation, standard frameworks |

Practices:

- Add visual tests only once the layout of the story is stable, to avoid churn.
- Mask dynamic regions, tune mismatch thresholds and archive diff artifacts in CI.
- Tools: BackstopJS (multi-viewport reference/test/approve), Cypress image snapshots (reuse functional setup), Applitools Eyes (visual AI, dynamic content), Storybook + Chromatic (component states).

## 2. Frontend performance

Rendering usually accounts for 80–90% of perceived load time, so fast APIs alone do not guarantee a fast experience.

- **RAIL targets:** Response < 100 ms; Animation ~16 ms per frame (60 FPS); Idle work in ~50 ms chunks; Load starts rendering in ~1 s.
- **Core Web Vitals:** LCP, interaction responsiveness (FID, now INP), CLS; also FCP and TTI.
- **Variables:** device class, CPU and network throttling, geolocation, first view vs. cached repeat view.
- **Tools:** Lighthouse (local, CLI, performance budgets and CI gates), WebPageTest (geo/device waterfalls, multi-run medians), PageSpeed Insights (lab plus field data), DevTools Performance profiler.

## 3. Accessibility

Design for accessibility from the start; retrofitting is costly and it is often a legal requirement.

- **Personas:** permanent, temporary and situational needs (keyboard-only, low vision, color blindness, screen readers, cognitive or language barriers, deaf users).
- **Standards:** WCAG 2.x levels A, AA, AAA (AA is the usual target); principles POUR: Perceivable, Operable, Understandable, Robust.
- **Semantics:** prefer native HTML elements; use WAI-ARIA roles and states only for custom widgets; keep the accessibility tree in logical order.

Per-story checklist:

- [ ] Descriptive page title; logical heading and DOM order (readable with CSS off).
- [ ] Full keyboard navigation (`Tab`, `Shift+Tab`, `Enter`, arrows) with visible focus.
- [ ] Plain-language labels and error messages linked to their fields.
- [ ] Readable at 200% zoom and in grayscale; sufficient contrast.
- [ ] Meaningful `alt` text; synchronized captions for media.

Automation and release:

- Linters: `eslint-plugin-jsx-a11y`, framework equivalents.
- Audits in CI: axe-core (with Selenium, Cypress, Playwright or component tests), Pa11y CI, Lighthouse, WAVE.
- Manual: keyboard-only walkthroughs, screen reader sessions, testing with disabled users, formal conformance audit before major releases. Automated tools catch only part of the issues.
