import Foundation

/// Place names the speech voice says wrongly, with how to say them (session 13: the user's list of Oregon
/// pronunciations, e.g. Depoe Bay "DEE-poh", Yaquina "ya-KWINN-ah"). Read aloud and VoiceOver mark each name
/// with its IPA; the voice then says it as written there. Siri and notifications read plain text, so they
/// can't use these.
///
/// IPA without length marks (ː) or secondary stress (ˌ): with them the voice was choppy and said some
/// syllables twice (user, session 13). Left out because the name is said differently elsewhere: Aloha
/// (Hawaii), Eugene (Eugene Island, Louisiana), Detroit.
public enum Pronunciation {
    /// (text to find, the word in it that gets the IPA, IPA). Found as whole words, any case (NWS text is
    /// often in capitals).
    static let table: [(find: String, word: String, ipa: String)] = [
        ("Depoe", "Depoe", "ˈdipoʊ"),
        ("Gleneden", "Gleneden", "ɡlɛnˈidən"),
        ("Siletz", "Siletz", "səˈlɛts"),
        ("Alsea", "Alsea", "ˈælsi"),
        ("Astoria", "Astoria", "æsˈtɔriə"),
        ("Champoeg", "Champoeg", "ʃæmˈpui"),
        ("Clackamas", "Clackamas", "ˈklækəməs"),
        ("Coos", "Coos", "kus"),
        ("Coquille", "Coquille", "koʊˈkil"),
        ("Dalles", "Dalles", "dælz"),
        ("Deschutes", "Deschutes", "dəˈʃuts"),
        ("Estacada", "Estacada", "ɛstəˈkeɪdə"),
        ("Gervais", "Gervais", "dʒərˈvɪs"),
        ("Hubbard", "Hubbard", "ˈhʌbərd"),
        ("Klamath", "Klamath", "ˈklæməθ"),
        ("La Grande", "Grande", "ɡrænd"),
        ("Madras", "Madras", "ˈmædrəs"),
        ("Maupin", "Maupin", "ˈmɔpɪn"),
        ("Molalla", "Molalla", "moʊˈlɑlə"),
        ("Mulino", "Mulino", "məˈlaɪnoʊ"),
        ("Multnomah", "Multnomah", "mʌltˈnoʊmə"),
        ("Nehalem", "Nehalem", "niˈheɪləm"),
        ("Nyssa", "Nyssa", "ˈnɪsə"),
        ("Philomath", "Philomath", "fɪˈloʊməθ"),
        ("Scio", "Scio", "ˈsaɪoʊ"),
        ("Siuslaw", "Siuslaw", "saɪˈjuslɔ"),
        ("Tigard", "Tigard", "ˈtaɪɡərd"),
        ("Tillamook", "Tillamook", "ˈtɪləmʊk"),
        ("Tualatin", "Tualatin", "tuˈɔlətɪn"),
        ("Umatilla", "Umatilla", "juməˈtɪlə"),
        ("Umpqua", "Umpqua", "ˈʌmpkwɑ"),
        ("Wallowa", "Wallowa", "wəˈlaʊwə"),
        ("Willamina", "Willamina", "wɪləˈmaɪnə"),
        ("Yachats", "Yachats", "ˈjɑhɑts"),
        ("Yaquina", "Yaquina", "jəˈkwɪnə"),
    ]

    private static let patterns: [(NSRegularExpression, String, String)] = table.map {
        (try! NSRegularExpression(pattern: "\\b" + NSRegularExpression.escapedPattern(for: $0.find) + "\\b",
                                  options: .caseInsensitive), $0.word, $0.ipa)
    }

    /// Where the names are in `text`, and how to say each. Only the word itself, never punctuation after it.
    public static func marks(in text: String) -> [(range: Range<String.Index>, ipa: String)] {
        let ns = text as NSString
        var out: [(Range<String.Index>, String)] = []
        for (regex, word, ipa) in patterns {
            for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                let inner = ns.range(of: word, options: .caseInsensitive, range: m.range)
                if let r = Range(inner, in: text) { out.append((r, ipa)) }
            }
        }
        return out.sorted { $0.0.lowerBound < $1.0.lowerBound }
    }
}
