# StreamKit Architecture

For a practical source map and change guide, see [Contributing to StreamKit](Contributing.md).

## Public API Responsibilities
- `StreamPlayerView(source:)`: simplest managed SwiftUI integration; creates a `StreamPlayerSession`, loads a source, and uses AVKit's standard presentation and controls
- `StreamPlayerSession` and `StreamPlayerView(session:)`: managed lifecycle integration when the host must retain playback across route changes or coordinate PiP restoration
- `StreamPlayerController`: Main interface for applications to control playback
- `StreamVideoView` and `StreamAVPlayerView`: app-owned rendering and lower-level AVKit presentation surfaces
- `MediaSource`: Represents media to be played (URL, file, etc.)
- `PlayerConfiguration`: Immutable settings for player behavior

## Choosing an Integration Path

| Path | Entry point | Host owns |
| --- | --- | --- |
| Managed | `StreamPlayerView(source:configuration:)` | Source/provider configuration and app audio-session policy; StreamKit owns the screen-scoped session, AVKit surface, and client-side ad display host |
| App-owned controls | `StreamPlayerController` + `StreamVideoView` | Layout, controls, track UI, and controller lifetime; use `StreamPictureInPictureController` when custom PiP is needed |
| Advanced AVKit | Retained `StreamPlayerSession` or `StreamAVPlayerView` + presentation controller | Route retention/restoration and explicit AVKit presentation lifecycle |

All three paths use the same `MediaSource`, controller, and AVFoundation playback pipeline. VOD/live semantics, cookies, user agent, bearer-authenticated HLS, and FairPlay are source configuration. `PlayerConfiguration.expensiveNetworkPlaybackPolicy` can optionally cap bitrate and/or HLS resolution on networks iOS classifies as expensive; with no policy, AVFoundation keeps its default adaptive behavior. Provider credentials and DRM server protocol remain app-owned. `PlayerConfiguration.autoplay` defaults to `false`; the demo's managed example opts in so playback begins when the source is ready.

## Demo screens and visual language

The demo uses separate routes for integration examples. These screens share page spacing, panels, palette, and action-button styles; each route retains the controls that explain its particular capability.

| Demo route | Player surface and responsibility |
| --- | --- |
| Managed player | `StreamPlayerView` with AVKit controls, VOD autoplay, and a route-level diagnostics entry. AVKit retains its native playback layout. |
| Custom controls | `StreamVideoView` with app-owned controls, track selection, fullscreen, custom-layer PiP, and diagnostics. |
| AVKit & PiP | A side-by-side integration choice between `StreamAVPlayerView` and `StreamVideoView`, with explicit presentation/PiP controls and diagnostics. |
| Live & DVR | `StreamVideoView`, live-edge seek actions, and AVFoundation timeline reporting. |
| Multiple players | Two independently controlled player instances in a responsive grid. |
| Audio & background | Playback with interruption-policy explanation and test notification actions. |
| Bearer authentication | Protected media setup and trusted-host/token inputs before playback. |
| FairPlay Streaming | FairPlay setup, player status, and provider request diagnostics. |
| HLS interstitials | AVFoundation interstitial delivery with selectable player presentation. |
| IMA / VAST ads | Client-side provider integration with an explicit per-player ad display host. |

`DemoScrollContainer`, `DemoPanel`, `DemoPlaybackActions`, and the shared action styles provide common layout and interaction patterns for scrollable examples. The managed AVKit route and fullscreen surfaces intentionally keep their player-specific presentation. Playback diagnostics currently have shared panel styling on managed, custom-controls, and AVKit/PiP routes; FairPlay has a provider-specific request report. Expanding the shared diagnostics entry point to Live/DVR, multiple players, audio, and bearer examples remains a demo follow-up.

