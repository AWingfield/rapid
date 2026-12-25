import XCTest

/// Walks through each screen like a player would, checks what should be there,
/// and keeps a screenshot of every step. CI exports the screenshots so they can be reviewed.
@MainActor
final class RapidUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    // MARK: Helpers

    func launch(_ demo: String? = nil, extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"] + (demo.map { ["-demo", $0] } ?? []) + extra
        app.launch()
    }

    func el(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Runs Apple's accessibility audit and keeps the findings as a text attachment.
    /// It records issues rather than failing, so reviewers can judge them.
    /// Screens on the plaça hold hundreds of elements (three places, 57 tower rows). Auditing them can stall
    /// for minutes on a slow CI simulator, so they are only audited when RAPID_AUDIT_PLACA is set.
    static let placaAudits: Set<String> = ["home", "home-top", "home-new-player", "tower-down", "placa",
                                           "large-home", "forn-locked", "forn", "kiosk"]

    func audit(_ name: String) {
        if Self.placaAudits.contains(name), ProcessInfo.processInfo.environment["RAPID_AUDIT_PLACA"] == nil { return }
        var lines: [String] = []
        try? app.performAccessibilityAudit { issue in
            let who = issue.element.map { "\($0.elementType) '\($0.label)' id=\($0.identifier)" } ?? "-"
            lines.append("\(issue.auditType): \(issue.compactDescription) | \(who)")
            return true
        }
        let a = XCTAttachment(string: lines.isEmpty ? "No issues" : lines.joined(separator: "\n"))
        a.name = "audit-\(name)"
        a.lifetime = .keepAlways
        add(a)
    }

    /// Any summary card is on screen.
    /// The round is over: a summary, or the level-up screen before it.
    /// One query for all of them: each separate check costs about a second on CI, which is
    /// longer than a speed-run card gives.
    var inSummary: Bool {
        let ids = ["summary.score", "summary.end", "summary.skip", "levelup.continue", "gather.close"]
        return app.descendants(matching: .any).matching(NSPredicate(format: "identifier IN %@", ids)).firstMatch.exists
    }

    @discardableResult
    func tapOption(correct: Bool, timeout: TimeInterval = 6) -> Bool {
        let b = app.buttons[correct ? "option.correct" : "option.wrong"].firstMatch
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            // Read the frame once and tap that point, so a card changing mid-tap can't fail the test.
            // A snapshot can fail if the card changes under it; that just means try again.
            if let snap = try? b.snapshot() {
                let f = snap.frame
                if !f.isEmpty && f.minY > 0 {
                    app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
                    // Let the feedback finish and the next card arrive, so the next tap can't land on a stale spot.
                    usleep(correct ? 750_000 : 200_000)
                    return true
                }
            }
            if inSummary { return false }
            usleep(150_000)
        }
        return false
    }

    /// Answer right until the summary shows. Takes screenshots on the way.
    func playUntilSummary(prefix: String, maxTaps: Int = 140, shotsAt: Set<Int> = [0, 6], wrongAt: Set<Int> = []) {
        var taps = 0
        while !inSummary && taps < maxTaps {
            if shotsAt.contains(taps), el("option.correct").exists { shot("\(prefix)-card-\(taps)") }
            if wrongAt.contains(taps) {
                if tapOption(correct: false) {
                    usleep(300_000)
                    shot("\(prefix)-wrong-feedback-\(taps)")
                }
            } else {
                tapOption(correct: true, timeout: 3)
            }
            taps += 1
        }
        if !inSummary { usleep(2_000_000) }
        if !inSummary { shot("\(prefix)-stuck") }
        XCTAssertTrue(inSummary, "Round should end in a summary")
    }

    /// Step through the story cards by tapping the right side, then land on the end card.
    func walkSummary(prefix: String) {
        shot("\(prefix)-summary-1")
        audit("\(prefix)-summary")
        var n = 2
        while !el("summary.end").exists && n < 8 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.25)).tap()
            usleep(1_300_000)
            shot("\(prefix)-summary-\(n)")
            n += 1
        }
        XCTAssertTrue(el("summary.end").waitForExistence(timeout: 5))
        XCTAssertFalse(el("summary.skip").exists, "No skip button on the last card")
    }

    // MARK: Flows

    /// A brand new player: straight into the first card, no tutorial, then the summary and home.
    func testFirstLaunch() {
        launch()
        XCTAssertTrue(el("option.correct").waitForExistence(timeout: 15), "First launch opens on a card")
        XCTAssertFalse(el("round.stop").isHittable, "First round can't be stopped")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "New ")).firstMatch.exists, "First sight shows the New word tag")
        shot("01-first-card")
        audit("first-card")
        // A wrong tap on the first card does nothing: only the glowing answer works.
        let wrong = app.buttons["option.wrong"].firstMatch
        if wrong.exists { wrong.tap() }
        XCTAssertTrue(el("option.correct").exists)
        playUntilSummary(prefix: "01", shotsAt: [1, 5, 10, 14], wrongAt: [12])
        walkSummary(prefix: "01")
        el("summary.done").tap()
        XCTAssertTrue(el("reminders.yes").waitForExistence(timeout: 5), "Asks about reminders after the first summary")
        shot("01-home-reminder-ask")
        el("reminders.no").tap()
        XCTAssertFalse(el("reminders.yes").exists)
        XCTAssertEqual(el("block.1").value as? String, "next", "Level 1 is next until its speed run is cleared")
        shot("01-home-after-first-round")
        audit("home-new-player")
    }

    /// A player twelve levels up, with one cracked block.
    func testHomeTower() {
        launch("home")
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        XCTAssertEqual(el("block.4").value as? String, "cleared-cracked")
        XCTAssertEqual(el("block.2").value as? String, "cleared-faded")
        XCTAssertEqual(el("block.13").value as? String, "next")
        XCTAssertEqual(el("block.14").value as? String, "locked")
        XCTAssertTrue(el("home.cracking").exists, "Warns about the cracked block")
        shot("02-home")
        audit("home")
        // Climb the tower: the scenery changes stage by stage, up to the fireworks.
        for i in 1...3 { app.swipeDown(); usleep(700_000); shot("02-home-climb-\(i)") }
        for _ in 0..<4 { app.swipeDown() }
        usleep(900_000)
        shot("02-home-top")
        audit("home-top")
        for _ in 0..<9 { app.swipeUp() }
        usleep(700_000)
        shot("02-home-bottom")

        el("block.4").tap()
        XCTAssertTrue(el("option.correct").waitForExistence(timeout: 5), "Tapping a cracked block starts a review")
        shot("02-review-card")
        tapOption(correct: true)
        el("round.stop").tap()
        XCTAssertTrue(el("summary.score").waitForExistence(timeout: 5))
        walkSummary(prefix: "02-stopped")
        el("summary.done").tap()
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 5))
    }

    /// The snakes and ladders rule: a loose block brings the tower down, a rebuild brings it back.
    func testTowerFallsAndRebuild() {
        launch("towerDown")
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        XCTAssertTrue(el("home.message").exists, "Explains the fall")
        XCTAssertEqual(el("block.5").value as? String, "fallen")
        XCTAssertTrue((el("home.play").label).contains("3"), "Main button rebuilds level 3")
        shot("03-tower-down")
        audit("tower-down")
        el("home.play").tap()
        playUntilSummary(prefix: "03-rebuild", shotsAt: [0, 8])
        walkSummary(prefix: "03-rebuild")
        el("summary.done").tap()
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 5))
        shot("03-after-rebuild")
        XCTAssertNotEqual(el("block.5").value as? String, "fallen", "Blocks above come back after the rebuild")
    }

    /// Miss four in a speed run: castellers fall into the pinya, then the tower falls.
    func testSpeedRunFall() {
        launch("speedRun")
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        el("home.play").tap()
        XCTAssertTrue(el("speedrun.start").waitForExistence(timeout: 5))
        shot("04-speedrun-intro")
        audit("speedrun-intro")
        el("speedrun.start").tap()
        tapOption(correct: true); usleep(600_000)
        tapOption(correct: true); usleep(600_000)
        shot("04-speedrun-two-up")
        // Congela stops the clock on this card.
        XCTAssertTrue(el("round.congela").waitForExistence(timeout: 3))
        el("round.congela").tap()
        usleep(400_000)
        shot("04-congela")
        tapOption(correct: true); usleep(600_000)
        // Each use doubles the price for the rest of the session.
        XCTAssertTrue(el("round.congela").label.contains("30"), "Congela costs 30 after one use")
        // A miss, then Rebobina takes it back for the tower. Once a run.
        XCTAssertTrue(tapOption(correct: false))
        XCTAssertTrue(el("round.rebobina").waitForExistence(timeout: 1.5), "Rebobina shows after a miss")
        shot("04-rebobina")
        el("round.rebobina").tap()
        usleep(1_000_000)
        XCTAssertFalse(el("round.rebobina").exists)
        for i in 1...4 {
            XCTAssertTrue(tapOption(correct: false))
            usleep(500_000)
            if i == 1 || i == 3 { shot("04-wobble-\(i)") }
            if i < 4 { usleep(1_300_000) }
        }
        shot("04-caigut")
        XCTAssertTrue(el("summary.score").waitForExistence(timeout: 8))
        walkSummary(prefix: "04-fall")
        XCTAssertTrue(el("summary.retry").exists, "Offers a retry after a fall")
        XCTAssertTrue(el("summary.relaxed").exists, "Offers Relaxed after two falls in a row")
        shot("04-relaxed-offer")
        el("summary.relaxed.no").tap()
        usleep(500_000)
        XCTAssertFalse(el("summary.relaxed").exists, "Asked once")
        el("summary.retry").tap()
        XCTAssertTrue(el("speedrun.start").waitForExistence(timeout: 5))
    }

    /// Press a word, realise it's wrong, slide off: nothing is picked. A normal tap still counts.
    func testSlideOffCancels() throws {
        launch("speedRun")
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        el("home.play").tap()
        XCTAssertTrue(el("speedrun.start").waitForExistence(timeout: 5))
        el("speedrun.start").tap()
        let right = app.buttons["option.correct"].firstMatch
        let wrong = app.buttons.matching(identifier: "option.wrong")
        XCTAssertTrue(right.waitForExistence(timeout: 6))
        usleep(500_000)
        let answer = right.label
        func at(_ f: CGRect) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY))
        }
        // Every wrong word, slid off onto the word next to it. Neither may be picked.
        let words = (wrong.allElementsBoundByIndex.map(\.frame) + [right.frame]).sorted { $0.minY < $1.minY }
        XCTAssertGreaterThan(words.count, 1)
        for (i, f) in words.enumerated() {
            let next = words[i + 1 < words.count ? i + 1 : i - 1]
            at(f).press(forDuration: 0.3, thenDragTo: at(next))
            usleep(300_000)
            XCTAssertFalse(el("round.rebobina").exists, "Sliding off is not a miss")
            XCTAssertEqual(right.label, answer, "Still the same card")
        }
        shot("04-slide-off")
        // A slow press that stays on the word counts.
        at(wrong.firstMatch.frame).press(forDuration: 0.6)
        XCTAssertTrue(el("round.rebobina").waitForExistence(timeout: 3), "Letting go on the word picks it")
        shot("04-slow-press")
    }

    /// Clear a speed run.
    func testSpeedRunClear() {
        launch("speedRun")
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        el("home.play").tap()
        XCTAssertTrue(el("speedrun.start").waitForExistence(timeout: 5))
        usleep(500_000)
        el("speedrun.start").tap()
        playUntilSummary(prefix: "05-speedrun", shotsAt: [10, 25])
        XCTAssertTrue(el("levelup.continue").waitForExistence(timeout: 5), "A cleared run shows the level-up")
        usleep(1_200_000)
        shot("05-levelup")
        audit("levelup")
        el("levelup.close").tap()
        XCTAssertTrue(el("summary.score").waitForExistence(timeout: 5), "The cross ends the session with the summary")
        walkSummary(prefix: "05-clear")
        XCTAssertTrue(el("summary.next").exists, "Offers the next level")
        el("summary.done").tap()
        XCTAssertEqual(el("block.5").value as? String, "cleared-crisp")
        shot("05-home-after-clear")
    }

    /// Clear a speed run, then Continue goes straight into the next level.
    func testLevelUpContinue() {
        launch("speedRun")
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        el("home.play").tap()
        XCTAssertTrue(el("speedrun.start").waitForExistence(timeout: 5))
        usleep(500_000)
        el("speedrun.start").tap()
        playUntilSummary(prefix: "05-levelup-run", shotsAt: [])
        if !el("levelup.continue").waitForExistence(timeout: 5) { shot("05-no-levelup") }
        XCTAssertTrue(el("levelup.continue").exists, "A cleared run shows the level-up")
        usleep(1_200_000)
        el("levelup.continue").tap()
        XCTAssertTrue(el("round.countdown").waitForExistence(timeout: 5), "The next level opens with a countdown")
        shot("05-countdown")
        XCTAssertTrue(app.buttons["option.correct"].firstMatch.waitForExistence(timeout: 6), "Then the cards start")
        usleep(500_000)
        shot("05-next-level")

        // Stop partway through the next level: the summary still covers the level cleared before it.
        tapOption(correct: true)
        tapOption(correct: true)
        el("round.stop").tap()
        XCTAssertTrue(el("summary.session").waitForExistence(timeout: 5), "The summary covers the whole session")
        walkSummary(prefix: "05-session")
        // Tap the left side of the last card to go back through the story.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.25)).tap()
        usleep(800_000)
        XCTAssertFalse(el("summary.end").exists, "A left tap on the last card goes back")
        shot("05-session-back")
    }

    /// Warm-ups gather the colla word by word; once everyone is here, "Som-hi" leads into the tower.
    func testWarmUpToTower() {
        launch("warmUp")
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        el("home.play").tap()
        var rounds = 0
        while rounds < 7 {
            playUntilSummary(prefix: "12-warmup-\(rounds)", maxTaps: 40, shotsAt: rounds == 0 ? [3] : [])
            XCTAssertTrue(el("gather.close").waitForExistence(timeout: 5), "A warm-up ends on the gather screen")
            usleep(900_000)
            if el("gather.somhi").exists { break }
            shot(String(format: "12-gather-%02d", rounds))
            if rounds == 0 { audit("gather") }
            el("gather.continue").tap()
            rounds += 1
        }
        XCTAssertTrue(el("gather.somhi").exists, "Everyone gathered: Som-hi")
        shot("12-somhi")
        audit("somhi")
        el("gather.build").tap()
        XCTAssertTrue(el("round.countdown").waitForExistence(timeout: 5), "Build the tower counts down into the speed run")
        XCTAssertTrue(app.buttons["option.correct"].firstMatch.waitForExistence(timeout: 6))
        usleep(500_000)
        shot("12-tower-start")
    }

    /// Mots: the kiosk, a Mini crossword typed into and finished with hints, the summary, then a bigger grid.
    func testCrossword() {
        launch("home")
        XCTAssertTrue(el("home.side.mots").waitForExistence(timeout: 15))
        shot("13-home-torre")
        el("home.side.mots").tap()
        XCTAssertTrue(el("kiosk.size.mini").waitForExistence(timeout: 5), "The kiosk is open from level 3")
        usleep(500_000)
        shot("13-kiosk")
        audit("kiosk")
        el("kiosk.size.mini").tap()
        XCTAssertTrue(el("xw.clue").waitForExistence(timeout: 10), "A Mini puzzle opens")
        usleep(400_000)
        shot("13-xw-mini")
        audit("crossword")
        // Type a few letters, check them, then take a letter.
        for k in ["A", "E", "S"] { el("xw.key.\(k)").tap() }
        shot("13-xw-typed")
        el("xw.check").tap()
        usleep(300_000)
        shot("13-xw-checked")
        el("xw.letter").tap()
        // Finish it with Show word.
        var finaleShot = false
        for _ in 0..<20 where !el("xwdone.title").exists {
            if el("xw.word").exists && el("xw.word").isEnabled { el("xw.word").tap() }
            usleep(500_000)
            if !finaleShot && el("xw.finale").exists { usleep(700_000); shot("13-xw-finale"); finaleShot = true }
            if !el("xwdone.title").exists { _ = el("xwdone.title").waitForExistence(timeout: 1) }
        }
        XCTAssertTrue(el("xwdone.title").waitForExistence(timeout: 5), "Finishing shows the summary")
        usleep(800_000)
        shot("13-xw-done")
        el("xwdone.done").tap()
        XCTAssertTrue(el("kiosk.size.mitja").waitForExistence(timeout: 5), "Done goes back to the kiosk")
        el("kiosk.size.mitja").tap()
        XCTAssertTrue(el("xw.clue").waitForExistence(timeout: 10))
        el("xw.key.E").tap()
        usleep(400_000)
        shot("13-xw-mitja")
        el("xw.close").tap()
        XCTAssertTrue(el("kiosk.carryOn").waitForExistence(timeout: 5), "Closing keeps the puzzle for later")
        shot("13-kiosk-carry-on")
        // A sideways swipe goes back to the tower.
        app.swipeRight()
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 5))
    }

    /// Expert: all clues in Catalan, the accent key, and the English as a paid hint.
    func testCrosswordExpert() {
        launch("expert")
        XCTAssertTrue(el("home.side.mots").waitForExistence(timeout: 15))
        el("home.side.mots").tap()
        XCTAssertTrue(el("kiosk.expert").waitForExistence(timeout: 5))
        let toggle = app.switches["kiosk.expert"].firstMatch
        if toggle.exists { toggle.switches.firstMatch.exists ? toggle.switches.firstMatch.tap() : toggle.tap() } else { el("kiosk.expert").tap() }
        usleep(400_000)
        shot("14-kiosk-expert")
        el("kiosk.size.petit").tap()
        XCTAssertTrue(el("xw.clue").waitForExistence(timeout: 10))
        XCTAssertTrue(el("xw.expert").exists, "The puzzle is Expert")
        XCTAssertTrue(el("xw.key.accent").exists, "Expert has an accent key")
        el("xw.key.E").tap()
        el("xw.key.accent").tap()
        usleep(300_000)
        shot("14-xw-expert")
        audit("crossword-expert")
        if el("xw.english.hint").isEnabled {
            el("xw.english.hint").tap()
            XCTAssertTrue(el("xw.english").waitForExistence(timeout: 3), "The English shows under the Catalan clue")
        }
        shot("14-xw-english")
        el("xw.close").tap()
        XCTAssertTrue(el("kiosk.carryOn").waitForExistence(timeout: 5))
    }

    /// El diari: the rack, today's shared puzzle, a day in progress, the band switch and a finished day.
    func testDiari() {
        launch("diari")
        XCTAssertTrue(el("home.side.mots").waitForExistence(timeout: 15))
        el("home.side.mots").tap()
        XCTAssertTrue(el("kiosk.diari").waitForExistence(timeout: 5), "El diari is on the kiosk")
        usleep(400_000)
        shot("15-kiosk-diari")
        el("kiosk.diari").tap()
        XCTAssertTrue(el("diari.today").waitForExistence(timeout: 5), "The rack opens on today")
        usleep(400_000)
        shot("15-diari-rack")
        audit("diari")
        // An earlier day, typed into and closed: it keeps its place on the rack.
        el("diari.day.2026-12-03").tap()
        XCTAssertTrue(el("xw.clue").waitForExistence(timeout: 15), "An earlier day opens")
        usleep(400_000)
        shot("15-diari-xw")
        for k in ["A", "E", "S"] { el("xw.key.\(k)").tap() }
        el("xw.close").tap()
        XCTAssertTrue(el("diari.today").waitForExistence(timeout: 5), "Closing a day goes back to the rack")
        // Words from levels 1 to 25, then today's puzzle finished with Show word.
        XCTAssertTrue(el("diari.band").exists, "Two bands are open at level 30")
        app.buttons["Levels 1–25"].firstMatch.tap()
        usleep(400_000)
        shot("15-diari-band")
        el("diari.today").tap()
        XCTAssertTrue(el("xw.clue").waitForExistence(timeout: 15))
        // Wait past the summary's 0.9 s delay after each tap, so the last tap never races the screen change.
        // One query for "there and enabled", so a vanished button reads as false instead of failing.
        let showWord = app.buttons.matching(NSPredicate(format: "identifier == 'xw.word' AND enabled == true")).firstMatch
        for _ in 0..<40 where !el("xwdone.title").exists {
            if showWord.exists { showWord.tap() }
            usleep(1_500_000)
        }
        XCTAssertTrue(el("xwdone.title").waitForExistence(timeout: 5), "Finishing a day shows the summary")
        usleep(800_000)
        shot("15-diari-done")
        el("xwdone.done").tap()
        XCTAssertTrue(el("diari.close").waitForExistence(timeout: 5), "Done goes back to the rack")
        usleep(400_000)
        shot("15-diari-solved")
        el("diari.close").tap()
        XCTAssertTrue(el("kiosk.diari").waitForExistence(timeout: 5))
    }

    /// The plaça: three places, shops shuttered before their level.
    func testPlacaLocked() {
        launch("newcomer")
        XCTAssertTrue(el("home.side.forn").waitForExistence(timeout: 15))
        shot("16-placa-newcomer")
        el("home.side.forn").tap()
        XCTAssertTrue(el("forn.shutter").waitForExistence(timeout: 5), "The forn is shuttered before level 4")
        usleep(500_000)
        shot("16-forn-locked")
        audit("forn-locked")
        el("forn.toTower").tap()
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 5), "The locked shop sends you to the tower")
        el("home.side.mots").tap()
        usleep(800_000)
        shot("16-mots-locked")
    }

    /// Spell the word on screen by tapping its scraps in order. `wrongFirst` puts a decoy in the first slot.
    func spell(wrongFirst: Bool = false) {
        let answer = el("forn.answer")
        XCTAssertTrue(answer.waitForExistence(timeout: 5))
        let units = answer.label.components(separatedBy: "|")
        var scraps: [(Int, String)] = []
        for i in 0..<20 {
            let s = el("forn.scrap.\(i)")
            guard s.exists else { break }
            scraps.append((i, s.label))
        }
        var used: Set<Int> = []
        for (k, u) in units.enumerated() {
            let pick = (wrongFirst && k == 0) ? scraps.first { !used.contains($0.0) && $0.1 != u }
                                              : scraps.first { !used.contains($0.0) && $0.1 == u }
            guard let (i, _) = pick else { XCTFail("No scrap for \(u)"); return }
            used.insert(i)
            el("forn.scrap.\(i)").tap()
        }
    }

    /// Wait for the next ticket (or the summary).
    func nextWord(after old: String) {
        for _ in 0..<40 {
            if el("forndone.title").exists { return }
            // One snapshot, not exists-then-label: the word can be swapped out between two queries,
            // and a second query on a vanished element fails the test.
            if let a = try? el("forn.answer").snapshot(), a.label != old { return }
            usleep(200_000)
        }
    }

    /// The noticeboard: a goal's button closes the board, then the round counts in with a 3, 2, 1.
    func testGoalButtonStartsARound() {
        launch("home")
        XCTAssertTrue(el("home.tauler").waitForExistence(timeout: 15))
        el("home.tauler").tap()
        XCTAssertTrue(el("goals.sheet").waitForExistence(timeout: 5), "The noticeboard opens today's goals")
        usleep(500_000)
        shot("17-goals")
        audit("goals")
        // The goals change with the date; any tower goal will do.
        let tower = ["rounds3", "correct50", "fast10", "inARow15", "newWords10", "clearLevel", "review20", "revive5"]
        guard let id = tower.first(where: { el("goals.go.\($0)").exists }) else {
            XCTFail("At least one of today's goals is played on the tower"); return
        }
        el("goals.go.\(id)").tap()
        // The board slides away first, then the round counts in.
        XCTAssertTrue(el("round.countdown").waitForExistence(timeout: 10), "The goal's round opens with a 3, 2, 1")
        shot("17-goal-countdown")
        XCTAssertTrue(el("round.stop").waitForExistence(timeout: 10), "The goal's button starts a round")
        XCTAssertFalse(el("goals.sheet").exists, "The noticeboard has closed")
        usleep(500_000)
        shot("17-goal-round")
    }

    /// Fornada: the plaça with its new shops, the noticeboard, a batch with a wrong bake, Pista, and the summary.
    /// Both shop fronts fit above the bottom button with no scrolling: the Forn chalkboard and the
    /// kiosk's note must be fully on screen.
    func testShopsFit() {
        launch("home")
        XCTAssertTrue(el("home.side.forn").waitForExistence(timeout: 15))
        el("home.side.forn").tap()
        XCTAssertTrue(el("forn.chalkboard").waitForExistence(timeout: 8), "The forn shows its chalkboard")
        usleep(700_000)
        shot("40-forn-fit")
        let window = app.windows.firstMatch.frame
        let board = el("forn.chalkboard").frame
        XCTAssertGreaterThanOrEqual(board.minY, window.minY, "The chalkboard starts on screen")
        if el("forn.bake").exists {
            XCTAssertLessThanOrEqual(board.maxY, el("forn.bake").frame.minY + 6, "The chalkboard sits above the Bake button")
        }
        XCTAssertLessThanOrEqual(board.maxY, window.maxY, "The chalkboard ends on screen")
        el("home.side.mots").tap()
        XCTAssertTrue(el("kiosk.caption").waitForExistence(timeout: 8), "The kiosk shows its note")
        usleep(700_000)
        shot("40-kiosk-fit")
        let note = el("kiosk.caption").frame
        XCTAssertGreaterThanOrEqual(note.minY, window.minY, "The kiosk note starts on screen")
        XCTAssertLessThanOrEqual(note.maxY, window.maxY, "The kiosk note ends on screen")
        XCTAssertTrue(el("kiosk.size.mini").isHittable, "The magazines are on screen")
        XCTAssertTrue(el("kiosk.expert").frame.maxY <= window.maxY, "The expert switch is on screen")
    }

    /// The site's rush picture: a busy, frozen moment with orders, loaves and a word half spelled.
    func testRushShowcase() {
        launch("home", extra: ["-rushShowcase"])
        XCTAssertTrue(el("home.side.forn").waitForExistence(timeout: 15))
        el("home.side.forn").tap()
        XCTAssertTrue(el("forn.bake").waitForExistence(timeout: 8))
        el("forn.bake").tap()
        XCTAssertTrue(el("forn.ready.0").waitForExistence(timeout: 10), "A loaf is ready in the oven")
        XCTAssertTrue(el("forn.slot.0").exists, "A word is being spelled")
        usleep(900_000)
        shot("41-rush-busy")
    }

    func testFornada() {
        launch("home")
        XCTAssertTrue(el("home.nou.forn").waitForExistence(timeout: 15), "A newly opened forn gets a Nou tab")
        usleep(500_000)
        shot("16-placa-nou")
        audit("placa")
        el("home.tauler").tap()
        XCTAssertTrue(el("goals.sheet").waitForExistence(timeout: 5), "The noticeboard opens today's goals")
        usleep(500_000)
        shot("16-tauler")
        // The forn goal's Bake button closes the noticeboard and puts a batch in the oven. The goals
        // change with the date, so on a day without the forn goal, close the board and use the Forn tab.
        let viaGoal = el("goals.go.spell8").exists
        if viaGoal {
            el("goals.go.spell8").tap()
        } else {
            // Tap the dimmed plaça above the sheet to close it.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
            XCTAssertTrue(el("goals.sheet").waitForNonExistence(timeout: 5), "The noticeboard closes")
            XCTAssertTrue(el("home.side.forn").waitForExistence(timeout: 5))
            el("home.side.forn").tap()
            XCTAssertTrue(el("forn.bake").waitForExistence(timeout: 8), "The tab takes you to the forn")
            usleep(600_000)
            shot("16-forn")
            audit("forn")
            el("forn.bake").tap()
        }
        XCTAssertTrue(el("forn.answer").waitForExistence(timeout: 10), "A shift opens with a customer's ticket picked")
        usleep(400_000)
        shot("16-fornada-start")
        audit("fornada")
        // Customer 1: a wrong letter first. Its slot flashes red and the scrap pops back out.
        var old = el("forn.answer").label
        spell(wrongFirst: true)
        usleep(300_000)
        shot("16-fornada-wrong")
        usleep(700_000)
        let units = old.components(separatedBy: "|")
        for i in 0..<20 where el("forn.scrap.\(i)").exists && el("forn.scrap.\(i)").isHittable && el("forn.scrap.\(i)").label == units[0] {
            el("forn.scrap.\(i)").tap(); break
        }
        takeOut()
        // Customer 2: with Pista.
        nextWord(after: old)
        old = el("forn.answer").label
        el("forn.pista").tap()
        usleep(300_000)
        shot("16-fornada-pista")
        spell()
        XCTAssertTrue(el("forn.ready.0").waitForExistence(timeout: 8) || el("forn.ready.1").exists, "A bell: the loaf is ready")
        shot("16-fornada-hot")
        takeOut()
        // Customer 3, clean.
        nextWord(after: old)
        spell()
        takeOut()
        el("forn.close").tap()
        XCTAssertTrue(el("forndone.title").waitForExistence(timeout: 8), "Closing ends the shift")
        usleep(900_000)
        shot("16-fornada-done")
        audit("fornada-done")
        el("forndone.done").tap()
        XCTAssertTrue(el("forn.bake").waitForExistence(timeout: 5), "Done goes back to the forn")
        usleep(500_000)
        shot("16-forn-after")
    }

    /// Wait for a loaf to ring ready, then take it out of the oven.
    func takeOut() {
        for _ in 0..<40 {
            for slot in 0..<2 where el("forn.ready.\(slot)").exists {
                el("forn.oven.\(slot)").tap()
                usleep(300_000)
                return
            }
            usleep(200_000)
        }
        XCTFail("No loaf came out ready")
    }

    /// Every share picture, rendered on the phone.
    func testSharePictures() {
        for i in 0..<7 {
            launch(nil, extra: ["-shareGallery", "\(i)"])
            XCTAssertTrue(el("share.gallery").waitForExistence(timeout: 15))
            sleep(1)
            shot("11-share-\(i)")
            app.terminate()
        }
    }

    /// Stop a round before answering anything: one plain screen, then home.
    func testQuickStop() {
        launch("home")
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        el("home.play").tap()
        XCTAssertTrue(el("round.stop").waitForExistence(timeout: 5))
        usleep(400_000)
        el("round.stop").tap()
        XCTAssertTrue(el("summary.end").waitForExistence(timeout: 5), "Goes straight to the end card")
        XCTAssertFalse(el("summary.score").exists)
        shot("09-quick-stop")
        el("summary.done").tap()
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 5))
    }

    func testLibraryAndSettings() {
        launch("home")
        XCTAssertTrue(el("home.library").waitForExistence(timeout: 15))
        el("home.library").tap()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 5))
        shot("06-library")
        audit("library")
        el("library.tabs").buttons["Phrases"].firstMatch.tap()
        usleep(500_000)
        shot("06-library-phrases")
        el("library.tabs").buttons["Verbs"].firstMatch.tap()
        usleep(500_000)
        shot("06-library-verbs")
        el("library.tabs").buttons["Words"].firstMatch.tap()
        let search = app.searchFields.firstMatch
        if search.waitForExistence(timeout: 3) {
            search.tap()
            search.typeText("hello")
            shot("06-library-search")
            // iOS 26 shows a close button beside the search field.
            for label in ["Close", "Cancel"] where !el("library.done").exists {
                let b = app.buttons[label].firstMatch
                if b.exists { b.tap() }
            }
        }
        el("library.done").tap()

        el("home.settings").tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        shot("07-settings")
        audit("settings")
        app.swipeUp()
        shot("07-settings-lower")
        el("settings.credits").tap()
        shot("07-credits")
        app.navigationBars.buttons.firstMatch.tap()
        el("settings.done").tap()
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 5))
    }

    /// Punch cards, today's goals and cosmetics.
    /// Practise from the library: the library slides away, then the round counts in.
    func testLibraryPractise() {
        launch("home")
        XCTAssertTrue(el("home.library").waitForExistence(timeout: 15))
        el("home.library").tap()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 5))
        // The group header's own id can cover the button's, so look it up by label too.
        let practise = app.buttons.matching(NSPredicate(format: "identifier == 'library.practise' OR label BEGINSWITH 'Practise'")).firstMatch
        for _ in 0..<4 where !practise.exists { app.swipeUp() }
        XCTAssertTrue(practise.waitForExistence(timeout: 5), "Some group has met cards to practise")
        practise.tap()
        XCTAssertTrue(el("round.countdown").waitForExistence(timeout: 10), "Library practice opens with a 3, 2, 1")
        shot("06-library-countdown")
        XCTAssertTrue(el("round.stop").waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars["Library"].exists, "The library has closed")
    }

    func testTrophyRoom() {
        launch("home")
        XCTAssertTrue(el("home.trophies").waitForExistence(timeout: 15))
        el("home.trophies").tap()
        XCTAssertTrue(app.navigationBars["Trophies"].waitForExistence(timeout: 5))
        shot("09-trophies")
        audit("trophies")
        app.swipeUp()
        shot("09-trophies-cards")
        app.swipeUp(); app.swipeUp()
        shot("09-trophies-colla")
        // Buy something: the parcel, then the moment.
        let kraft = el("cosmetic.finish.kraft")
        for _ in 0..<3 where !kraft.isHittable { app.swipeUp() }
        if kraft.waitForExistence(timeout: 3) {
            kraft.tap()
            XCTAssertTrue(el("purchase.buy").waitForExistence(timeout: 5))
            shot("09-purchase-ask")
            el("purchase.buy").tap()
            XCTAssertTrue(el("purchase.wear").waitForExistence(timeout: 5))
            usleep(1_200_000)
            shot("09-purchase-yours")
            el("purchase.wear").tap()
        }
        // The gold one: its label must read on the night sky.
        let gold = el("cosmetic.shirt.orpur")
        for _ in 0..<4 where !gold.exists || !gold.isHittable { app.swipeDown() }
        for _ in 0..<6 where gold.exists && !gold.isHittable { app.scrollViews.element(boundBy: 1).swipeLeft() }
        if gold.exists && gold.isHittable {
            gold.tap()
            if el("purchase.close").waitForExistence(timeout: 5) {
                usleep(800_000)
                shot("09-purchase-gold")
                el("purchase.close").tap()
            }
        }
        el("trophies.done").tap()
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 5))
    }

    /// The plaça scenes behind a speed run, and the new rows in Trophies.
    func testPlacaScenes() {
        let looks = [
            "placa.revetlla,banner.estels,timer.llamp,shirt.estiu",
            "placa.mar,banner.llums,timer.castanyes,shirt.cel",
            "placa.gegants,banner.gracia",
            "placa.muntanya,banner.roses,shirt.blanc",
            "placa.hivern,banner.estels",
            "placa.nit,banner.llums",
            "placa.alba,banner.flags",
        ]
        for look in looks {
            launch("speedRun", extra: ["-equip", look])
            XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
            if look.hasPrefix("placa.hivern") || look.hasPrefix("placa.nit") { shot("10-home-\(look.prefix(while: { $0 != "," }))") }
            el("home.play").tap()
            XCTAssertTrue(el("speedrun.start").waitForExistence(timeout: 5))
            el("speedrun.start").tap()
            tapOption(correct: true); usleep(600_000)
            tapOption(correct: true); usleep(300_000)
            shot("10-\(look.prefix(while: { $0 != "," }))")
            app.terminate()
        }
        launch("home", extra: ["-equip", "finish.flors,icon.night,placa.hivern"])
        XCTAssertTrue(el("home.trophies").waitForExistence(timeout: 15))
        el("home.trophies").tap()
        XCTAssertTrue(app.navigationBars["Trophies"].waitForExistence(timeout: 5))
        let icon = el("cosmetic.icon.night")
        for _ in 0..<10 where !icon.isHittable { app.swipeUp() }
        shot("10-trophies-icons-placa")
        app.swipeUp()
        shot("10-trophies-more")
        app.swipeUp()
        shot("10-trophies-banners")
    }

    /// Every level cleared: the Carregat screen, then the top of the tower.
    func testSummit() {
        launch("summit")
        XCTAssertTrue(el("summit.done").waitForExistence(timeout: 30))
        sleep(2)
        shot("10-summit")
        audit("summit")
        el("summit.done").tap()
        XCTAssertTrue(el("home.top").waitForExistence(timeout: 5))
        shot("10-home-top")
    }

    /// The biggest accessibility text size.
    func testLargeText() {
        launch("speedRun", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(el("home.play").waitForExistence(timeout: 15))
        shot("08-large-home")
        audit("large-home")
        el("home.play").tap()
        XCTAssertTrue(el("speedrun.start").waitForExistence(timeout: 5))
        shot("08-large-intro")
        el("speedrun.start").tap()
        _ = el("option.correct").waitForExistence(timeout: 5)
        shot("08-large-card")
        audit("large-card")
        tapOption(correct: false)
        usleep(300_000)
        shot("08-large-wrong")
    }
}
