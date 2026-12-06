# Native Android Build Status

This is a new Godot 4.4.1 native 3D implementation track. The browser prototype and engine-independent C# domain library remain preserved.

## Intended build pipeline

1. Godot headless editor import and parse.
2. Deterministic GDScript checks.
3. Android ARM64 release export.
4. APK ZIP integrity and SHA-256 verification.
5. Artifact upload for installation on the target Android phone.
6. Physical-device install, controls, collision, vehicle, thermal, memory, and battery acceptance.

## Evidence boundary

A successful GitHub Actions export proves that the configured project exported and the APK archive passed structural checks. It does not prove installation, runtime stability, graphics quality, performance, touch ergonomics, or device compatibility. Those require the actual Android device.

## Current scope

- Procedural 3D Little Village / West 26th Street block.
- Third-person CharacterBody3D movement and collision.
- VehicleBody3D with VehicleWheel3D suspension, steering, throttle, braking, and fuel.
- Four NPCs with individual trust, loyalty, grudge, and suspicion.
- Introductory neighborhood mission with persistent consequences.
- Touch joystick, interact/switch/save controls, and keyboard fallback.
- Local save envelope with a SHA-256 chained event ledger.
- Mobile GL Compatibility renderer.

The save hash chain is tamper-evident within the local prototype only. It is not a signed, externally anchored, independently certified SB688 deployment.