```mermaid
flowchart TB
    Home[Demo home] --> Managed[Managed AVKit player]
    Home --> Custom[Custom controls and custom PiP]
    Home --> Presentation[AVKit and PiP comparison]
    Home --> Live[Live and DVR]
    Home --> Multiple[Multiple players]
    Home --> Audio[Audio interruptions]
    Home --> Bearer[Bearer-authenticated HLS]
    Home --> FairPlay[FairPlay Streaming]

    Managed --> Session[StreamPlayerSession]
    Session --> ManagedController[StreamPlayerController]
    Custom --> CustomController[StreamPlayerController]
    Presentation --> PresentationController[StreamPlayerController]
    Live --> LiveController[StreamPlayerController]
    Multiple --> ControllerA[Controller A]
    Multiple --> ControllerB[Controller B]
    Audio --> AudioController[StreamPlayerController]
    Bearer --> BearerController[StreamPlayerController]
    FairPlay --> FairPlayController[StreamPlayerController]

    Managed -. diagnostics .-> Diagnostics[Shared diagnostics panel]
    Custom -. diagnostics .-> Diagnostics
    Presentation -. diagnostics .-> Diagnostics
    FairPlay -. request report .-> FairPlayReport[FairPlay request diagnostics]

    Styles[Shared layout and action styles] -. visual styling only .-> Managed
    Styles -. visual styling only .-> Custom
    Styles -. visual styling only .-> Presentation
    Styles -. visual styling only .-> Live
    Styles -. visual styling only .-> Multiple
    Styles -. visual styling only .-> Audio
    Styles -. visual styling only .-> Bearer
    Styles -. visual styling only .-> FairPlay
```

The shared style component has no playback ownership. Each route still owns or receives its player session/controller according to that example's lifecycle needs; the multiple-player route intentionally creates two independent controllers.

The following captures are shared with the README. They illustrate the home and managed-player entry points; the route table above describes the other demos.

<table>
  <tr>
    <td align="center"><strong>Player showcase</strong><br><img src="Screenshots/home-iphone-duo.png" alt="StreamKit demo home screen" width="520"></td>
    <td align="center"><strong>Managed AVKit fullscreen</strong><br><img src="Screenshots/managed-player-fullscreen-iphone-duo.png" alt="Managed AVKit player in fullscreen" width="300"></td>
  </tr>
</table>

## Concurrency and Injection Boundaries

- Public controller/session operations and the AVFoundation engine are `@MainActor` isolated. SwiftUI state should be updated on the main actor.
- `snapshots` is an `AsyncStream`; the stream itself does not actor-isolate its consumer. UI consumers must iterate it from a main-actor task or explicitly hop to the UI actor before mutating view state.
- Engine events carry a source generation. The controller ignores events from replaced loads, and its play/pause and seek generations prevent stale async completions from overriding newer requests.
- `PlaybackEngine` and `AudioInterruptionSource` are internal seams injected by tests. They are not public backend/plugin APIs. The public injection point for app policy is `AudioPlaybackFocusCoordinator`; the host may share it across controllers that should arbitrate playback.
- There is one AVPlayer/engine per controller. Instances are independent unless the host explicitly shares the audio-focus coordinator or a PiP controller for the matching rendered player.

## Public API Models and Contracts
- `PlaybackIntent`: Describes what the application wants (play/pause)
- `PlaybackPhase`: Describes what the player is currently doing
- `PlaybackSnapshot`: Captures playback state at a point in time
- `PlaybackFailure`: Carries normalized playback error information
- `MediaBearerAuthentication`: Supplies per-resource bearer tokens scoped to exact HTTPS hosts
- `FairPlayConfiguration` and `FairPlayLicenseProvider`: Bind a source to the app-owned FairPlay certificate/content-ID/license-server integration

Public declarations are grouped under `Sources/StreamKit/PublicAPI/` by playback, media, advertising, presentation, and diagnostics. Engine implementations, reducers, and coordination helpers live under `Sources/StreamKit/Internal/`. These folders clarify ownership; Swift access control remains the authority for visibility.

## Separation of Concerns
- **PlaybackIntent** (application-driven) is independent of **PlaybackPhase** (player-driven)
- Intent does not change automatically based on buffering or transient states
- Phase reflects actual player state regardless of application requests

## Playback Coordinator
- `StreamPlayerController` reconciles Intent and Phase to drive playback behavior
- Playback resumes after buffering when intent is `.play`
- Playback remains paused after buffering when intent is `.pause`
- State changes are published through playback snapshots
- Each controller consumes interruption events from an injected `AudioInterruptionSource`. The system adapter owns the iOS/tvOS notification subscription and translates notifications into small `Sendable` events; the controller applies policy, pauses its own engine, and conditionally resumes when the interruption ends. Resumption requires a prior play intent, the configured policy, and the platform's `shouldResume` indication.

