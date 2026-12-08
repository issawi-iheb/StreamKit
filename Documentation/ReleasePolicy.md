# Supported platforms and release policy

This document defines StreamKit's initial release scope and the checks required
before publishing a stable release. It describes the intended contract; the
status at the end lists the parts that have not yet been verified.

## Product scope for the initial stable release

StreamKit is an iOS playback SDK built on AVFoundation. Its initial stable scope
is playback control and state for AVFoundation-supported on-demand/live media,
audio and subtitle track selection, AVKit and custom presentation, Picture in
Picture, authenticated HLS, online FairPlay, optional client-side ad providers,
HLS interstitials, and privacy-conscious diagnostics/AVMetrics access.

The following are **out of scope for the initial stable release**:

- Offline download management and persistent FairPlay keys. The SDK rejects
  persistable-key requests and does not provide a download manager.
- Google Cast. AirPlay remains available through the system AVKit integration;
  StreamKit does not include the Google Cast SDK or a Cast controller.
- A built-in VAST/VMAP scheduler. Client-side ads remain behind the provider
  contract, with Google IMA supplied as an optional adapter.
- Vendor-specific SSAI or DAI integrations. HLS interstitials are supported as
  a separate AVFoundation path.
- A bundled analytics exporter or hosted analytics service. Applications may
  consume the bounded diagnostic and metrics streams and choose their own
  destination.

These are deliberate scope boundaries, not promises that the features will be
added later. Reconsider them when a product requirement and an owner for their
ongoing support are identified.

## Supported platform and toolchain

| Item | Contract |
| --- | --- |
| Platform | iOS 18.0 and later; tvOS 18.0 and later (bring-up in progress) |
| Swift tools version | 6.4 |
| Device support | iPhone is the 1.0 support target. iPad builds against the iOS package target but is not included in the support promise until its layout and lifecycle validation is recorded. |
| Other Apple platforms | macOS and watchOS are not supported. The tvOS package target compiles, but is not yet a certified runtime support promise. |

The package declares `.iOS(.v18)` and `.tvOS(.v18)` in `Package.swift`. CI
cross-builds both deployment targets; these builds verify SDK availability but
do not verify runtime behavior on an iOS device/simulator or Apple TV.

| Validation tier | Required evidence | Current status |
| --- | --- | --- |
| Minimum OS | Run package and demo checks on an iPhone running iOS 18 | Cross-build only; runtime check is open |
| Current OS | Run CI demo/UI tests on the configured current iPhone simulator and record one current-iOS physical iPhone smoke test | The workflow targets iPhone 17 Pro; this branch has no hosted run. Physical checks are limited to the scenarios recorded in `ROADMAP.md`. |
| iPad | Run layout, rotation, playback, and PiP checks before adding iPad to the support promise | Not yet certified |
| tvOS | Build the tvOS 18 package target, then run playback, focus/remote controls, AVKit PiP, custom rendering, and supported ad flows on Apple TV | tvOS 18 compile passes locally; device/runtime acceptance is open |

## API stability and versioning

This checkout contains no release tags. Until `1.0.0`, StreamKit is pre-release:
public APIs may change between releases, and integrators should pin an exact
tag or commit.

Starting at `1.0.0`, releases follow Semantic Versioning:

- **Patch** releases fix defects or security issues without intentionally
  changing the public API.
- **Minor** releases add source-compatible public APIs and capabilities.
- **Major** releases may remove or change public APIs or raise a supported
  platform's minimum OS version.

For stable releases, a public API scheduled for removal must first be marked
deprecated and documented, with removal reserved for a major release. Security
or platform requirements may require an exception; the release notes must state
the reason and migration path.

## Release checks

Every pull request and release candidate must pass the repository CI workflow:

1. `swift test` for the package test target.
2. `swift build --triple arm64-apple-ios18.0` and `swift build --triple arm64-apple-tvos18.0` for the minimum deployment targets.
3. Demo unit and UI tests on the configured current iPhone simulator runtime, plus a generic tvOS Simulator build of the Apple TV showcase.

Before a stable release, also record a physical-device smoke check on an iPhone
running the minimum supported iOS version and on a current supported iOS
version. The check must cover load/play, source replacement, cancellation,
audio interruption recovery, and PiP entry/exit. FairPlay and advertising
acceptance must use the provider/sample scenarios listed in the release notes;
mock tests and simulator runs alone do not count as provider/device acceptance.

The workflow builds for the iOS 18 and tvOS 18 deployment targets, runs demo/UI
tests on an iPhone 17 Pro simulator, and compiles the Apple TV showcase for a
generic tvOS Simulator destination. It does not currently run an iOS 18 or tvOS
runtime simulator or a physical-device test. Those checks remain open release
criteria.

## Release notes and support

Maintain [`CHANGELOG.md`](../CHANGELOG.md) using the `Unreleased` section for
changes awaiting a tagged release. Every stable tag must have a dated entry that
summarizes additions, behavior changes, fixes, deprecations, minimum-platform
changes, and known validation limits. Include migration notes for source or
behavior changes.

The repository does not currently promise a response-time SLA or paid support.
When reporting a defect through the project's issue tracker, include the
StreamKit version, iOS version, device family, and a redacted playback
diagnostic when relevant.

## Current release readiness

- No release tags are present in this checkout; the new changelog currently
  contains only the `Unreleased` section.
- iPhone is the 1.0 device target; iPad remains outside the support promise
  pending explicit validation.
- The package's iOS 18 deployment-target cross-build is present in CI; the
  current branch still needs a hosted CI run.
- The iOS 18 runtime/device check, controlled-origin authenticated HLS check,
  and provider-backed FairPlay lifecycle checks remain outstanding.
- The release contract is defined here; stable API compatibility begins only
  with `1.0.0`.
