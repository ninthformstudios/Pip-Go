# Module registry

The canonical data is [module-registry.json](../Apps/PipGoWatch/Resources/module-registry.json). Each record has a stable ID, display and Apple app names, tab, category, integration type, permission and hardware requirements, operations, an explanation, an optional route and optional verified handoff evidence. Each row maps one of the 52 selected Apple applications. The catalog is independent of the user's personal app-name list.

The watch decodes the bundled JSON through [ModuleRegistry.swift](../Sources/PipGoCore/ModuleRegistry.swift). Decoding checks route and type enums, valid tabs, nonempty categories, unique IDs and the presence of evidence on a HANDOFF entry. The browser development server serves the same file at /module-registry.json. Its offline export embeds that JSON in the standalone preview.

**DIRECT** means the named operation is implemented inside PIP-GO. **PARTIAL** covers a narrower operation, a build-dependent service or a documented system action still awaiting device verification. **HANDOFF** is reserved for a tested system transition. **UNAVAILABLE** means the indicated hardware or PIP-GO integration is absent. Opening an explanatory page is not counted as providing an Apple service.

[ModuleAvailability.swift](../Sources/PipGoCore/ModuleAvailability.swift) defines the injectable ModuleResolving protocol. The production implementation checks the route and build capabilities before the UI constructs a destination. A view then requests runtime consent and checks actual sensor/data availability. ModuleDestination is the native factory. A second narrow adapter in PublicSystemActions.swift sends validated tel and sms requests to WatchKit. Neither adapter acquires privileges.

To change an integration, update the data record, add or reuse a typed ModuleRoute, implement the destination and update the capability matrix. Preserve existing IDs for restoration. Keep available actions distinct from Apple-owned operations. A hardware handoff needs a dated record identifying the tested device, build and outcome before it receives HANDOFF status. Run the catalog checks and reopen the module in offline and served previews.
