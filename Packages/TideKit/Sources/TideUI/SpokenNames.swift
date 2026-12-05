import SwiftUI
import TideKit

// Place names said as the user wants (session 13, `Pronunciation`): VoiceOver labels here; read aloud
// in the app (`AVSpeechUtterance.spoken`, kept out of the widget: AVFoundation costs widget memory).

extension Text {
    /// A VoiceOver label: `text` with its place names marked with their pronunciation.
    public init(spoken text: String) {
        var a = AttributedString(text)
        for m in Pronunciation.marks(in: text) {
            if let r = Range(m.range, in: a) { a[r].accessibilitySpeechPhoneticNotation = m.ipa }
        }
        self.init(a)
    }
}
