# StreamKit

A reusable Swift media-player SDK for iOS 18+ and tvOS 18+ built with Swift 6.4. StreamKit provides independent playback instances with state observation, track selection, and clean resource management. tvOS support is being brought up on `TVossupport/platform-enablement`; package compilation is verified, while Apple TV runtime validation remains open.

## Requirements

- iOS 18.0 or later
- tvOS 18.0 or later (support bring-up in progress)
- Swift 6.4 toolchain

The package supports iOS 18 or later and tvOS 18 support is being validated. The iOS demo currently targets iOS 26.5; the Apple TV showcase has a separate tvOS 18 target.

## Installation

### Swift Package Manager

1. In Xcode, select File > Add Packages...
2. Enter the repository URL: `https://github.com/issawi-iheb/StreamKit`
3. Choose the `StreamKit` package product
4. Add to your target

## Choose Your Player Surface

StreamKit offers three integration levels:

- **Managed player — easiest:** `StreamPlayerView(source:)` creates a session, loads the source, and presents AVKit's standard controls and Picture in Picture. Use `PlayerConfiguration(autoplay: true)` if playback should start when ready.
- **Custom player — app-owned controls:** `StreamPlayerController` plus `StreamVideoView` gives your app control over layout, controls, and custom-layer Picture in Picture.
- **Advanced AVKit integration — explicit lifecycle:** retain a `StreamPlayerSession`, or combine `StreamAVPlayerView` with a controller and presentation controller when your app needs to coordinate navigation, restoration, and PiP ownership itself.

Start with the managed player unless you need app-owned controls or explicit presentation lifecycle handling. VOD, live/DVR, bearer-authenticated HLS, cookies, user agent, and FairPlay are configured on `MediaSource`; choosing the managed entry point does not remove those capabilities. See [Architecture.md](Documentation/Architecture.md) for ownership boundaries.

## Package organization

The package groups exported declarations under `Sources/StreamKit/PublicAPI/`, organized by playback, media, advertising, diagnostics, and presentation. Playback engines, state coordination, media loaders, and platform helpers live under `Sources/StreamKit/Internal/`. The folder names make ownership easier to navigate; Swift access modifiers determine what clients can use. Tests follow the same feature areas under `Tests/StreamKitTests/`. See [Contributing.md](Documentation/Contributing.md) for the source map and guidance on where changes belong.

## Demo tour

The demo keeps the integration paths distinct while sharing a consistent visual system for navigation cards, setup panels, and playback actions.

| Demo route | What it demonstrates |
| --- | --- |
| Managed player | Ready-to-play VOD using `StreamPlayerView` and AVKit's standard controls, fullscreen, and PiP. |
| Custom controls | App-owned playback, seeking, track selection, fullscreen, custom PiP, and playback diagnostics. |
| AVKit & Picture in Picture | AVKit presentation versus the custom surface, with explicit PiP and restoration behavior. |
| Live & DVR | Live source configuration, live-edge seeking, and observed seekable timeline. |
| Multiple players | Two independent controllers and player surfaces running together. |
| Audio & background | Interruption policy, playback intent, and simulated interruption notifications. |
| Bearer authentication | HTTPS media URL, trusted hosts, and optional bearer token setup. |
| FairPlay Streaming | Axinom test configuration, protected playback, and FairPlay request diagnostics. |
| HLS interstitials | AVFoundation-managed HLS interstitial events and the selected player surface. |
| IMA / VAST ads | Optional `StreamKitIMA` provider, with an ad container mounted over the matching player. |

