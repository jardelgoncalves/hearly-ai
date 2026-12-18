import CoreGraphics
import Foundation
import Testing

@Test func readingPagesKeepWholeLinesAndOverlapWithoutOvershooting() {
    let height = ReadingScroll.viewport(available: 81, lineHeight: 29)
    #expect(height == 61)
    let start = ReadingScroll(offset: -5, height: height, content: 189)
    #expect(!start.above && start.below)
    #expect(start.target(forward: true, lineHeight: 29) == 32)
    let end = ReadingScroll(offset: 150, height: height, content: 189)
    #expect(end.above && !end.below)
    #expect(end.target(forward: true, lineHeight: 29) == 128)
    #expect(end.target(forward: false, lineHeight: 29) == 96)
    let large = ReadingScroll(height: 117, content: 400)
    #expect(large.target(forward: true, lineHeight: 21) == 96)
    let short = ReadingScroll(height: 117, content: 40)
    #expect(!short.above && !short.below)
    #expect(short.target(forward: true, lineHeight: 21) == 0)
}

@Test func simulatedReadingResetsOnContentChangesOnly() throws {
    var session = Session()
    session.start()
    let first = try #require(session.reading)
    session.togglePause()
    #expect(session.reading == first)
    session.togglePause()
    session.regenerate()
    let other = try #require(session.reading)
    #expect(other.id != first.id && other.question == first.question)
    session.changeStyle(.notes)
    let notes = try #require(session.reading)
    #expect(notes.id != first.id && notes.style == .notes)
    session.next()
    #expect(session.reading?.id != notes.id)
    session.end()
    #expect(session.reading == nil)
}

@Test func repeatedStartDoesNotResetSession() {
    var session = Session()
    #expect(session.phase == .idle)
    #expect(session.turn == nil)
    session.togglePause(at: 1)
    session.start(at: 8)
    session.next()
    session.start(at: 10)
    session.select(.teamwork)
    #expect(session.profile == .frontend)
    #expect(session.index == 1)
    #expect(session.elapsed(at: 12) == 4)
}

@Test func pauseFreezesContentAndClock() {
    var session = Session()
    session.start(at: 4)
    session.togglePause(at: 9)
    let text = session.answer
    session.next()
    session.regenerate()
    session.changeStyle(.notes)
    session.start(at: 12)
    #expect(session.phase == .paused)
    #expect(session.answer == text)
    #expect(session.elapsed(at: 23) == 5)
    session.togglePause(at: 30)
    #expect(session.elapsed(at: 32) == 7)
    session.end()
    #expect(session.elapsed(at: 40) == 0)
}

@Test(arguments: Profile.allCases)
func stylesAndEnd(profile: Profile) {
    var session = Session()
    session.select(profile)
    session.start()
    for index in profile.turns.indices {
        #expect(session.index == index)
        for style in Style.allCases {
            session.changeStyle(style)
            let first = session.answer
            session.regenerate()
            #expect(first != session.answer)
            #expect(session.turn?.question == profile.turns[index].question)
        }
        session.next()
    }
    #expect(!session.hasNext)
    #expect(session.index == profile.turns.count - 1)
    session.togglePause()
    session.end()
    #expect(session.phase == .idle)
    #expect(session.answer == nil)
    #expect(session.profile == profile)
    #expect(session.index == 0)
    #expect(!session.alternative)
}

@Test func expansionKeepsNearestCorner() {
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 870)
    for x in [20, 1020] {
        let old = CGRect(x: x, y: 500, width: 400, height: 320)
        let new = PanelLayout.resized(old, to: CGSize(width: 460, height: 500), visible: screen)
        #expect(new.maxY == old.maxY)
        #expect(x == 20 ? new.minX == old.minX : new.maxX == old.maxX)
    }
}

@Test func disconnectedDisplayAndSmallScreen() {
    let screen = CGRect(x: -1024, y: 120, width: 1024, height: 540)
    let result = PanelLayout.frame(size: CGSize(width: 1000, height: 900), visible: screen,
                                   topLeft: CGPoint(x: 1580, y: 1550))
    #expect(screen.contains(result))
    #expect(result.maxX == -12)
    #expect(result.size == CGSize(width: 900, height: 520))
}

@MainActor @Test func panelAndMenuUseTheSameSession() {
    let model = HearlyModel()
    var phases: [Session.Phase] = []
    var resizeCount = 0
    var visible = true
    model.hidePanel = { visible = false }
    model.updateStatus = { [weak model] in
        if let model { phases.append(model.session.phase) }
    }
    model.resizePanel = { resizeCount += 1 }
    model.session.start(at: 1)
    model.expanded = true
    model.expanded = true
    model.session.next()
    model.hidePanel()
    model.session.togglePause(at: 5)
    #expect(!visible)
    #expect(model.session.index == 1)
    #expect(model.expanded)
    model.session.togglePause(at: 9)
    model.session.end()
    #expect(phases == [.playing, .paused, .playing, .idle])
    #expect(!model.expanded)
    #expect(resizeCount == 2)
}

@Test func presetsFitBothModesAndKeepThePanelOnScreen() {
    let screen = CGRect(x: 0, y: 0, width: 1024, height: 600)
    for preset in PanelPreset.allCases {
        let small = preset.size(expanded: false)
        let large = preset.size(expanded: true)
        #expect(large.width > small.width && large.height > small.height)
        let result = PanelLayout.resized(CGRect(x: 400, y: 300, width: 400, height: 280),
                                         to: large, visible: screen)
        #expect(screen.contains(result))
    }
    #expect(PanelPreset.standard.size(expanded: false) == CGSize(width: 480, height: 390))
}
