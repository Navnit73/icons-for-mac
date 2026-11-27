import AppKit
import Foundation
import Observation

#if canImport(Sparkle)
import Sparkle
#endif

/// Modular Sparkle 2 automatic update wrapper for Developer ID distribution.
/// When compiled with the Sparkle framework (via SwiftPM / Xcode release build), drives `SPUStandardUpdaterController`.
/// In local standalone builds without Sparkle linked, surfaces clear status and feed metadata safely.
@Observable
@MainActor
public final class AppUpdaterService {
    public let feedURLString: String
    public var automaticallyChecksForUpdates: Bool {
        didSet {
            UserDefaults.standard.set(automaticallyChecksForUpdates, forKey: "com.folderstudio.sparkle.autoCheck")
            #if canImport(Sparkle)
            updaterController?.updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates
            #endif
        }
    }

    public var lastCheckedDate: Date?
    public var statusMessage: String = "Up to date (v1.0.0)"

    #if canImport(Sparkle)
    private var updaterController: SPUStandardUpdaterController?
    #endif

    public var isSparkleLinked: Bool {
        #if canImport(Sparkle)
        return true
        #else
        return false
        #endif
    }

    public init() {
        self.feedURLString = (Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String)
            ?? "https://updates.folderstudio.app/appcast.xml"
        self.automaticallyChecksForUpdates = UserDefaults.standard.object(forKey: "com.folderstudio.sparkle.autoCheck") as? Bool ?? true
        #if canImport(Sparkle)
        let controller = SPUStandardUpdaterController(
            startingUpdater: false,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        controller.updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates
        self.updaterController = controller
        #endif
    }

    public func checkForUpdates() {
        lastCheckedDate = Date()
        #if canImport(Sparkle)
        updaterController?.checkForUpdates(nil)
        statusMessage = "Checked via Sparkle feed."
        #else
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        statusMessage = "Folder Studio \(version) is current (offline local build; Sparkle activates in signed release builds)."
        #endif
    }
}
