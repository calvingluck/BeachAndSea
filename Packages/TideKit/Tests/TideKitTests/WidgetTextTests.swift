import Foundation
import Testing
@testable import TideKit

@Suite struct WidgetTextTests {
    @Test(arguments: WidgetText.Kind.allCases) func everyKindHasBothParts(_ kind: WidgetText.Kind) {
        let t = WidgetText(kind)
        #expect(!t.description.isEmpty)
        #expect(!t.introduction.isEmpty)
        let all = (t.description + t.introduction).map(Speech.ownText).joined(separator: "\n")
        #expect(!all.contains("---"))
        if ProcessInfo.processInfo.environment["PRINT_SPOKEN"] != nil { print("## \(kind.rawValue)\n\(all)") }
    }

    #if canImport(Darwin)
    /// The website (README) and the app use the same words (user's choice E, December 22, 2026).
    @Test(arguments: [(WidgetText.Kind.beach, "Beach"), (.sea, "Sea"), (.weather, "Sea Weather"), (.wind, "Sea Wind"),
                      (.waves, "Sea Waves"), (.glance, "Beach Glance"), (.value, "Beach Value")])
    func readmeMatches(_ kind: WidgetText.Kind, _ name: String) throws {
        var root = URL(filePath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let readme = try String(contentsOf: root.appending(path: "README.md"), encoding: .utf8)
        let section = try #require(readme.components(separatedBy: "\n#### \(name)\n").dropFirst().first)
        let body = try #require(section.components(separatedBy: "\n#").first).trimmingCharacters(in: .whitespacesAndNewlines)
        let t = WidgetText(kind)
        #expect(body == (t.description + t.introduction).joined(separator: "\n\n"))
    }
    #endif
}
