import Foundation

/// Picks the French or English string from the user's preferred language.
public func L(_ english: String, _ french: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("fr") == true ? french : english
}
