import CoreGraphics
import CoreText
import Foundation
import Testing

@Test func oldProfileIsMigratedOnceAndNeverResurrectedAfterRemoval() throws {
    let name = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    defaults.set(Data(#"{"role":"Developer","facts":"Swift","english":"B2"}"#.utf8), forKey: "interviewProfile")
    var profiles = InterviewProfiles.load(from: defaults)
    let migrated = try #require(profiles.selected)
    #expect(migrated.name == "Developer")
    #expect(migrated.context == InterviewProfile(role: "Developer", facts: "Swift", english: "B2"))
    #expect(defaults.data(forKey: "interviewProfile") == nil)
    #expect(InterviewProfiles.load(from: defaults) == profiles)
    let removed = profiles.remove(migrated.id)
    #expect(removed && profiles.persist(to: defaults))
    #expect(InterviewProfiles.load(from: defaults).items.isEmpty)
}

@Test func namesAreUniqueAndEditingKeepsIdentity() throws {
    var profiles = InterviewProfiles()
    let first = SavedProfile(name: "Design")
    let second = SavedProfile(name: "  design ")
    let saved = profiles.save(first)
    let duplicate = profiles.save(second)
    let blank = profiles.save(SavedProfile(name: "  "))
    #expect(saved && !duplicate && !blank)
    var edited = first
    edited.name = "UX"
    edited.context.english = "C1"
    let updated = profiles.save(edited)
    #expect(updated && profiles.items == [edited])
    #expect(profiles.selected?.id == first.id)
    edited.context.facts = String(repeating: "a", count: 1501)
    let oversized = profiles.save(edited)
    #expect(!oversized && profiles.selected?.context.facts == "")
}

@Test func selectingAndRemovingProfilesKeepsOtherContextsSeparate() throws {
    let name = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let design = SavedProfile(name: "Design", context: InterviewProfile(facts: "Figma"))
    let coding = SavedProfile(name: "Coding", context: InterviewProfile(facts: "Swift"))
    var profiles = InterviewProfiles()
    _ = profiles.save(design)
    _ = profiles.save(coding)
    _ = profiles.select(design.id)
    #expect(profiles.persist(to: defaults))
    var restored = InterviewProfiles.load(from: defaults)
    #expect(restored.selected == design)
    _ = restored.remove(design.id)
    #expect(restored.selected == nil && restored.items == [coding])
    _ = restored.select(coding.id)
    _ = restored.select(nil)
    #expect(restored.persist(to: defaults))
    #expect(InterviewProfiles.load(from: defaults).selected == nil)
}

@Test func importReviewsTXTAndNeverTruncatesOrSavesAutomatically() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
    defer { try? FileManager.default.removeItem(at: url) }
    let original = String(repeating: "Confirmado", count: 200)
    try ("\r\n" + original + "\r\nSwift\n").write(to: url, atomically: true, encoding: .utf8)
    var review = try ResumeReview.read(url)
    #expect(review.text == original + "\nSwift")
    review.text = "Reviewed"
    #expect(review.combined(with: "Old", replacing: false) == "Old\nReviewed")
    #expect(review.combined(with: "Old", replacing: true) == "Reviewed")
    #expect(throws: ResumeReview.Failure.empty) { try ResumeReview(" \n ") }
}

@Test(arguments: [true, false]) func readsTextPDFAndOffersPasteForImagePDF(withText: Bool) throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
    defer { try? FileManager.default.removeItem(at: url) }
    var bounds = CGRect(x: 0, y: 0, width: 300, height: 200)
    let context = try #require(CGContext(url as CFURL, mediaBox: &bounds, nil))
    context.beginPDFPage(nil)
    if withText {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: "Swift skills"))
        context.textPosition = CGPoint(x: 20, y: 100)
        CTLineDraw(line, context)
    } else {
        context.fill(bounds)
    }
    context.endPDFPage()
    context.closePDF()
    if withText {
        let review = try ResumeReview.read(url)
        #expect(review.text.contains("Swift skills"))
    } else {
        #expect(throws: ResumeReview.Failure.empty) { try ResumeReview.read(url) }
    }
}