## Audio Session Ownership
- `AVAudioSession` is process-wide; the host app owns its category, mode, activation, and background-audio capability.
- StreamKit observes interruptions per controller. The adapter owns and removes its notification observer during `shutdown()`, while tests inject a controllable source without depending on global notification state.
- `PlayerConfiguration.automaticallyResumesAfterAudioInterruption` defaults to `true`; explicit user pause during an interruption prevents resumption.
- Every live controller independently observes the same process-wide interruption. Controllers that share an `AudioPlaybackFocusCoordinator` also share an app-scoped single-active-player policy: a new play request pauses the previously focused StreamKit controller. Without a coordinator, controllers remain independent. The coordinator does not configure `AVAudioSession` or arbitrate audio with other apps.
- `AVAudioSession` is a shared singleton. The host app owns category, mode, activation, mixing, route, and background-audio decisions; StreamKit only observes interruption events and coordinates its own controllers when the host opts in. Apple recommends deferring activation until playback begins when possible.
- Live timeline updates are sampled from `AVPlayerItem.currentTime()`, `currentDate()`, and `seekableTimeRanges`. Ranges may be discontinuous; the newest range end is the current seekable-window boundary, not a promise of zero latency. AVFoundation may stop refreshing live seekable ranges while paused unless extra live network activity is enabled, which has a power cost.
- The demo configures `.playback` / `.moviePlayback`, activates the session asynchronously on iOS 27+ (and off the main thread on earlier supported releases), and opts into the `audio` background mode. A consuming app must configure its own target similarly if it needs background audio.
- The demo's synthetic interruption controls exercise notification translation and controller policy; they do not emulate iOS audio routing, Siri, calls, or background execution.

## Runtime architecture diagram

```mermaid
flowchart LR
    App[Host app or StreamKit demo] -->|MediaSource + configuration| Session[Optional StreamPlayerSession facade]
    Session --> Controller[StreamPlayerController]
    App -->|Advanced custom-control path| Controller
    Controller --> Engine[AVFoundation playback engine]
    Engine --> Asset[AVURLAsset and AVPlayerItem]
    Asset --> Player[AVPlayer renders media]
    Engine -->|clear or ordinary HTTPS| Native[AVFoundation native loading]
    Engine -->|bearer-authenticated HLS| Loader[Authenticated resource loader]
    Loader --> TokenProvider[Host token provider]
    Loader --> Origin[HLS origin]
    Asset -->|FairPlay key request| KeySession[FairPlayContentKeySession]
    KeySession --> Exchange[FairPlayKeyExchange]
    Exchange --> Provider[Host FairPlayLicenseProvider]
    Provider --> Certificate[App certificate source]
    Provider --> License[License service]
    License -->|CKC bytes| Provider
    Provider --> Exchange
    Exchange -->|CKC| KeySession
    KeySession -->|AVContentKeyResponse| Asset
    Engine --> Snapshots[Playback snapshots]
    Controller --> Snapshots
    Controller -->|same AVPlayer output| CustomView[StreamVideoView and app-owned controls]
    App -->|retains for playback session| CustomPiP[StreamPictureInPictureController]
    CustomPiP -->|owns PiP transition and source layer| CustomView
    Controller -->|same AVPlayer output| SystemView[StreamAVPlayerView using AVPlayerViewController]
    Session -->|owns with the session| SystemPiP[StreamAVPlayerPresentationController]
    App -->|retains session above route for cross-route PiP| Session
    App -->|retains for direct AVKit integration| SystemPiP
    SystemPiP -->|delegate and restoration lifecycle| SystemView
    SystemPiP -->|restore route before completion| App
    KeySession -. redacted key result .-> Diagnostics[Optional host diagnostics]
```

The diagram shows ownership and data flow, not a deployment topology. FairPlay certificate retrieval, key-identifier mapping, license HTTP/authentication, and response-envelope parsing belong to the host provider. The demo's Axinom provider is sample-only. The Axinom public test vector has now played successfully in a live demo run; production-provider and lifecycle acceptance checks remain open.

`StreamVideoView` renders a controller into an `AVPlayerLayer` for app-owned controls. A `StreamPictureInPictureController` coordinates PiP for those custom surfaces; share one instance across views rendering the same controller, and start PiP in response to a user action. The host must retain both controllers in an owner that outlives the player route while PiP is active. The PiP controller retains the source layer until AVKit reports stop or failed start. `try await stopAndWaitUntilStopped()` is the shutdown barrier: await it before shutting down or replacing the playback controller. If the wait is cancelled, it throws while AVKit continues the stop request; retain playback and wait again before shutdown.

