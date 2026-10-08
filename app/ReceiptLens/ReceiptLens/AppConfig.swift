//
//  AppConfig.swift
//  ReceiptLens
//
//  The default rules and glossary shipped inside the app (copied from config/ at build time).
//  Step 6 adds the owner's own edits on top of these.
//

import Foundation
import ReceiptLensCore

enum AppConfig {
    static let rules: Rules = load("rules", Rules.load)
    static let glossary: Glossary = load("glossary", Glossary.load)

    private static func load<T>(_ name: String, _ decode: (Data) throws -> T) -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            fatalError("\(name).json is missing from the app. Check it is in the Resources build phase.")
        }
        do {
            return try decode(Data(contentsOf: url))
        } catch {
            fatalError("\(name).json could not be read: \(error)")
        }
    }
}
