import SwiftUI

@main
public struct FolderStudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    public init() {}

    public var body: some Scene {
        WindowGroup("Folder Studio") {
            ContentView(appState: appState)
                .frame(minWidth: 1060, minHeight: 680)
        }
        .windowStyle(.automatic)
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    appState.updaterService.checkForUpdates()
                }
                Button("Open Source Licenses…") {
                    appState.isOpenSourceLicensesPresented = true
                }
            }

            CommandGroup(replacing: .newItem) {
                Button("New Custom Design") {
                    appState.activeEditingDesignID = nil
                    appState.selectedSection = .customCreator
                }
                .keyboardShortcut("n", modifiers: [.command])

                Button("Import Image…") {
                    appState.selectedSection = .myImages
                    let urls = appState.permissionManager.pickImageFiles(allowsMultiple: true)
                    _ = appState.importUserImages(from: urls)
                }
                .keyboardShortcut("i", modifiers: [.command])

                Divider()

                Button("Quick Jump…") {
                    appState.isCommandPalettePresented = true
                }
                .keyboardShortcut("k", modifiers: [.command])
            }

            CommandMenu("Folders") {
                Button("Add Folders to Workspace…") {
                    let urls = appState.permissionManager.pickFolders(allowsMultiple: true, title: "Add Folders", prompt: "Add")
                    appState.addFoldersToWorkspace(urls)
                    appState.selectedSection = .myFolders
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button("Undo Last Folder Icon Change") {
                    appState.undoLastFolderChange()
                }
                .disabled(appState.folderIconService.recentUndoActions.isEmpty)

                Divider()

                Button("Backup & Restore") {
                    appState.selectedSection = .backupRestore
                }
            }
        }
    }
}
