import Testing

/// mezo-r36n9.273: these suites steer `PreviewTransport` and the Étel pages through process-wide `UserDefaults` keys
/// (`etelDay`, `mealDim`, `receptDim`) and set or remove them around each test. Swift Testing runs separate suites in
/// parallel, so one suite's set or `defer` remove changed another's preview day or drawer mid-test (the glucose drawer's
/// meal not found or never opened, the offline bar's page under an open drawer). Nested under one `.serialized` parent,
/// they run one after another; the rest of the app's tests still run in parallel with them.
@MainActor
@Suite(.serialized)
struct EtelPreviewDefaultsSuite {}