`StreamAVPlayerView` is an AVKit-backed surface that provides Apple's standard controls and system PiP/AirPlay affordances where supported. `StreamPlayerSession` is the managed facade: it creates the controller, loads the supplied source, publishes snapshots, and owns the AVKit presentation controller. `StreamPlayerView` renders that session. Its `shutdown()` waits for PiP to finish before releasing playback. Retain the session above the player route if playback or PiP must survive route removal. Supply a restoration handler when the host needs to restore its navigation route; the default reports that no restoration occurred. For custom controls, use `StreamPlayerController` and `StreamVideoView` directly. The host owns process-wide audio-session configuration and the app's `audio` background mode.

## Advertising architecture

Client-side advertising and HLS interstitials are separate delivery paths. The client-side contracts live in core; provider SDKs live in optional adapter packages. `StreamKitIMA` adapts Google IMA and is not a dependency of the core `StreamKit` product.

```mermaid
flowchart TB
    HostApp[Host app] -->|creates and retains when needed| ManagedSession[StreamPlayerSession]
    ManagedSession -->|owns| Controller[StreamPlayerController]
    HostApp -->|configures MediaSource| Controller
    HostApp -->|mounts for custom surfaces| AdHost[ClientSideAdContainerHost]
    Controller -->|owns per player| AdContainer[ClientSideAdContainer]
    AdHost -->|attaches to| AdContainer
    Controller -->|calls for each client-side source load| Provider[GoogleIMAAdProvider in StreamKitIMA]
    Provider -->|creates independent session| IMASession[GoogleIMAAdSession]
    IMASession -. conforms to .-> Contract[ClientSideAdSession]
    IMASession -->|emits break events| Controller
    IMASession -->|binds player and display container| IMASDK[Google IMA SDK]
    AdContainer -->|renders over content| Surface[Player surface]
    Controller -->|same AVPlayer| Surface
    Surface --> Video[StreamVideoView]
    Surface --> AVKit[StreamAVPlayerView]
    Surface --> Managed[StreamPlayerView]
    Managed -->|mounts automatically for client-side ads| ManagedAdHost[ClientSideAdContainerHost]
    ManagedAdHost --> AdContainer
    HLS[HLS interstitial metadata] -->|AVFoundation event monitor| Controller
```

`StreamPlayerSession` constructs and owns its `StreamPlayerController`; the controller owns its `ClientSideAdContainer` and coordinates the provider session for that player's active source. Both managed `StreamPlayerView` initializers automatically mount `ClientSideAdContainerHost` when the current source uses client-side ads. For direct `StreamVideoView` or `StreamAVPlayerView` composition, the host app mounts `ClientSideAdContainerHost(container:)` alongside the matching surface. The host is only mounted for client-side ads; HLS interstitials do not need this display container.

The IMA adapter waits for the container to become displayable, then creates an IMA display container from the host view and view controller and binds the ad playhead to that player's `AVPlayer`. This gives concurrent players separate IMA loaders/managers and separate display containers. Source replacement invalidates the previous session through controller lifecycle handling. Adapter error logging keeps the error type and numeric code and omits the raw IMA message, which may contain request or response details.

HLS interstitials do not pass through `ClientSideAdProvider` or `StreamKitIMA`. AVFoundation observes interstitial events from the HLS item, and StreamKit maps them into common ad-break state. Public IMA and HLS sample routes have been exercised across the managed, AVKit, and custom video surfaces on one iPhone; production ad-tag and broader device/OS lifecycle acceptance remains open.

### Managed-player feature coverage and ownership

The managed facade changes the **presentation and session-lifecycle entry point**, not the playback engine or source capabilities. A `MediaSource` is loaded by the same controller and engine whether it is presented by `StreamPlayerView`, `StreamAVPlayerView`, or `StreamVideoView`.

