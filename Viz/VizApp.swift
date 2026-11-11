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
#if DEBUG
    @State private var uiFixture: VideoProject?
    @State private var uiFixtureStatus: String?
#endif
    var body: some Scene {
        WindowGroup {
            Group {
#if DEBUG
                if let uiFixture { EditorView(project: uiFixture) }
                else { ContentView() }
#else
                ContentView()
#endif
            }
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
                .overlay(alignment: .topLeading) {
                    if let uiFixtureStatus {
                        Text(uiFixtureStatus).font(.system(size: 1))
                            .accessibilityIdentifier("fixture.status")
                    }
                }
                .task {
                    let args = ProcessInfo.processInfo.arguments
                    if args.contains("-VizUIFixtureCreate") {
                        let start = args.firstIndex(of: "-VizFixtureStart").flatMap { index in
                            args.indices.contains(index + 1) ? Double(args[index + 1]) : nil
                        } ?? 1
                        uiFixture = await SelfTest.createUIFixture(start: start, imageFirst: args.contains("-VizFixtureImage"), patterned: args.contains("-VizFixturePattern"))
                        uiFixtureStatus = uiFixture?.id.uuidString ?? "fixture-failed"
                    } else if let index = args.firstIndex(of: "-VizUIFixtureDelete"), args.indices.contains(index + 1),
                              let project = ProjectStore.load().first(where: { $0.id.uuidString == args[index + 1] && $0.title == "Synthetic interaction fixture" }) {
                        do { try ProjectStore.delete(project); uiFixtureStatus = "deleted" }
                        catch { uiFixtureStatus = "delete-failed" }
                    } else if let index = args.firstIndex(of: "-VizUIExportCheck"), args.indices.contains(index + 1) {
                        let report = ProjectStore.root.appendingPathComponent("text-timing-export-test.txt")
                        try? FileManager.default.removeItem(at: report)
                        await SelfTest.textTimingExportTest(id: args[index + 1])
                        uiFixtureStatus = (try? String(contentsOf: report, encoding: .utf8)) ?? "export-check-failed"
                    } else if let index = args.firstIndex(of: "-VizUIOrderExportCheck"), args.indices.contains(index + 1) {
                        uiFixtureStatus = await SelfTest.reorderedClipExportTest(id: args[index + 1])
                    } else { await SelfTest.run() }
                }
                #endif
        }
    }
}
