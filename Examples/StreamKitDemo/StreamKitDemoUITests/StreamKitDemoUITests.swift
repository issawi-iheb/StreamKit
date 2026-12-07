//
//  StreamKitDemoUITests.swift
//  StreamKitDemoUITests
//
//  Created by Iheb on 13/10/2026.
//

import XCTest

final class StreamKitDemoUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation
    }

    @MainActor
    func testBearerAuthenticationExampleShowsCredentialInputs() throws {
        let app = XCUIApplication()
        app.launch()

        tapMenuEntry("demo.bearer-authenticated-hls", in: app)

        XCTAssertTrue(app.textFields["HTTPS media URL"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.textFields["Trusted media hosts"].exists)
        XCTAssertTrue(app.secureTextFields["Bearer token"].exists)
        XCTAssertTrue(app.buttons["Load HLS stream"].exists)
    }

    @MainActor
    func testAudioSessionExampleExplainsInterruptionAndBackgroundPlayback() throws {
        let app = XCUIApplication()
        app.launch()

        app.buttons["demo.audio-session"].tap()

        XCTAssertTrue(app.staticTexts["Sessions & interruptions"].waitForExistence(timeout: 3))
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(identifier: "audio-session-playback-phase")
                .firstMatch.exists
        )
    }

    @MainActor
    func testConcurrentPlayersExposeSeparateDiagnosticsHistories() throws {
        let app = XCUIApplication()
        app.launch()
        tapMenuEntry("demo.concurrent-players", in: app)

        let playerOneButton = app.buttons["playback-diagnostics-button-player-1"]
        revealAndTap(playerOneButton, in: app)
        XCTAssertTrue(
            app.staticTexts["This history belongs to Player 1. Its event sequence is scoped to this player."]
                .waitForExistence(timeout: 5)
        )
        XCTAssertTrue(app.navigationBars["Player 1 Diagnostics"].exists)
        app.buttons["Done"].tap()

        let playerTwoButton = app.buttons["playback-diagnostics-button-player-2"]
        revealAndTap(playerTwoButton, in: app)
        XCTAssertTrue(
            app.staticTexts["This history belongs to Player 2. Its event sequence is scoped to this player."]
                .waitForExistence(timeout: 5)
        )
        XCTAssertTrue(app.navigationBars["Player 2 Diagnostics"].exists)
    }

    @MainActor
    func testAxinomFairPlayExampleShowsLiveTestInputs() throws {
        let app = XCUIApplication()
        app.launch()

        tapMenuEntry("demo.axinom-fairplay", in: app)

        XCTAssertTrue(app.textFields["Protected HLS manifest URL"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.textFields["FairPlay certificate URL"].exists)
        XCTAssertTrue(app.textFields["FairPlay license URL"].exists)
        XCTAssertTrue(app.secureTextFields["Axinom license token"].exists)
        XCTAssertTrue(app.buttons["fairPlayLoadProtectedStream"].exists)
    }

    @MainActor
    func testAxinomPublicVectorReachesPlayingOnDevice() throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("The Axinom FairPlay provider check requires a physical device.")
        #endif

        let app = XCUIApplication()
        app.launch()
        tapMenuEntry("demo.axinom-fairplay", in: app)

        let loadButton = app.buttons["fairPlayLoadProtectedStream"]
        XCTAssertTrue(loadButton.waitForExistence(timeout: 5))
        loadButton.tap()

        let playingPhase = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] %@", "playing")
        ).firstMatch
        XCTAssertTrue(
            playingPhase.waitForExistence(timeout: 90),
            "The public Axinom vector did not reach the playing phase."
        )

        let diagnostics = app.staticTexts["fairPlayRequestDiagnostics"]
        let acceptedResponse = NSPredicate(
            format: "label CONTAINS %@",
            "AVFoundation accepted the FairPlay content-key response"
        )
        expectation(for: acceptedResponse, evaluatedWith: diagnostics)
        waitForExpectations(timeout: 15)

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "Axinom FairPlay public vector playing"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testPresentationExampleShowsAVKitAndPictureInPictureOptions() throws {
        let app = XCUIApplication()
        app.launch()

        scrollToMenuEntry("demo.presentation-avkit-pip", in: app).tap()
        XCTAssertTrue(app.staticTexts["Picture in Picture"].waitForExistence(timeout: 5))
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(identifier: "presentation-renderer-picker")
                .firstMatch.exists
        )
        XCTAssertTrue(app.switches["presentation-automatic-pip"].exists)
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(identifier: "presentation-playback-phase")
                .firstMatch.exists
        )
    }

    @MainActor
    func testPresentationRouteCanBeRemovedAndRestored() throws {
        let app = XCUIApplication()
        app.launch()

        scrollToMenuEntry("demo.presentation-avkit-pip", in: app).tap()
        let playerInterface = app.staticTexts["presentation-player-interface-ready"]
        XCTAssertTrue(playerInterface.waitForExistence(timeout: 5))

        app.navigationBars.buttons["StreamKit"].tap()
        let presentationEntry = scrollToMenuEntry(
            "demo.presentation-avkit-pip",
            in: app
        )
        presentationEntry.tap()
        XCTAssertTrue(playerInterface.waitForExistence(timeout: 5))
    }

    @MainActor
    func testCustomPiPContinuesAfterPlayerRouteIsRemoved() throws {
        let app = XCUIApplication()
        app.launch()

        scrollToMenuEntry("demo.presentation-avkit-pip", in: app).tap()
        XCTAssertTrue(
            app.staticTexts["presentation-player-interface-ready"]
                .waitForExistence(timeout: 5)
        )

        let rendererPicker = app.segmentedControls["presentation-renderer-picker"]
        rendererPicker.buttons["Custom"].tap()

        if app.staticTexts["presentation-pip-unsupported"].waitForExistence(timeout: 2) {
            throw XCTSkip("Custom PiP is not supported on this device.")
        }

        let startPiP = app.buttons["presentation-start-pip"]
        let startPredicate = NSPredicate(format: "isEnabled == true")
        expectation(for: startPredicate, evaluatedWith: startPiP)
        waitForExpectations(timeout: 20)
        startPiP.tap()

        let pipStatus = app.descendants(matching: .any)
            .matching(identifier: "presentation-pip-state")
            .firstMatch
        let activePredicate = NSPredicate(format: "label CONTAINS %@", "Yes")
        expectation(for: activePredicate, evaluatedWith: pipStatus)
        waitForExpectations(timeout: 10)

        app.navigationBars.buttons["StreamKit"].tap()
        XCTAssertTrue(app.buttons["demo.presentation-avkit-pip"].waitForExistence(timeout: 5))

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Custom PiP after player route removal"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        let stopPiP = app.buttons["demo.stop-active-pip"]
        XCTAssertTrue(stopPiP.waitForExistence(timeout: 5))
        stopPiP.tap()
        XCTAssertFalse(stopPiP.waitForExistence(timeout: 10))
    }

    @MainActor
    func testStandalonePlayerCanEnterAndExitFullscreen() throws {
        let app = XCUIApplication()
        app.launch()

        tapMenuEntry("demo.standalone-player", in: app)

        let enterFullscreen = app.buttons["player.enter-fullscreen"]
        XCTAssertTrue(enterFullscreen.waitForExistence(timeout: 5))
        enterFullscreen.tap()

        let exitFullscreen = app.buttons["player.exit-fullscreen"]
        XCTAssertTrue(exitFullscreen.waitForExistence(timeout: 5))
        exitFullscreen.tap()

        XCTAssertTrue(app.navigationBars["Custom player"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testManagedPlayerCanEnterAndExitFullscreen() throws {
        let app = XCUIApplication()
        app.launch()

        tapMenuEntry("demo.managed-player", in: app)
        XCTAssertTrue(app.navigationBars["Managed Player"].waitForExistence(timeout: 5))

        let playerSurface = app.otherElements["Video"]
        XCTAssertTrue(playerSurface.waitForExistence(timeout: 5), app.debugDescription)
        playerSurface.tap()

        let enterFullscreenButton = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[cd] 'full' OR label CONTAINS[cd] 'screen'")
        ).firstMatch
        XCTAssertTrue(enterFullscreenButton.waitForExistence(timeout: 10), app.debugDescription)
        enterFullscreenButton.tap()

        let fullscreenSurface = app.otherElements["Video"]
        XCTAssertTrue(fullscreenSurface.waitForExistence(timeout: 10), app.debugDescription)
        fullscreenSurface.tap()
        let transportButton = app.buttons["Play/Pause"]
        XCTAssertTrue(transportButton.waitForExistence(timeout: 10), app.debugDescription)
        if transportButton.label == "Play" {
            transportButton.tap()
        }
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 20), app.debugDescription)

        let fullscreenScreenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        fullscreenScreenshot.name = "Managed AVKit fullscreen during playback"
        fullscreenScreenshot.lifetime = .keepAlways
        add(fullscreenScreenshot)

        fullscreenSurface.tap()
        let exitFullscreenButton = app.buttons["Close"]
        XCTAssertTrue(exitFullscreenButton.waitForExistence(timeout: 10), app.debugDescription)

        exitFullscreenButton.tap()

        XCTAssertTrue(app.navigationBars["Managed Player"].waitForExistence(timeout: 10))

        let returnedPlayerSurface = app.otherElements["Video"]
        XCTAssertTrue(returnedPlayerSurface.waitForExistence(timeout: 10), app.debugDescription)
        returnedPlayerSurface.tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 15), app.debugDescription)

        app.buttons["managed.back-to-menu"].tap()
        XCTAssertTrue(app.buttons["demo.managed-player"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testManagedPlayerCanBeReopenedAfterLeavingItsRoute() throws {
        let app = XCUIApplication()
        app.launch()

        let managedPlayerEntry = app.buttons["demo.managed-player"]
        XCTAssertTrue(managedPlayerEntry.waitForExistence(timeout: 5))
        managedPlayerEntry.tap()

        XCTAssertTrue(app.navigationBars["Managed Player"].waitForExistence(timeout: 5))
        let playerSurface = app.otherElements["Video"]
        XCTAssertTrue(playerSurface.waitForExistence(timeout: 10), app.debugDescription)
        playerSurface.tap()
        let transportButton = app.buttons["Play/Pause"]
        XCTAssertTrue(transportButton.waitForExistence(timeout: 10), app.debugDescription)
        if transportButton.label == "Play" {
            transportButton.tap()
        }
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 20), app.debugDescription)

        app.buttons["managed.back-to-menu"].tap()
        XCTAssertTrue(managedPlayerEntry.waitForExistence(timeout: 10))

        let readyToReopen = NSPredicate(format: "isEnabled == true")
        expectation(for: readyToReopen, evaluatedWith: managedPlayerEntry)
        waitForExpectations(timeout: 10)
        managedPlayerEntry.tap()

        XCTAssertTrue(app.navigationBars["Managed Player"].waitForExistence(timeout: 10))
        let reopenedPlayerSurface = app.otherElements["Video"]
        XCTAssertTrue(reopenedPlayerSurface.waitForExistence(timeout: 10), app.debugDescription)
        reopenedPlayerSurface.tap()
        let reopenedTransportButton = app.buttons["Play/Pause"]
        XCTAssertTrue(reopenedTransportButton.waitForExistence(timeout: 10), app.debugDescription)
        if reopenedTransportButton.label == "Play" {
            reopenedTransportButton.tap()
        }
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 20), app.debugDescription)

        app.buttons["managed.back-to-menu"].tap()
        XCTAssertTrue(managedPlayerEntry.waitForExistence(timeout: 10))
    }

    @MainActor
    func testLiveDVRDemoStartsWithPublicLiveSample() throws {
        let app = XCUIApplication()
        app.launch()

        tapMenuEntry("demo.live-dvr", in: app)

        let liveURLField = app.textFields["Live HLS manifest URL"]
        XCTAssertTrue(liveURLField.waitForExistence(timeout: 5))
        XCTAssertEqual(
            liveURLField.value as? String,
            "https://rt-fra.rttv.com/live/rtfrance/playlist.m3u8"
        )
        XCTAssertTrue(app.buttons["liveDVRLoadStream"].isEnabled)
    }

    @MainActor
    func testGoogleIMASampleStartsAnAdBreakOnEveryPlayerSurface() throws {
        let app = XCUIApplication()
        app.launch()

        tapMenuEntry("demo.google-ima-vast", in: app)

        let surfacePicker = app.segmentedControls["imaVAST.surfacePicker"]
        let adState = app.descendants(matching: .any)
            .matching(identifier: "imaVAST.adState")
            .firstMatch

        for surface in ["Managed", "Advanced", "AVKit"] {
            let surfaceButton = surfacePicker.buttons[surface]
            revealAndTap(surfaceButton, in: app)

            let loadButton = app.buttons["imaVAST.load"]
            waitUntilEnabled(loadButton, timeout: 15)
            let adStarted = adBreakStartedExpectation(for: adState)
            revealAndTap(loadButton, in: app)

            XCTAssertEqual(
                XCTWaiter.wait(for: [adStarted], timeout: 35),
                .completed,
                "Expected the Google IMA sample ad break on the \(surface) surface.\n\(app.debugDescription)"
            )
            XCTAssertTrue(
                waitForLabel(adState, containing: "Not active", timeout: 60),
                "Expected the Google IMA sample ad break to finish before changing surfaces."
            )
        }
    }

    @MainActor
    func testHLSInterstitialSampleRemainsActiveAcrossPlayerSurfaces() throws {
        let app = XCUIApplication()
        app.launch()

        tapMenuEntry("demo.hls-interstitial-ads", in: app)

        let surfacePicker = app.segmentedControls["hlsInterstitialSurfacePicker"]
        let adState = app.descendants(matching: .any)
            .matching(identifier: "hlsInterstitialAdState")
            .firstMatch
        let surfaceDescriptions = [
            "Managed": "Managed session with AVKit controls.",
            "Advanced": "StreamPlayerController with StreamVideoView and app-owned controls.",
            "AVKit": "Explicit AVKit presentation controller and native controls."
        ]

        for (index, surface) in ["Managed", "Advanced", "AVKit"].enumerated() {
            if index > 0 {
                revealAndTap(surfacePicker.buttons[surface], in: app)
                XCTAssertTrue(
                    app.staticTexts[surfaceDescriptions[surface]!].waitForExistence(timeout: 5),
                    "Expected the \(surface) surface to be selected.\n\(app.debugDescription)"
                )
            }

            let loadButton = app.buttons["hlsInterstitialLoad"]
            waitUntilEnabled(loadButton, timeout: 15)
            let adStarted = adBreakStartedExpectation(for: adState)
            revealAndTap(loadButton, in: app)
            XCTAssertEqual(
                XCTWaiter.wait(for: [adStarted], timeout: 80),
                .completed,
                "Expected the Apple HLS interstitial sample break on the \(surface) surface.\n\(app.debugDescription)"
            )

            let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screenshot.name = "HLS interstitial on \(surface) surface"
            screenshot.lifetime = .keepAlways
            add(screenshot)

            XCTAssertTrue(
                waitForLabel(adState, containing: "Not active", timeout: 40),
                "Expected the Apple HLS sample interstitial to finish on the \(surface) surface."
            )
        }
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }

    @MainActor
    private func tapMenuEntry(_ identifier: String, in app: XCUIApplication) {
        let entry = app.buttons[identifier]
        for _ in 0..<5 {
            if entry.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(entry.isHittable, "Expected menu entry \(identifier) to be visible after scrolling")
        entry.tap()
    }

    @MainActor
    private func scrollToMenuEntry(
        _ identifier: String,
        in app: XCUIApplication
    ) -> XCUIElement {
        let entry = app.buttons[identifier]

        for _ in 0..<8 {
            if entry.exists && entry.isHittable {
                return entry
            }

            app.swipeUp()
        }

        XCTAssertTrue(
            entry.waitForExistence(timeout: 3),
            "Menu entry \(identifier) was not found."
        )
        XCTAssertTrue(
            entry.isHittable,
            "Menu entry \(identifier) is not hittable after scrolling."
        )

        return entry
    }

    @MainActor
    private func revealAndTap(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 {
            if element.isHittable { break }
            app.swipeUp()
        }

        XCTAssertTrue(element.isHittable, "Expected element to be visible: \(element.identifier)")
        element.tap()
    }

    @MainActor
    private func waitUntilEnabled(_ element: XCUIElement, timeout: TimeInterval) {
        let enabled = NSPredicate(format: "isEnabled == true")
        let expectation = XCTNSPredicateExpectation(predicate: enabled, object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: timeout), .completed)
    }

    @MainActor
    private func waitForLabel(
        _ element: XCUIElement,
        containing text: String,
        timeout: TimeInterval
    ) -> Bool {
        let containsText = NSPredicate(format: "label CONTAINS[c] %@", text)
        let expectation = XCTNSPredicateExpectation(predicate: containsText, object: element)
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }

    @MainActor
    private func adBreakStartedExpectation(for element: XCUIElement) -> XCTestExpectation {
        let isPlaying = NSPredicate(format: "label CONTAINS[c] %@", "Playing")
        return XCTNSPredicateExpectation(predicate: isPlaying, object: element)
    }
}