| Capability | Managed-player setup | Host-app responsibility |
| --- | --- | --- |
| VOD | Pass a source with `.onDemand` (or leave the kind `.unspecified` if live semantics are not needed). | Supply a playable URL/file. |
| Live and DVR | Pass a source with `.live`; the timeline reports AVFoundation's seekable ranges, and live-edge seeking is available when the stream exposes a seekable window. | Identify the source as live and decide how the UI exposes DVR seeking. |
| Cookies and user agent | Set `cookies` and/or `userAgent` on `MediaRequestConfiguration`. | Supply cookie values and the desired user agent. Authenticated loading uses only explicitly supplied cookies. |
| Bearer-authenticated HLS | Set `MediaRequestConfiguration.bearerAuthentication` on the source. | Provide an async token provider and exact trusted HTTPS media hosts. |
| FairPlay-protected HLS | Set `MediaRequestConfiguration.fairPlay` on the source. | Implement `FairPlayLicenseProvider` for certificate acquisition, content-ID mapping, license-server authentication/protocol, and CKC parsing. |
| Bearer media auth plus FairPlay | Configure both fields on the same `MediaRequestConfiguration` when the origin and key service each require their respective authorization. | Keep media-token authorization separate from license-server authorization. |
| Standard controls and PiP | Render with `StreamPlayerView`; optionally enable automatic PiP on app background. | Retain a `StreamPlayerSession` above the route and provide restoration behavior if playback/PiP must survive navigation. |
| Custom controls | Use `StreamPlayerController` with `StreamVideoView`. | Build controls and own the view/session lifecycle. |

The managed view does not supply DRM credentials or infer whether a URL is live. This is intentional: content type and provider-specific authorization are input configuration, while playback orchestration and AVKit presentation remain SDK responsibilities. Copyable setup examples for each managed option are in the README's [Quick Start](../README.md#quick-start). The demo's managed route uses autoplay for a ready-to-watch VOD example; its bearer and Axinom FairPlay screens use the lower-level controller path to expose those provider workflows and diagnostics. Their configured `MediaSource` values can be passed to `StreamPlayerView(source:)` or a retained `StreamPlayerSession` without changing the DRM/authentication pipeline.

## Platform Boundary
- StreamKit's playback engine and AVFoundation presentation surfaces build for iOS 18+ and tvOS 18+.
- SwiftUI managed, AVKit, custom-layer, and PiP APIs are compiled for both platforms; their remote-control, fullscreen, focus, and PiP behavior still needs Apple TV runtime acceptance.
- The iOS demo app remains iOS-only. [The tvOS showcase](../Examples/StreamKitTVOSShowcase/) demonstrates managed AVKit playback and custom controls using tvOS focus navigation.
- The optional IMA adapter is a separate package and needs a tvOS-specific adapter/dependency before its tvOS path is supported.
- macOS and watchOS are not declared package platforms.

## Diagnostics and logging

- `PlaybackSnapshot` is the current-state API; `PlaybackDiagnosticEvent` is a separate, low-volume transition history.
- The `@MainActor` controller normalizes load, readiness, buffering, failure, completion, interruption, and safe FairPlay outcomes. Engine events remain internal and are filtered by source generation before publication.
- `PlaybackDiagnosticsBroadcaster` retains bounded history for late subscribers and fans out through bounded `AsyncStream` buffers. Delivery is best-effort; a sequence gap or a first event with sequence greater than one shows that history is incomplete. It is not durable storage.
- The managed `StreamPlayerSession` forwards its controller's stream. It does not own a second event model or logger.
- Events omit source URLs, headers, credentials, content identifiers, DRM payloads, provider response text, and raw error descriptions. FairPlay failure events include a numeric code only; the existing optional FairPlay callback remains separate.
- StreamKit is silent by default and has no logger manager. Host apps may adapt events to `Logger` or an analytics provider.
- `PlaybackMetricEvent` is a separate bounded stream backed by `AVPlayerItem.allMetrics()`. It normalizes request timings/response details, startup, stalls, variant switches, and playback summaries. Separating it from low-volume lifecycle diagnostics prevents HLS request traffic from displacing lifecycle events. URLs, server addresses, rendition identifiers, and raw AVFoundation values are not exposed.

