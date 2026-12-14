import AppKit
import DayCueUI
import SwiftUI

@main
struct DayCueApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: appDelegate.viewModel)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1120, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .saveItem) {
                Button("保存今日计划") {
                    appDelegate.saveTodayFromMenu()
                }
                .keyboardShortcut("s", modifiers: .command)
            }
            CommandGroup(replacing: .appSettings) {
                Button("设置…") {
                    appDelegate.openSettingsFromMenu()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandGroup(replacing: .printItem) {}
            CommandMenu("显示") {
                Button("今日") {
                    appDelegate.showTodayFromMenu()
                }
                .keyboardShortcut("1", modifiers: .command)
                Button("历史") {
                    appDelegate.showHistoryFromMenu()
                }
                .keyboardShortcut("2", modifiers: .command)
            }
        }
    }
}
