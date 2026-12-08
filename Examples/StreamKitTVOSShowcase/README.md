# StreamKit tvOS Showcase

An Apple TV sample app for StreamKit's current tvOS playback surface. The root uses a persistent SwiftUI `NavigationSplitView` sidebar for Watch Now, Library, and Player Lab. The catalogs are UIKit collection views hosted with `UIViewControllerRepresentable`, with explicit tvOS focus effects on poster cards. Artwork is generated locally and does not depend on thumbnail extraction from remote HLS streams. Playback opens full screen over the browse interface.

## Runnable examples

- **Watch Now:** featured VOD using `StreamPlayerView`, AVKit transport controls, and the system PiP affordance.
- **AVKit & PiP:** explicit `StreamPlayerSession` ownership with a 16:9 `StreamAVPlayerView` stage, observable session/PiP state, native AVKit PiP controls, and coordinated shutdown.
- **Video Library:** a focusable grid of public HLS VOD, live, and interstitial presentations.
- **Live:** `StreamPlayerController` and `StreamVideoView`, with playback state, live seekable-window status, and a Go Live action.
- **HLS Interstitials:** Apple's public interstitial presentation using `.hlsInterstitials` and AVKit playback.
- **Player Lab:** custom play/pause, seeking, playback rate, available audio and subtitle selection, lifecycle diagnostics, and AVMetrics events.
- **Two Players:** two independent `StreamPlayerController` instances with separate custom-layer playback and transport controls.
- **Player Lab menu:** groups custom controls, AVKit session lifecycle, Live/DVR, concurrent sessions, and integration coverage under one navigable section.

The current showcase covers the runnable public-stream paths. It does not claim that public samples exercise every host integration:

| StreamKit capability | Showcase status |
| --- | --- |
| Managed AVKit and custom `AVPlayerLayer` surfaces | Runnable |
| Explicit AVKit session ownership and PiP lifecycle | AVKit Session screen |
| VOD, live/DVR timeline and HLS interstitials | Runnable with public streams |
| Playback rate, selectable tracks, diagnostics and AVMetrics | Runnable; track choices depend on the stream, and AVMetrics are best-effort |
| Independent player sessions | Two-session screen |
| Bearer tokens and cookies | Requires a controlled HTTPS origin and host-owned credentials |
| FairPlay Streaming | Requires the app certificate and a provider-specific license service |
| Client-side ad providers | Core hooks exist; the Google IMA adapter currently targets iOS and there is no tvOS IMA adapter |
| Expensive-network policy | Configurable by the app; Apple TV network conditions determine whether the system treats the connection as expensive |
| Audio interruption and route behavior | Implemented in the SDK; requires device/environment validation |
| Offline downloads and Google Cast | Not implemented in StreamKit |

## Build

Open the Xcode project or run:

```sh
xcodebuild \
  -project StreamKitTVOSShowcase.xcodeproj \
  -scheme StreamKitTVOSShowcase \
  -sdk appletvsimulator \
  -destination 'generic/platform=tvOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

The build confirms compilation only. Remote navigation, live streams, HLS interstitial timing, track selection, PiP, and performance metrics still need runtime checks on Apple TV hardware.
