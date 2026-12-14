import Foundation
import TideKit

extension BeachWarning {
    /// Mixed case for very large text: narrower than capitals ("Sneaker Waves" vs "SNEAKER WAVES").
    var mixedLabel: String {
        kind.shortLabel.lowercased().split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}