The screenshots below are also embedded in the [architecture overview](Documentation/Architecture.md#demo-screens-and-visual-language), alongside the route and component ownership map.

## Screenshots

These are captures from the StreamKit demo running in the iPhone Duo simulator. The home screen shows the responsive player showcase; the managed-player capture shows AVKit fullscreen during playback.

<table>
  <tr>
    <td align="center"><strong>Player showcase · iPhone Duo</strong><br><img src="Documentation/Screenshots/home-iphone-duo.png" alt="StreamKit demo home screen on iPhone Duo" width="520"></td>
    <td align="center"><strong>Managed AVKit fullscreen · iPhone Duo</strong><br><img src="Documentation/Screenshots/managed-player-fullscreen-iphone-duo.png" alt="Managed AVKit player in fullscreen during playback on iPhone Duo" width="300"></td>
  </tr>
</table>

The managed-player screenshot was captured by a passing `testManagedPlayerCanEnterAndExitFullscreen` UI test on the iOS 27.1 iPhone Duo simulator. For the current fullscreen-exit device result and its limits, see the [current branch code audit](AUDIT_REPORTS/13_CURRENT_BRANCH_CODE_AUDIT.md).

## Quick Start

```swift
import StreamKit
import SwiftUI

@MainActor
struct PlayerRoute: View {
    let source: MediaSource

    var body: some View {
        StreamPlayerView(source: source)
    }
}
```

Create the route with `PlayerRoute(source: MediaSource(url: videoURL))`. This is the normal VOD path: the managed view loads the source automatically, and AVKit's standard controls let the viewer start playback. The managed surface does not select or limit media features. Configure the `MediaSource` first, then pass it in; VOD/live semantics, cookies, user agent, bearer authentication, and FairPlay all travel through the same source configuration used by `StreamPlayerController`.

### Choose VOD or live

Mark live content explicitly. StreamKit does not infer it from duration or seekable ranges; `.live` enables live timeline semantics and live-edge seeking when supported by the stream.

```swift
let vod = MediaSource(url: vodURL, presentationKind: .onDemand)
let live = MediaSource(url: liveHLSURL, presentationKind: .live)

StreamPlayerView(source: vod) // or StreamPlayerView(source: live)
```

`PlayerConfiguration.autoplay` defaults to `false`, so AVKit's controls wait for the viewer to start playback. To start automatically once ready, pass `configuration: PlayerConfiguration(autoplay: true)` to `StreamPlayerView(source:configuration:)` or `StreamPlayerSession`. The demo's managed-player example opts in; the package default remains off. Live seekable ranges are sampled during playback updates; while paused, the last reported range may become stale because AVFoundation may stop updating live state. If the UI must keep the live/DVR window current while paused, opt in with `keepsLiveTimelineCurrentWhilePaused: true`. Apple notes this can use additional network and power resources, so it stays off by default ([AVPlayerItem documentation](https://developer.apple.com/documentation/avfoundation/avplayeritem/canusenetworkresourcesforlivestreamingwhilepaused)).

### Limit quality on expensive networks

AVPlayer adapts HLS variant selection to current network conditions by default. To limit cellular or another network iOS classifies as expensive, optionally set a bitrate cap, a resolution cap, or both. AVPlayer continues choosing variants adaptively within those limits; this is not a manual poor/medium/Wi-Fi classifier. With no policy configured, playback keeps AVFoundation's defaults.

```swift
let networkPolicy = ExpensiveNetworkPlaybackPolicy(
    maximumBitRate: 2_000_000,
    maximumResolution: CGSize(width: 1280, height: 720)
)

let configuration = PlayerConfiguration(
    expensiveNetworkPlaybackPolicy: networkPolicy
)

StreamPlayerView(source: vod, configuration: configuration)
```

The bitrate is in bits per second. The resolution limit applies to HLS. AVFoundation may use a lower bitrate or resolution when the available variants cannot meet the requested cap. See Apple's [`preferredPeakBitRateForExpensiveNetworks`](https://developer.apple.com/documentation/avfoundation/avplayeritem/preferredpeakbitrateforexpensivenetworks) and [`preferredMaximumResolutionForExpensiveNetworks`](https://developer.apple.com/documentation/avfoundation/avplayeritem/preferredmaximumresolutionforexpensivenetworks) documentation.

### Add bearer authentication and FairPlay

The managed view accepts the same request configuration. The host app supplies its token provider and its FairPlay provider; StreamKit routes media and key requests through the existing playback engine.

```swift
let mediaAuthentication = MediaBearerAuthentication(
    trustedHosts: ["video.example.com", "cdn.example.com"]
) { resourceURL in
    try await accountSession.validMediaToken(for: resourceURL)
}

let source = MediaSource(
    url: protectedHLSURL,
    requestConfiguration: MediaRequestConfiguration(
        bearerAuthentication: mediaAuthentication,
        fairPlay: FairPlayConfiguration(licenseProvider: appFairPlayProvider)
    ),
    presentationKind: .onDemand
)

StreamPlayerView(source: source)
```

Both authentication settings are optional and independent. Add bearer authentication only when the HLS origin requires it; add FairPlay only for FairPlay-protected content. Bearer tokens authorize HLS media resources on the exact trusted HTTPS hosts. The FairPlay provider separately handles the certificate, key-ID/content-ID mapping, license-server authentication and protocol, and CKC response parsing. If the host's license server also needs credentials, provide them inside `appFairPlayProvider`.

The same `MediaRequestConfiguration` can also carry explicitly scoped cookies and a user agent when your service requires them:

```swift
let requestConfiguration = MediaRequestConfiguration(
    cookies: [MediaCookie(name: "session", value: sessionCookie,
                          domain: "video.example.com")],
    userAgent: "ExampleApp/1.0",
    bearerAuthentication: mediaAuthentication,
    fairPlay: FairPlayConfiguration(licenseProvider: appFairPlayProvider)
)
```

Pass this as `requestConfiguration: requestConfiguration` when constructing `MediaSource`. The isolated authenticated HLS loader uses only explicitly supplied cookies; it does not import cookies from the app's shared URL session store.

### Picture in Picture and session ownership

AVKit supplies standard playback controls and the system Picture in Picture affordance where supported. For a player that lives only on its current screen, use `StreamPlayerView(source:)`; it owns and shuts down its session when removed, after active PiP stops. To keep playback alive across navigation and restore the player route when PiP closes, retain a `StreamPlayerSession` in a parent that outlives that route and provide a restoration handler:

```swift
import SwiftUI
import StreamKit

@MainActor
struct PlayerHost: View {
    let source: MediaSource
    @State private var session: StreamPlayerSession?
    @State private var isPlayerPresented = false
    @State private var restorationCompletion: (@Sendable (Bool) -> Void)?

    var body: some View {
        NavigationStack {
            Button("Play video", action: openPlayer)
                .navigationDestination(isPresented: $isPlayerPresented) {
                    if let session {
                        StreamPlayerView(session: session)
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    Button("Close") { isPlayerPresented = false }
                                }
                            }
                            .onAppear {
                                restorationCompletion?(true)
                                restorationCompletion = nil
                            }
                            .onDisappear {
                                releaseSessionWhenRouteCloses(session)
                            }
                    }
                }
        }
    }

    private func openPlayer() {
        if session != nil {
            isPlayerPresented = true
            return
        }

        session = StreamPlayerSession(
            source: source,
            automaticallyStartsPictureInPictureWhenLeavingApp: true,
            restorationHandler: { completion in
                guard !isPlayerPresented else {
                    completion(true)
                    return
                }
                restorationCompletion = completion
                isPlayerPresented = true
            }
        )
        isPlayerPresented = true
    }

    private func releaseSessionWhenRouteCloses(_ session: StreamPlayerSession) {
        guard !isPlayerPresented else { return }

        Task { @MainActor in
            try? await session.waitUntilPictureInPictureStops()
            guard !isPlayerPresented, self.session === session else { return }
            self.session = nil
            try? await session.shutdown()
        }
    }
}
```

The sample keeps the session in `PlayerHost`, outside the navigation destination. When PiP asks to restore the interface, the handler presents the route and the destination calls the completion after it appears. If the user closes the route while PiP is active, the host retains the session until PiP stops; if PiP is idle, it shuts playback down. AVKit requires the host to report successful restoration only after its interface is available ([standard-player restoration](https://developer.apple.com/documentation/avkit/adopting-picture-in-picture-in-a-standard-player)).

Configure and activate the host app's audio session before starting playback, and enable **Audio, AirPlay, and Picture in Picture** under the target's Background Modes capability:

```swift
import AVFAudio

let audioSession = AVAudioSession.sharedInstance()
try audioSession.setCategory(.playback, mode: .moviePlayback)
try audioSession.setActive(true)
```

Handle configuration errors in your app. Apple documents the playback audio category and background capability in [Configuring your app for media playback](https://developer.apple.com/documentation/avfoundation/configuring-your-app-for-media-playback). Automatic PiP is opt-in and applies when the inline player is the primary content; users can also disable automatic PiP in system settings. For custom controls, use `StreamPlayerController` with `StreamVideoView`; for direct control of AVKit presentation, use `StreamAVPlayerView` with a retained presentation controller.

Keep `StreamPlayerSession` in an owner above the player route when playback or Picture in Picture must survive route changes. `shutdown()` waits for PiP to stop before releasing playback; if that wait is cancelled, the session stays alive.

## State Observation

Observe playback state changes using the `snapshots` property, which provides an `AsyncStream<PlaybackSnapshot>`:

```swift
// Start observation (typically in init or viewDidLoad)
let snapshotStream = controller.snapshots
Task { @MainActor in
    for await snapshot in snapshotStream {
        // Handle state transitions:
        // snapshot.phase: .idle, .loading, .ready, .playing, .paused, .waiting, .ended, .failed
        // snapshot.currentTime: current playback position in seconds
        // snapshot.duration: total media duration in seconds (if available)
        // snapshot.intent: .play or .pause (application requested state)
        // snapshot.failure: error details if phase is .failed
    }
}

// To stop observation when no longer needed:
// The stream automatically ends when the controller is shut down
// or you can break from the loop/task as needed
```

The controller publishes snapshots from the MainActor. `AsyncStream` does not isolate its consumer, so UI code should consume snapshots from a MainActor task (as shown above) or explicitly hop to the UI actor before updating view state.

## Playback Diagnostics

Use `diagnosticEvents` for a history of notable playback transitions. Snapshots remain the current-state API for UI; diagnostics do not repeat playback-time updates.

```swift
import OSLog

let logger = Logger(subsystem: "com.example.app", category: "Playback")
let diagnostics = controller.diagnosticEvents
Task { @MainActor in
    for await event in diagnostics {
        switch event.kind {
        case .loadStarted:
            logger.info("Load started")
        case .ready:
            logger.info("Media is ready")
        case .bufferingStarted:
            logger.info("Buffering started")
        case let .bufferingEnded(duration):
            logger.info("Buffering ended after \(duration, privacy: .public) seconds")
        case let .playbackFailed(code):
            logger.error("Playback failed: \(String(describing: code), privacy: .public)")
        default:
            break
        }
    }
}
```

The stream includes bounded recent history followed by live events. Delivery is best-effort: if a subscriber falls behind, events may be dropped. A sequence gap, or a first event with a sequence greater than one, means the received history is incomplete. UI consumers should iterate from a MainActor task. `StreamPlayerSession.diagnosticEvents` forwards the controller's events, including startup activity that occurred during managed-session creation.

### AVFoundation performance metrics

`controller.metrics` and `session.metrics` expose a separate bounded stream backed by Apple's [AVMetrics API](https://developer.apple.com/documentation/avfoundation/avmetrics), available on iOS 18 and tvOS 18. It reports generic resource requests and HLS playlist, segment, and content-key request timings and response details when AVFoundation provides them, startup completion, stalls, variant-switch outcomes, and the final playback summary, including time-weighted average and peak bitrate. Request fields are normalized; URLs, server addresses, headers, rendition identifiers, and raw AVFoundation objects are omitted. Progressive streams may provide generic request metrics without HLS-specific segment events. This is an observability stream, not a replacement for lifecycle diagnostics; it is best-effort and slow subscribers can miss events.

```swift
for await metric in controller.metrics {
    switch metric.kind {
    case let .playbackSummary(summary):
        print("Average bitrate: \(summary.timeWeightedAverageBitrate) bits/s")
        print("Stalls: \(summary.stallCount)")
    case let .resourceRequest(_, _, requestDuration, _, _, bytes, status, _):
        print("Request: \(requestDuration)s, bytes: \(String(describing: bytes)), HTTP: \(String(describing: status))")
    default:
        break
    }
}
```

Events contain normalized categories and safe values. They omit media URLs, request headers, credentials, DRM payloads, provider response text, and raw AVFoundation error descriptions. StreamKit does not write them to a logger or send them to a service. The host app chooses whether to adapt them to Apple's `Logger`, an analytics SDK, or a support report. Do not add sensitive values back when formatting logs.

## Playback Controls

### Play
```swift
try await controller.play()
```
- Throws if no media is loaded or playback fails
- If media is loading, sets intent to play (playback starts when ready)
- If the current item has ended and has a known finite duration, seeks to the start and resumes after the seek completes. Unknown-duration media is not rewound automatically.

### Pause
```swift
await controller.pause()
```
- Never throws
- Pauses playback if playing, otherwise sets intent to pause

### Seek
```swift
try await controller.seek(to: 85.5) // Seek to 85.5 seconds
```
- Requires media to be ready (not idle, loading, or failed)
- Throws if seeking fails or controller is shut down

## Audio and Subtitles

### Discover Tracks
```swift
let audioTracks = try await controller.availableAudioTracks()
let subtitleTracks = try await controller.availableSubtitleTracks()
// Returns [MediaTrack] with id, type, name, languageCode properties
```

### Select Tracks
```swift
// Select audio track
try await controller.selectAudioTrack(id: "track-id-123")

// Select subtitle track or disable subtitles
try await controller.selectSubtitleTrack(id: "subtitle-track-456")
// To disable: try await controller.selectSubtitleTrack(id: nil)
```

Track selection requires media to be ready (not idle, loading, or failed).

## System Player, Picture in Picture, and Fullscreen

Use `StreamVideoView` when you want to build custom controls. For Apple's standard playback interface, including system Picture in Picture and AirPlay controls where supported, use `StreamAVPlayerView`:

```swift
@StateObject private var playbackSession = PlayerPresentationSession()

StreamAVPlayerView(
    controller: playbackSession.playerController,
    presentationController: playbackSession.presentationController,
    automaticallyStartsPictureInPictureWhenLeavingApp: false
)
.frame(height: 240)
```

Keep the playback controller and presentation controller in a session object above the player route. Report restoration success only after the route appears; report failure if the host cannot restore it. The presentation controller retains AVKit's delegate and source view controller until the PiP stop lifecycle completes.

```swift
import SwiftUI

@MainActor
final class PlayerPresentationSession: ObservableObject {
    @Published var isPlayerPresented = false
    let playerController = StreamPlayerController()
    private var isPlayerRouteVisible = false
    private var restorationCompletions: [@Sendable (Bool) -> Void] = []

    lazy var presentationController = StreamAVPlayerPresentationController { [weak self] completion in
        guard let self else {
            completion(false)
            return
        }
        self.restorePlayerRoute(completion)
    }

    func restorePlayerRoute(_ completion: @escaping @Sendable (Bool) -> Void) {
        guard !isPlayerRouteVisible else {
            completion(true)
            return
        }

        restorationCompletions.append(completion)
        isPlayerPresented = true
    }

    func playerRouteDidAppear() {
        isPlayerRouteVisible = true
        let completions = restorationCompletions
        restorationCompletions.removeAll()
        completions.forEach { $0(true) }
    }

    func playerRouteDidDisappear() {
        isPlayerRouteVisible = false
    }

    func playerRouteRestorationFailed() {
        let completions = restorationCompletions
        restorationCompletions.removeAll()
        completions.forEach { $0(false) }
    }
}

// Keep this session above the navigation destination.
@StateObject private var playbackSession = PlayerPresentationSession()

.navigationDestination(isPresented: $playbackSession.isPlayerPresented) {
    PlayerScreen(presentationController: playbackSession.presentationController)
        .onAppear { playbackSession.playerRouteDidAppear() }
        .onDisappear { playbackSession.playerRouteDidDisappear() }
}
```

Automatic PiP is opt-in and should only be enabled when the inline player is the primary content. PiP requires device support, a playback audio session, and the app's `audio` background mode. The host app owns those settings. The demo's **AVKit Player & Picture in Picture** entry lets you switch between `StreamAVPlayerView` and custom `StreamVideoView` rendering. Automatic PiP is available in the AVKit mode; custom controls can start PiP from a user action when the controller reports that PiP is possible. The standalone custom-control demo requests landscape while fullscreen is open, then restores the orientation that was active before fullscreen.

For custom controls, share one `StreamPictureInPictureController` across every `StreamVideoView` rendering the same player. Keep both it and the `StreamPlayerController` in a session owner above the player route so route removal cannot release the PiP source or playback session:

```swift
@StateObject private var pipController = StreamPictureInPictureController()

StreamVideoView(
    controller: controller,
    pictureInPictureController: pipController
)

Button("Start PiP") {
    pipController.startPictureInPicture()
}
.disabled(!pipController.isPictureInPicturePossible)

// Before shutting down or replacing the playback controller:
Task {
    do {
        try await pipController.stopAndWaitUntilStopped()
    } catch {
        // PiP may still be active, so retain the playback controller.
        return
    }
    await controller.shutdown()
}
```

`StreamAVPlayerView` and `StreamVideoView` are alternative renderers for one controller; do not display both at the same time.

## Audio Sessions, Interruptions, and Background Playback

StreamKit observes iOS audio-session interruptions for each controller. By default, it resumes playback only when playback was requested before the interruption and iOS reports that resuming is appropriate. An explicit `pause()` during the interruption cancels automatic resumption. Set `automaticallyResumesAfterAudioInterruption: false` in `PlayerConfiguration` to disable that behavior.

`AVAudioSession` is process-wide, so the host application owns its category, mode, and activation policy. For background audio, the host must also enable the `audio` background mode in its app target. The StreamKit demo's **Audio Session & Background Playback** example shows this setup; the package cannot add app capabilities to a consuming application.

Controllers that should share a single-active-player policy can receive the same `AudioPlaybackFocusCoordinator`. A new playback request then pauses the previously focused StreamKit controller. Controllers without a shared coordinator stay independent:

```swift
let audioFocus = AudioPlaybackFocusCoordinator()
let first = StreamPlayerController(audioPlaybackFocusCoordinator: audioFocus)
let second = StreamPlayerController(audioPlaybackFocusCoordinator: audioFocus)
```

The coordinator only arbitrates among controllers that share it. The host app still owns `AVAudioSession` configuration, activation, and decisions about interruptions involving other apps.

## Live and DVR playback

Declare a source as `.live` to enable live-edge seeking and live timeline semantics. AVFoundation supplies the seekable ranges; the newest range end is a seekable-window boundary, not a guarantee of zero latency. The ranges can be discontinuous. The demo's **Live & DVR Playback** screen starts with a public [RT live HLS sample](https://rt-fra.rttv.com/live/rtfrance/playlist.m3u8), displays the current ranges and media date, and provides live-edge and behind-live seeks. Its available DVR window is controlled by the stream and can change; replace the sample URL with your own HTTPS HLS manifest to validate a specific DVR duration. If the app needs the timeline to stay fresh while paused, set `PlayerConfiguration(keepsLiveTimelineCurrentWhilePaused: true)`. AVFoundation may use network resources while paused in that mode, increasing network and power use; this setting is off by default. See Apple's [`canUseNetworkResourcesForLiveStreamingWhilePaused`](https://developer.apple.com/documentation/avfoundation/avplayeritem/canusenetworkresourcesforlivestreamingwhilepaused) documentation.

The demo displays AVFoundation's most recently reported ranges. With the default paused-timeline policy, those ranges can become stale while playback is paused; enable `keepsLiveTimelineCurrentWhilePaused` when the UI must track a moving DVR window during a pause. Verify live-window behavior against the target stream on a device.

The demo uses asynchronous audio-session activation on iOS 27 and later. On earlier supported versions, it runs the legacy activation call away from the main thread. Its simulated interruption controls exercise StreamKit's response to begin/end events; real Siri, call, route, and background behavior still needs OS/device verification.

```swift
let controller = StreamPlayerController(
    configuration: PlayerConfiguration(
        automaticallyResumesAfterAudioInterruption: true
    )
)
```

Interruption and background behavior should be validated on the target iOS versions and devices. A simulator build alone does not verify runtime audio routing or background execution.

## Lifecycle and Cancellation

### Loading Operations
Each `load(_:)` call returns a `LoadHandle`:
- `waitUntilReady()`: Async throws when media is ready to play
- `cancel()`: Requests cancellation of the loading operation; termination is cooperative and depends on the loading task checking for cancellation

### Controller Lifecycle
- Call `shutdown()` when the player is no longer needed
- Releases AVFoundation resources and ends observation streams
- Safe to call multiple times
- After shutdown, all methods will fail or return immediately

Removing a player view does not stop or shut down its controller. Put the controller in a playback-session owner whose lifetime matches the product's playback policy. Do not call `shutdown()` from renderer teardown because a renderer may disappear during fullscreen presentation or PiP.

For the custom `StreamVideoView` PiP path, request a stop and wait for AVKit's final callback before shutting down playback:

```swift
try await pictureInPictureController.stopAndWaitUntilStopped()
await controller.shutdown()
```

If the custom PiP wait is cancelled, it throws `CancellationError`; AVKit's stop request continues, but the caller must keep the playback controller alive until a later wait completes. For `StreamAVPlayerView`, AVKit owns the PiP stop action and doesn't expose a programmatic stop method. Keep the playback session alive until AVKit reports that PiP stopped, then shut it down:

```swift
try await presentationController.waitUntilStopped()
try Task.checkCancellation()
await controller.shutdown()
```

`waitUntilStopped()` only waits; it doesn't stop PiP. If its task is cancelled, it throws `CancellationError` and leaves the PiP session running. A new route creates a fresh controller after terminal shutdown.

The demo's standalone player follows this pattern: the root retains its session, the player route reports appearance and disappearance, and the session releases the controller after the route and custom PiP are both inactive. A new route creates a fresh controller after shutdown because shutdown is terminal.

## Bearer-Authenticated HLS

Use `MediaBearerAuthentication` when the media server requires an `Authorization: Bearer` token. Supply exact HTTPS host names that are allowed to receive credentials. StreamKit invokes the async token provider for the master playlist and each rewritten HLS resource, so the application can refresh credentials as needed.

```swift
let authentication = MediaBearerAuthentication(
    trustedHosts: ["video.example.com", "cdn.example.com"]
) { resourceURL in
    try await accountSession.validMediaToken(for: resourceURL)
}

let source = MediaSource(
    url: URL(string: "https://video.example.com/master.m3u8")!,
    requestConfiguration: MediaRequestConfiguration(
        bearerAuthentication: authentication
    )
)
let handle = controller.load(source)
try await handle.waitUntilReady()
```

The token provider is called for media requests, not just the initial playlist. List every exact host that may serve playlists, segments, keys, or redirects. Tokens are never sent to non-HTTPS or non-allowlisted hosts. Authenticated HLS playlists that reference insecure HTTP resources fail instead of downgrading transport. Regular HTTPS playback without bearer authentication keeps using AVFoundation's native loading path. To use this with the managed player, pass the configured `source` to `StreamPlayerView(source:)` instead of calling `controller.load(source)`; see [Add bearer authentication and FairPlay](#add-bearer-authentication-and-fairplay).

Authenticated loading uses an isolated URL session. It does not read cookies from the app's shared URL session store; pass any required cookies explicitly with `MediaRequestConfiguration` so StreamKit can apply their domain and path scope.

Bearer mode uses an AVFoundation resource loader and rewrites HLS resource URLs. Finite and open-ended byte-range responses are validated against `Content-Range`, and body bytes are bounded to the returned range. Validate it with your CDN, redirects, byte-range behavior, token refresh policy, and supported HLS features before shipping. Cookies and user-agent configuration remain available for services that use those mechanisms instead.

## FairPlay Streaming

StreamKit includes the first provider-neutral FairPlay key-loading integration. Configure `FairPlayConfiguration` on the media request and implement `FairPlayLicenseProvider` in the host app. StreamKit owns the AVContentKeySession lifecycle, SPC generation, renewal callback routing, and CKC handoff; the app owns the FairPlay certificate, key-URI/content-ID mapping, license-server authentication/protocol, and CKC envelope parsing.

```swift
let source = MediaSource(
    url: protectedHLSURL,
    requestConfiguration: MediaRequestConfiguration(
        fairPlay: FairPlayConfiguration(licenseProvider: appFairPlayProvider)
    )
)
let handle = controller.load(source)
try await handle.waitUntilReady()
```

See [FairPlay Streaming Integration](Documentation/FairPlayIntegration.md) for the provider contract and request lifecycle. The example above passes FairPlay through the managed player; the demo's dedicated Axinom screen demonstrates the same provider contract using lower-level controller APIs so the request lifecycle and diagnostics remain visible. Its public protected HLS vector is preconfigured. A user-provided live run confirmed HTTP 200 from the license endpoint, AVFoundation key acceptance, and playback reaching `.playing`. The token is included in the demo source and compiled sample solely for Axinom's public test asset; do not put production tokens in source. You can enter your own tenant values at runtime. Diagnostics omit the token and DRM payloads. This is an evaluation harness, not production credential management: use your app-approved FPS certificate and secure entitlement/token flow in production. End-to-end renewal and real entitlement-rejection behavior require provider-issued test materials. Package tests simulate provider rejection/network errors, empty CKC, cancellation, and public-error redaction; they do not simulate HTTP parsing, AVFoundation key challenges, or real renewal. Offline/persistable keys are not supported. If the HLS origin also needs bearer authorization, configure that separately; FairPlay license-server authentication remains the provider's responsibility.

## Advertising

Core StreamKit has provider-neutral client-side ad contracts and a separate HLS interstitial path. Client-side requests are configured on `MediaSource` with `MediaAdMode.clientSide`; an app can supply an adapter implementing `ClientSideAdProvider`. HLS-timed interstitials use `MediaAdMode.hlsInterstitials` and AVFoundation's interstitial event support.

Google IMA is an optional package, [`StreamKitIMA`](https://github.com/issawi-iheb/StreamKitIMA), so the core `StreamKit` package does not depend on Google IMA. The adapter creates an independent IMA loader/manager session per player source load. The app still configures the media source and provider; responsibility for mounting the display host depends on the player surface:

| Player surface | Who mounts the client-side ad host? |
| --- | --- |
| `StreamPlayerView(source:)` | StreamKit, when the source uses `.clientSide` ads. |
| `StreamPlayerView(session:)` | StreamKit, when the retained session's source uses `.clientSide` ads. |
| Direct `StreamAVPlayerView` composition | The host app mounts `ClientSideAdContainerHost(container:)` over the matching player's surface. |
| `StreamVideoView` with custom controls | The host app mounts `ClientSideAdContainerHost(container:)` over the matching player's surface. |

The managed view only adds this host for client-side ads. Ordinary playback and HLS interstitials do not use the IMA display host. Direct surface integrations remain explicit because the app owns their view hierarchy; attach the host for the same controller whose player is being displayed.

See the [advertising architecture](Documentation/Architecture.md#advertising-architecture) and the [IMA/VAST demo route](Examples/StreamKitDemo/).

## Documentation

- [Architecture Overview](Documentation/Architecture.md) - Core design principles
- [Contributor Guide](Documentation/Contributing.md) - Source map, playback flow, ownership rules, and validation commands
- [Playback State Machine](Documentation/PlaybackStateMachine.md) - Intent vs Phase details
- [Multi-Player Architecture](Documentation/MultiPlayerArchitecture.md) - Instance isolation
- [FairPlay Streaming Integration](Documentation/FairPlayIntegration.md) - Provider contract and protected HLS flow
- [Supported Platforms and Release Policy](Documentation/ReleasePolicy.md) - Initial feature scope, API stability, and release gates
- [Changelog](CHANGELOG.md) - Changes awaiting the next tagged release
- [Current Branch Code Audit](AUDIT_REPORTS/13_CURRENT_BRANCH_CODE_AUDIT.md) - Current findings, fixed status, and validation limits
- [iOS demo application](Examples/StreamKitDemo/) - Integration examples for iPhone and iPad
- [tvOS showcase](Examples/StreamKitTVOSShowcase/) - cinematic browse, HLS library, live/DVR, interstitials, custom controls, diagnostics, and independent AVKit players

## Current Limitations

- iOS 18+ package; iPhone is the initial stable-release device target. iPad is
  not certified yet. tvOS 18 package support is in progress; Apple TV runtime
  behavior and the demo app are not yet certified. No macOS/watchOS package support.
- AVFoundation-based playback only
- No StreamKit-designed custom controls; use the managed AVKit view or build app-owned controls with `StreamVideoView`
- No ad vendor dependency in core. HLS interstitial monitoring and provider-neutral client-side orchestration are implemented; Google IMA is an optional package. The current `StreamKitIMA` package targets iOS and uses Google's iOS IMA package; a tvOS adapter using Google's tvOS IMA package remains separate work. Public IMA and HLS sample flows have been checked on iPhone 12 across the managed, AVKit, and custom video surfaces. Production ad tags and broader device/OS acceptance still need verification.
- StreamKit does not provide a full playback-controls UI or set a package-wide orientation policy. Pair `StreamVideoView` with `StreamPictureInPictureController` for app-owned controls, or use `StreamAVPlayerView` for AVKit's standard controls. The demo requests landscape for its custom fullscreen mode.
- No offline download manager or persistent FairPlay key support. Applications
  can play media files already accessible to AVFoundation, but StreamKit does
  not manage downloads or offline licenses.
- Google Cast, a built-in VAST/VMAP scheduler, vendor-specific SSAI/DAI modules,
  and a bundled analytics exporter are outside the initial release scope; see
  the [release policy](Documentation/ReleasePolicy.md).

## Example Application

See the [StreamKitDemo](Examples/StreamKitDemo/) target for a complete example showing:
- Basic playback controls
- Managed one-session AVKit player view
- State observation
- Track selection UI
- Concurrent independent players
- Error handling scenarios
- Host-scoped bearer authentication for protected HLS streams
- Dedicated Axinom public FairPlay test vector and provider-integration guide
- Audio-session interruption recovery and background audio setup
- AVKit system controls, Picture in Picture, AirPlay affordances, and custom fullscreen landscape behavior
- HLS interstitial and optional Google IMA / VAST integration routes

The demo's separate **Protected Playback** section is prefilled with a public Mux HLS sample (`https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8`) and its trusted host. Leave the token blank to check ordinary HLS playback. To exercise bearer authentication, replace the URL and trusted-host list with a protected stream you control and enter its valid development token. The public sample is not bearer-protected and does not verify authenticated playback.

## Continuous Integration

The focused managed-player fullscreen-exit regression test passed on a connected iPhone 12 running iOS 27.0.1. The test verifies playback is still active after exiting AVKit fullscreen. The demo lockfile pins StreamKit commit `935cc42`, which contains the fix and automatic managed ad-host mounting. The full package suite and full demo UI suite were not rerun for this fix; see the [current code audit](AUDIT_REPORTS/13_CURRENT_BRANCH_CODE_AUDIT.md) for exact scope and limits.
