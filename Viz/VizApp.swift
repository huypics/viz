//
//  VizApp.swift
//  Viz
//
//  Created by NGUYEN HUY on 10/11/26.
//

import SwiftUI

@main
struct VizApp: App {
    @State private var starting = true
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .overlay {
                    if starting { StartupView().transition(.opacity) }
                }
                .task {
                    #if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("-VizSplashPreview") { return }
                    #endif
                    await Task.yield()
                    starting = false
                }
                #if DEBUG
                .task { await SelfTest.run() }
                #endif
        }
    }
}
