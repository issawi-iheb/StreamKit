# StreamKit Roadmap

> **Current code status — 2026-12-07:** Advertising has a provider-neutral client-side contract, an optional Google IMA adapter, and a separate HLS interstitial path. The fullscreen-exit fix is committed in `935cc42`, passed on iPhone 12 / iOS 27.0.1, and is pinned by the demo lockfile. Managed views mount the client-side ad host automatically; direct AVKit and custom video surfaces require the host app to mount it. The seek/ad-break race has a package fix and regression tests, and raw IMA error text is no longer logged. Public IMA and HLS samples passed focused checks across all three demo surfaces on iPhone 12 / iOS 27.0.1 on 2026-11-12; production tags and broader OS/device acceptance remain open. See [advertising architecture](Documentation/Architecture.md#advertising-architecture).

## PROJECT GOAL

StreamKit is a reusable, production-grade iOS and tvOS media-player SDK built on
AVFoundation. It should support multiple simultaneous player instances,
own playback orchestration and normalized state/events/errors, and provide
separate integration boundaries for DRM and advertising.

## STATUS LEGEND
- **Implemented**: Functionality exists in the codebase
- **Verified**: Acceptance criteria demonstrated through tests/platform verification
- **In progress**: Work started but acceptance criteria incomplete
- **Planned**: Work not started
- **Not assessed**: Implementation/behavior not sufficiently inspected

## NEXT EVOLUTION TARGET — Reliability and developer observability

**Objective:** make the current AVFoundation-based iOS player dependable and diagnosable across its supported integration paths before expanding its feature surface.

### Scope
- Complete the shared diagnostics experience on Live/DVR, audio, bearer-authenticated playback, and multiple-player demos. Preserve controller identity in multi-player event histories.
- Verify the iOS 18 minimum and current supported OS behavior in CI and on devices, including source replacement/cancellation, audio interruptions/focus, and AVKit/custom PiP restoration.
- Validate bearer-authenticated HLS against a controlled origin, including child resources, byte ranges, redirects, token refresh, and cancellation; validate FairPlay renewal, expiry/failure, and source replacement with provider materials.
- Exercise AVMetrics on a physical iOS 18+ device and document which normalized metrics are available and how consumers should interpret them.
- Establish API compatibility, versioning, and release expectations before describing the SDK as production-ready.
- Bring up tvOS 18 package support across the managed, AVKit, custom-rendering, PiP, and audio-interruption APIs; build validation passes locally, while Apple TV runtime and adapter acceptance remain open.

### Exit criteria
- CI covers the package minimum and current supported simulator runtime; device-only PiP, audio, and FairPlay results are explicitly recorded.
- Each demo route that exposes diagnostics clearly identifies the player instance and explains bounded, best-effort delivery.
- Controlled-origin authentication and provider-backed FairPlay scenarios have documented results, including cancellation and failure paths.
- Public API stability and supported capability boundaries are documented.

### Product decisions and deferred capabilities
- Ads: HLS interstitials and provider-neutral client-side ads are implemented; Google IMA is supplied by the optional `StreamKitIMA` adapter. Seek/ad-break race handling and raw IMA message redaction are implemented. Real-provider acceptance across surfaces and broader lifecycle coverage remain tracked in the [current code audit](AUDIT_REPORTS/13_CURRENT_BRANCH_CODE_AUDIT.md).
- Initial stable-release scope: defer offline downloads/persistent FairPlay, Google Cast, a built-in VAST/VMAP scheduler, vendor-specific SSAI/DAI integrations, and a bundled analytics exporter. Keep the existing provider-neutral ad interface, optional IMA adapter, HLS interstitial path, and app-consumable diagnostics/AVMetrics streams.
- Revisit deferred features only when a product requirement and an owner for their ongoing integration, validation, and support are identified. Offline playback still requires downloads, storage policy, persistent FairPlay keys, and license renewal to be designed together.
- Playlists and cross-platform backends remain separate proposals until product requirements justify them.

## PHASE 1 — Core stabilization and production readiness

### COMPLETED IMPLEMENTATION:
- Swift Package architecture targeting iOS 18+.
- PlaybackEngine abstraction and AVFoundationPlaybackEngine.
- Public StreamPlayerController API.
- Independent playback engine/controller instances.
- Normalized playback snapshots, intents, events and errors.
- Loading, cancellation and stale-operation protection.
- Play, pause, seek and shutdown.
- Audio and subtitle selection.
- Playback-speed support and validation.
- Snapshot broadcasting.
- **Implemented; visual consistency pass build-verified** — The demo covers managed AVKit playback, app-owned controls/custom PiP, AVKit/PiP presentation, Live/DVR, multiple controllers, audio interruptions, bearer-authenticated HLS setup, and FairPlay. Shared page, panel, navigation-card, and action-button styles keep the examples visually related while preserving each player's distinct controls. Runtime visual review on a simulator was not available in the latest pass.
- Automated unit tests for implemented behavior.

### ACCEPTANCE CRITERIA STATUS:
- **In progress** — Lifecycle audit: shutdown paths and observer cleanup reviewed; device leak profiling remains outstanding.
- **In progress** — Cancellation audit: stale and overlapping loads covered by unit tests; cancellation during live AVFoundation operations needs platform verification.
- **Verified by code review** — Concurrency and actor isolation; this is not a formal data-race proof.
- **Verified by unit tests** — Intent/phase coordination, buffering transitions, and stale event handling.
- **Implemented, unit tested** — AVFoundation network errors, common parse/format failures, and wrapped underlying URL errors map to stable `.network`, `.unsupportedFormat`, and `.playback` categories. Other AVFoundation errors remain coarse.
- **Verified by unit tests** — Multiple controller/engine isolation.
- **Not verified** — iOS 18+ behavior across supported OS versions and physical devices.
- **In progress** — Regression coverage includes unknown-duration updates, repeated overlapping loads, explicit cancellation, and pending-item cleanup; real live AVFoundation behavior remains unverified.
- **Implemented; Siri interruption verified on a physical iPhone running iOS 26.5** — Playback paused when Siri took audio focus and resumed afterward. Unit tests also cover allowed resumption, system-disallowed resumption, and explicit pause during an interruption. Background playback, other interruption sources, routing changes, and behavior across supported OS versions remain unverified. The host app owns process-wide audio-session configuration and the background-audio capability; multiple controllers handle interruptions independently, without shared audio-focus arbitration.
- **Implemented, pending live protected-origin validation** — `MediaBearerAuthentication` supplies per-resource bearer tokens through a custom AVFoundation resource loader; HLS child URLs are rewritten, HTTPS is required, tokens are scoped to exact trusted hosts, and finite/open-ended byte ranges validate status, `Content-Range`, and response length. Generic arbitrary-header configuration remains absent.
- **Implemented** — The demo has dedicated Live/DVR, multiple-player, audio, bearer-authenticated HLS, and FairPlay routes. It resets track choices by source revision and rejects stale track-discovery results after a source change. Stable accessibility identifiers support its navigation tests.
- **Updated 2026-10-22 — verified by unit tests** — 117 Swift package tests pass across 11 suites. Coverage includes controller lifecycle, cancellation, stale events and loads, playback commands, track selection, authenticated-request behavior, and snapshot broadcasting.
- **Updated 2026-10-22 — partially verified on iOS Simulator and physical device** — 4 demo unit tests pass on iPhone 17 Pro / iOS 26.5. Generic iOS build and simulator `build-for-testing` pass. The UI test run stalled on debugger-version lookup warnings and was interrupted; no UI test result is claimed. The user verified PiP visibility/playback/dismissal and fullscreen entry/exit with control restoration on a physical device; broader device and OS coverage remains open.
- **User-verified** — Basic playback works in the demo; the user also verified protected playback of the public Axinom FairPlay vector. This does not verify a customer-controlled origin or production DRM configuration.
- **Implemented and unit-tested** — Autoplay now waits for AVFoundation's observed playing/waiting state before reporting the phase. Initial AVPlayer paused events during loading are filtered. Authenticated requests use only explicitly configured cookies, not shared app cookie storage; bearer token-provider cancellation remains cancellation.
- **Implemented and package-tested** — Controller play/pause command generations prevent stale async completions from overwriting newer controller state. This does not provide a general serialization queue for arbitrary future asynchronous playback engines.
- **Implemented and build-verified** — The standalone demo retains controller and custom PiP ownership in a route-independent playback session until route exit and PiP stop. Physical-device PiP behavior has been user-verified; dedicated session lifecycle tests and broader device/OS coverage remain outstanding.
- **CI updated; current branch not yet hosted-verified** — GitHub Actions runs package tests, an iOS 18 cross-build, and demo/UI tests on an iPhone 17 Pro simulator for pull requests and pushes to `main`. Feature-branch pushes alone do not trigger this workflow. The current branch has no hosted run; the new UI test target compiled locally, but its runtime assertions have not run.
- **Implemented** — Public `StreamAVPlayerView` presents the same controller through `AVPlayerViewController` with system playback/PiP/AirPlay controls and opt-in automatic PiP. The demo has a separate AVKit/PiP entry, configures playback audio, and requests landscape for custom fullscreen. PiP and fullscreen flows were user-verified on a physical device; broader device and OS acceptance remains open.

### NEXT:
- **Implemented; UI runtime validation pending** — Shared diagnostics are connected on Live/DVR, audio, bearer-authenticated playback, IMA/HLS, managed, standalone, and AVKit/PiP routes. Each concurrent-player history is labeled with its player identity. A UI test now checks the two identities separately; the test compiled but has not run on a simulator or device in this pass.
- Exercise AVMetrics request and playback-summary reporting on a physical iOS 18+ device, then record which metrics are available for the supported stream types.
- When protected-stream test materials are available, verify bearer authentication against a controlled HTTPS HLS origin: master and child playlists, segments, keys, ranges, redirects, token refresh, and cancellation on iOS. Public samples do not provide reusable bearer-protected media.
- Validate failure mappings against representative real AVFoundation failures and refine unmapped cases.
- Verify user pause during a real interruption, background playback, other interruption sources, cancellation, and audio routing on iOS 18+ devices and additional supported OS versions. Siri interruption and automatic resumption were confirmed on the user's iPhone running iOS 26.5.
- Define and verify audio-focus behavior when multiple controllers have play intent; decide whether the host or StreamKit coordinates which controller resumes.
- The demo target is currently set to iOS 26.5 to allow installation on the user's iOS 26.5 device. A local `arm64-apple-ios18.0` package cross-build passes on this branch and is now part of CI; hosted CI and a physical device running iOS 18 remain unverified.
- Make the audio-session sample's deactivation/ownership behavior explicit when leaving the example screen.
- Run the updated simulator test action in hosted CI. UI coverage now includes diagnostics player identity, route restoration, fullscreen entry/exit, and input presentation; system PiP behavior still needs physical-device lifecycle verification.
- Extend physical-device verification across supported OS versions and iPhone/iPad form factors, including PiP background transition and route restoration. The current device has been checked for PiP start/playback/dismissal and fullscreen orientation/control restoration; simulator tests alone cannot verify system PiP behavior.
- Keep the custom-layer `StreamPictureInPictureController` lifecycle and AVKit-backed PiP/restoration paths clearly documented as separate integration options; avoid treating AVKit's standard UI as the only PiP path.
- Profile lifecycle cleanup and playback behavior with real HLS and progressive media.
- Launch the demo on an iOS simulator and run the new bearer-auth screen when simulator services are available; generic iOS Simulator build succeeds.
- Confirm the 32× playback-rate policy against product requirements before release.

## PHASE 2 — FairPlay DRM

### CURRENT IMPLEMENTATION STATUS — IN PROGRESS
- **Implemented, package-compiled; exchange unit-tested** — Public `FairPlayLicenseProvider`, `FairPlayLicenseRequest`, and `FairPlayConfiguration` define the app/SDK boundary. The AVFoundation engine creates an `AVContentKeySession` for configured media, attaches the `AVURLAsset`, generates SPC data, sends it to the provider, wraps returned CKC data, routes renewal requests, and cancels/removes item resources on teardown. The isolated exchange validates the content ID, certificate, SPC, CKC, and cancellation checkpoints; request responses are guarded against double completion during teardown races.
- **Axinom public test playback verified in a live run** — The demo has a dedicated FairPlay screen for Axinom's public protected HLS vector. It preloads the public evaluation License Service Message token, fetches the evaluation FPS certificate, sends the AVFoundation SPC to the configurable license endpoint with `X-AxDRM-Message`, and returns CKC bytes. The public generic FairPlay endpoint is prefilled; tenant-specific values remain editable. User-provided diagnostics confirm license HTTP 200, AVFoundation accepted the content-key response, and playback reached `.playing`. Renewal, expiry/failure, cancellation, and source-switching still need validation. The app-specific provider lives in the demo and adds no vendor dependency to StreamKit.
- **Unsupported** — Persistable/offline content keys are rejected by this initial online-playback implementation.

### ACCEPTANCE CRITERIA:
- **Verified in code/package compilation; public-vector playback user-verified** — Modular FairPlay integration boundary and Axinom demo harness implemented; device diagnostics confirm public test playback
- **Implemented, requires provider validation** — Certificate acquisition, SPC generation, and CKC processing path
- **Implemented; renewal callback is unit-tested, end-to-end renewal is provider-dependent** — License acquisition and renewal callbacks
- **Implemented, package behavior verified only** — Failure redaction and cancellation/teardown handling. Mock provider tests cover a simulated license rejection, a network error, empty CKC, redaction, and cancellation while awaiting the provider. They verify exchange behavior, not HTTP parsing, AVFoundation's real FairPlay exchange, or renewal.
- **Verified in the live Axinom public-vector run** — Protected HLS playback reached `.playing` after a successful license response and AVFoundation content-key acceptance
- Provider requirements documented

## PHASE 3 — Analytics and diagnostics

### CURRENT IMPLEMENTATION STATUS — IN PROGRESS
- **Implemented and package-tested** — Public normalized diagnostics events for load start/readiness/cancellation/failure, buffering transitions, playback end, audio interruptions, and FairPlay key-response outcomes. Events carry timestamps, source-load generations, and per-controller sequence numbers; no per-time-tick events are emitted.
- **Implemented and package-tested** — Per-controller bounded replay and independent async subscribers. Late subscribers receive recent history, including startup from `StreamPlayerSession`; slow-consumer drops are detectable through sequence gaps. Delivery is best-effort and is not durable.
- **Implemented and demo-build verified** — The Axinom sample report consumes the public diagnostics stream and excludes arbitrary provider response text, request hosts, credential length, URLs, and DRM payloads.
- **Implemented and committed** — iOS 18+ AVMetrics enrichment through a separate bounded metrics stream. Vendor analytics adapters, persistence/upload, and a public report builder remain deferred.
- **Implemented; runtime UI check pending** — Shared diagnostics panels are connected to managed, standalone, AVKit/PiP, Live/DVR, audio, bearer-authenticated, IMA/HLS, and concurrent-player routes. FairPlay also has a provider-specific request report. The concurrent-player view gives each controller its own labeled history; a UI regression test was added, but it has not yet run on a simulator or device.
- **Compatibility note** — The existing optional FairPlay callback remains unchanged and still exposes its error domain and code. The new common event stream includes the numeric error code only.

### ACCEPTANCE CRITERIA:
- **Implemented and package-tested** — Startup/readiness, buffering, failure, completion, interruption, cancellation, and FairPlay key-response outcomes normalized into a bounded diagnostic event stream.
- **Deferred** — Define a vendor-neutral analytics provider interface only when a concrete analytics integration requires one; integrations remain outside core.
- **Implemented** — No analytics or logging vendor dependency is added to the package.
- **Implemented and tested** — Common diagnostics exclude URLs, credentials, request headers, provider response text, DRM payloads, and raw error descriptions.
- **Partially complete** — Stream delivery, replay, ordering, overflow detection, cancellation, failure, and termination are verified with package tests. Vendor metrics-provider verification is deferred with analytics integrations.

## PHASE 4 — Advertising

### CURRENT IMPLEMENTATION STATUS
- **Implemented** — Core provider-neutral client-side ad contracts and per-controller session coordination.
- **Implemented** — Optional `StreamKitIMA` Google IMA adapter with a separate IMA loader/manager session per player.
- **Implemented** — HLS interstitial event monitoring through AVFoundation, separate from client-side providers.
- **Fixed and device-verified** — AVKit fullscreen exit playback; focused regression test passed on iPhone 12 / iOS 27.0.1. The demo lockfile pins commit `935cc42`.
- **In progress** — Package tests cover independent sessions/containers, source replacement, break start/end, user pause, shutdown, seeks spanning a break start, initial-decision timeout, and session failure. Public IMA and HLS sample flows are device-checked across Managed, Advanced, and AVKit on iPhone 12 / iOS 27.0.1; production tags and additional device/OS combinations remain to be accepted.

### ACCEPTANCE CRITERIA:
- **Implemented; sample-device verified** — Managed retained-session, advanced (`StreamPlayerController` + `StreamVideoView`), and AVKit (`StreamAVPlayerView`) paths played the public sample ads on iPhone 12 / iOS 27.0.1. Production ad tags and broader device/OS acceptance remain open.
- **Implemented** — HLS interstitial and client-side ad integration boundaries are separate and defined.
- **Implemented** — Ad playback events and transitions are modeled.
- **Fixed and package-tested** — Seek restrictions are rechecked after asynchronous engine seeks; a break that begins during a forward or live-edge seek restores the prior content position and returns `.adPlaybackRestricted`.
- **Implemented; sample-device verified** — Optional Google IMA provider plays the public VAST sample across the three demo surfaces on iPhone 12 / iOS 27.0.1 and no longer logs raw IMA error messages. Production tags, no-fill/failure handling, and broader lifecycle acceptance remain open.
- **Implemented and package-tested; sample-device verified** — Regression tests cover seek races, initial-decision timeout, provider-session failure, and core session lifecycle. Public IMA/HLS demo checks across surfaces passed on one physical device; wider OS/device coverage remains.

## PHASE 5 — Advanced playback and presentation

### ACCEPTANCE CRITERIA:
- **Implemented; physical-device flows user-verified** — System PiP and AirPlay controls are available through the optional AVKit-backed `StreamAVPlayerView`. Custom-layer PiP is available through `StreamPictureInPictureController`; a bespoke control overlay inside PiP is not included. Broader device and OS validation remains open.
- **Implemented in demo; physical-device flow user-verified** — Custom fullscreen requests landscape and restores the orientation active before presentation. No package-wide orientation policy is imposed on consuming apps; broader iPhone/iPad and OS validation remains open.
- **Partial** — Audio-session interruption recovery and demo background-audio configuration are implemented; device and supported-OS verification remains open.
- Live-stream and live-edge behavior handled
- Low-latency HLS assessment completed
- Network recovery mechanisms verified

## PHASE 6 — Commercial SDK readiness

### ACCEPTANCE CRITERIA:
- **Documented; pending product review and stable release** — Initial product scope, iOS/toolchain support declaration, API compatibility/deprecation policy, versioning, changelog rules, and release gates are in [ReleasePolicy.md](Documentation/ReleasePolicy.md). StreamKit remains pre-1.0; this checkout has no release tags.
- Integration documentation and SwiftUI/UIKit examples provided
- DRM and advertising documentation completed
- CI pipeline and end-to-end tests established
- **Partial** — GitHub Actions runs package tests, the iOS 18 cross-build, and demo/UI tests on pull requests and pushes to `main`. Previous hosted runs do not verify the latest branch; this feature branch has no hosted run because its workflow is pull-request-triggered. End-to-end playback tests remain outstanding.
- **Documented; no stable release published** — Semantic versioning and release checklist are defined in [ReleasePolicy.md](Documentation/ReleasePolicy.md); no release tags are present in this checkout.
- Licensing and distribution review completed
- **Documented; no stable API promise yet** — Deprecation and migration policy for 1.0+ is defined in [ReleasePolicy.md](Documentation/ReleasePolicy.md).

## DOCUMENTATION RULES

- Distinguish implemented, verified, in progress, planned and not assessed.
- Do not claim production readiness before the relevant audits and tests pass.
- Do not mark a feature complete merely because code exists.
- Include acceptance criteria for each phase.
- Include a short "Current status" section with the latest known commit
  and the next milestone.
- Keep the roadmap concise, maintainable and technically accurate.
- Avoid inventing completion dates or commitments.
- Record uncertainty where repository evidence is insufficient.

## CURRENT STATUS

- **Latest implementation commit**: `6ba00df` (`Add iOS 18 CI build and diagnostics UI coverage`) on `refactor/ios18-ci-diagnostics-ui`.
- **Current phase**: Phase 3 — normalized lifecycle diagnostics and iOS 18+ AVMetrics enrichment are implemented. Shared diagnostics are connected across the demo playback routes; FairPlay also has a provider-specific report. Analytics-provider integrations remain deferred. Phase 1 production-readiness and provider-specific acceptance gaps remain open.
- **tvOS bring-up (in progress)**: The package and managed, AVKit, custom-rendering, audio-interruption, and PiP APIs compile for tvOS 18. A separate Apple TV showcase now demonstrates native AVKit and custom remote-focused controls. Apple TV runtime, focus, PiP, and IMA adapter checks remain open.
- **Latest local verification (2026-12-07)**: The iOS 18 package cross-build and generic iOS demo `build-for-testing` passed, including compilation of the new multi-player diagnostics UI test. The test did not run because the UI-test runner lacked a provisioning profile and simulator services were unavailable. The full package suite could not run because the local sandbox blocked SwiftPM. No hosted run exists for this branch yet.
- **Advertising device verification (2026-11-12)**: Focused IMA and HLS sample UI checks passed across Managed, Advanced, and AVKit on iPhone 12 / iOS 27.0.1; the demo resolution used StreamKit `935cc42` and StreamKitIMA `f6e8c6b`. Production tags and other device/OS combinations were not tested.
- **Audit reference**: [AUDIT_REPORTS/13_CURRENT_BRANCH_CODE_AUDIT.md](AUDIT_REPORTS/13_CURRENT_BRANCH_CODE_AUDIT.md) records the source-based advertising audit. Treat older roadmap statements as historical when they conflict with the current source and tests.
- **Next milestone**: Complete the Reliability and developer observability target above, while validating the tvOS 18 package surface on Apple TV. Ads and offline playback remain product decisions, not assumed feature-parity commitments.
