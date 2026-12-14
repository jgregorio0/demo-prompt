# Mobile testing

## 1. Three lenses

- **Devices:** screen size, pixel density, OS version fragmentation, hardware and sensors, OEM customizations.
- **Apps:** native, mobile web, hybrid, PWA.
- **Networks:** 2G–5G, Wi-Fi, offline, packet loss and fluctuating signal.

Architecture adds a local storage layer: test two-way sync, conflict resolution, stale data UX, offline queues and storage limits.

## 2. Strategy

- Select devices to cover ~85% of target users using analytics, customer segments, markets, vendors and network speeds.
- Use emulators/simulators for fast developer and sanity checks; real devices (own or cloud) for sensors, gestures and release sign-off.
- Shift left: test difficult densities and resolutions early; run smoke and regression suites on selected devices in CI.
- The pyramid may lean toward UI, device and manual testing when the app relies heavily on OS APIs, sensors, gestures and OEM behavior; justify it explicitly.

## 3. Focus areas

| Area | What to test | Tools |
|---|---|---|
| Functional UI | Critical journeys with POM, in CI | Appium, Espresso (Android), XCUITest (iOS) |
| Visual | Screens across densities | Applitools Eyes, Appium images plugin |
| Data | Local DB contents and encryption, offline queues, sync conflicts | Android Studio Database Inspector |
| Performance | Launch and interaction time, CPU, memory, battery, network; stress with random events | Android Profiler, Xcode Instruments, Monkey |
| Network | Cellular types, weak signal, online/offline transitions | Throttling in emulators or device clouds |
| Security | OWASP Mobile Top 10 / MASTG, static and dynamic analysis | MobSF, Qark, penetration tests |
| Accessibility | WCAG on mobile, screen readers | VoiceOver and Accessibility Inspector (iOS), TalkBack and Accessibility Scanner (Android) |

## 4. Mobile-specific CFRs

- **Interruptions:** incoming calls, backgrounding, force-kill, low battery, notifications.
- **Install, upgrade, uninstall:** permissions, data migrations, preserved login state.
- **Crash monitoring:** Crashlytics or APM tools in test and production builds.
- **Personalization and usability** for one-handed and on-the-go use.
