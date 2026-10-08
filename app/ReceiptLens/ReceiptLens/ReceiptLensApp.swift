//
//  ReceiptLensApp.swift
//  ReceiptLens
//
//  Created by Michael Placido on 10/8/26.
//

import SwiftUI

@main
struct ReceiptLensApp: App {
    @StateObject private var settings = SettingsStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
        }
    }
}
