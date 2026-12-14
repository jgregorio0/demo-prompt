# Testing emerging technologies

## 1. AI / machine learning (continuous delivery for ML)

- **Training data:** cleansing, normalization, missing and null handling, schema and domain constraints.
- **Model quality:** precision, recall, accuracy, confusion matrix; gate model versions in CI on agreed thresholds (e.g. tracked with MLflow).
- **Bias:** audit datasets and predictions for demographic skew (e.g. Facets).
- **Integration:** contract and integration tests across the data, model and API layers.

## 2. Blockchain

- Smart contract logic with unit tests (e.g. Ethereum test frameworks).
- API, security and cryptography checks.
- Transaction latency and throughput.
- Chain-specific: block and chain size limits, node sync and join/recovery, resilience to outages, forks and collisions, Byzantine or corrupted data handling.

## 3. Internet of Things

Five layers: perception → network → middleware → application → business.

- Hardware/software integration, firmware and app upgrades.
- Multi-protocol networking (Wi-Fi, BLE, Zigbee, NFC, MQTT, CoAP) and interoperability between vendors.
- Lightweight security and privacy compliance on constrained devices.
- Performance at device scale; onboarding and usability.

## 4. AR / VR / MR / XR

- Spatial, perceptual and headset constraints (motion comfort, tracking, field of view).
- Context-specific test strategies, combining manual sessions with scene- and object-level automation where tooling exists (e.g. Unity-based frameworks such as Arium).