## Authenticated Media Requests
- Regular HTTPS media continues through AVFoundation's native `AVURLAsset` loading path.
- Bearer-authenticated media uses an `AVAssetResourceLoader` owned by the playback engine.
- HLS playlist references are rewritten to the resource-loader scheme so tokens can be requested for segments, keys, and child playlists.
- The async token provider is called per resource, allowing the host app to refresh credentials.
- A `401` or `403` response fails that resource request; StreamKit does not automatically retry it. The host controls credential refresh and can start a new load with updated authorization when appropriate.
- Exact host allowlisting and HTTPS-only transport prevent credentials from being sent to unrelated or cleartext origins.
- The authenticated loader uses an ephemeral URL session with automatic cookie storage disabled; only explicitly configured `MediaCookie` values are attached.
- Finite authenticated byte ranges require HTTP `206` and a matching `Content-Range`; nonzero requests through end-of-resource use an open-ended `Range`. The loader verifies response extent and byte count before finishing the AVFoundation request, and does not treat a ranged response's selected-byte count as the full resource length.
- The demo presents bearer-authenticated playback as a separate example. It is prefilled with a public Mux HLS stream so ordinary playback can be checked without credentials; supplying a token enables the bearer-authenticated path for a protected origin. The public sample does not verify bearer authentication.
- Autoplay keeps the snapshot at `.ready` with `.play` intent until AVFoundation reports `.playing` or `.waiting`, so observed phase reflects the engine instead of the play request.
- Calling `play()` after `.ended` seeks to zero first when the source has a known finite duration. The controller validates the source generation and current play intent after the asynchronous seek, so a replacement or explicit pause cannot be overridden by the late seek completion. Unknown-duration items are not implicitly rewound.
- Play/pause commands carry a controller command generation across asynchronous engine calls. When a stale command completes, the controller reconciles the engine to the latest intent and checks again if a newer command arrives during reconciliation. This prevents a late pause from permanently overriding a newer play (and vice versa). Commands are not globally serialized; an engine must apply each physical side effect before its async method completes.
- AVPlayer time-control observations are checked against the current observed status before publication. Initial `.paused` while an item is still loading is ignored, and the controller ignores `.paused` events that are invalid for its current phase.
- Timeline ranges are sampled alongside playback-time updates. Paused live range refresh is an explicit `PlayerConfiguration` opt-in because AVFoundation may use network and power resources to keep `seekableTimeRanges` current while paused; otherwise a published live timeline can become stale during a pause. See Apple's [`canUseNetworkResourcesForLiveStreamingWhilePaused`](https://developer.apple.com/documentation/avfoundation/avplayeritem/canusenetworkresourcesforlivestreamingwhilepaused) documentation.
- Cancellation from `MediaBearerAuthentication`'s async token provider is preserved as task cancellation rather than being normalized into a generic authentication failure.
- Demo track choices are cached per source revision. A source replacement clears selections and track lists; late track-discovery results from the previous revision are discarded.

## Demo playback-session ownership
- The standalone demo's `StandalonePlayerDemoSession` owns the controller, custom PiP controller, current snapshot, and track state above the player route. The route reports appearance/disappearance; the session pauses and performs terminal shutdown only after the route has disappeared and custom PiP is inactive.
- The demo retains its session at the app's home/root view so SwiftUI route reconstruction does not destroy active playback ownership. Since `shutdown()` is terminal, entering the route after cleanup creates a fresh controller/session.
- This is an example ownership policy, not an SDK requirement. A host app should place the session/coordinator at the scope matching its own background, navigation, and PiP policy.

## FairPlay key loading
- The playback engine owns one `FairPlayContentKeySession` per FairPlay-enabled media item and attaches its `AVURLAsset` as the key recipient.
- `FairPlayContentKeySession` delegates certificate acquisition, content-ID mapping, and SPC-to-CKC server exchange through the `Sendable` app-provided `FairPlayLicenseProvider`.
- StreamKit uses AVFoundation's `AVContentKeySession` API for key loading. It handles initial and renewal requests and removes/cancels the per-item session resources on replacement, cancellation, or shutdown.
- License-server HTTP, server authentication, response-envelope parsing, and certificate retrieval/caching stay outside the core SDK. This keeps DRM vendor dependencies out of StreamKit and makes the provider mockable.
- The bearer loader and FairPlay session are separate. Bearer authentication covers HLS media resources; the FairPlay provider independently authenticates license requests. A source can configure both when required.
- The demo's Axinom FairPlay test adapter is sample-only: it fetches a configured certificate, strips `skd://` from the Axinom key identifier, posts the SPC, and supplies the public test token in `X-AxDRM-Message`. It uses standard `URLSession` and is not a dependency of the StreamKit package. The public test token is embedded only for Axinom's public test asset; diagnostics do not log it. The UI displays request stage and safe HTTP/AxDRM error diagnostics.
- `FairPlayConfiguration` can optionally deliver redacted content-key response accepted/failed events to the host for diagnostics. It excludes content identifiers and DRM payloads; the sample uses it to tell key-response processing apart from later media buffering.
- Persistable/offline keys are rejected as unsupported in this first slice. Playback of Axinom's public FairPlay test vector is verified in a live demo run. Provider-specific renewal, expiry, cancellation, source replacement, and production FPS materials still require validation.
