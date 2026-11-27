import Foundation
import Observation

public enum LicenseTier: String, Codable, Sendable {
    case free = "Free"
    case pro = "Pro"
}

public enum ProFeature: String, CaseIterable, Identifiable, Sendable {
    case fullIconLibrary = "Full 320+ Built-in Icon Library"
    case unlimitedDesigns = "Unlimited Saved Custom Designs"
    case bulkCustomization = "Bulk Folder Customization & Auto-Mapping"
    case advancedCreatorEffects = "Advanced Layer Effects & Multi-Layer Editing"
    case fullBackupExport = "Bulk Restore & Configuration Export/Import"
    case twemojiPack = "Twemoji Open-Source Artwork Mode"

    public var id: String { rawValue }
}

/// Modular offline-first licensing manager preparing Folder Studio for commercial freemium distribution.
/// Core functionality remains 100% usable offline with no account or online server required.
@Observable
@MainActor
public final class LicenseManager {
    private let defaults: UserDefaults
    private let tierKey = "com.folderstudio.license.tier"
    private let keyStorageKey = "com.folderstudio.license.offlineKey"

    public static let freeDesignLimit = 5

    public var tier: LicenseTier {
        didSet { defaults.set(tier.rawValue, forKey: tierKey) }
    }

    public var activatedLicenseKey: String? {
        didSet { defaults.set(activatedLicenseKey, forKey: keyStorageKey) }
    }

    public var isPro: Bool { tier == .pro }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedTier = defaults.string(forKey: tierKey)
        // Default to Pro preview enabled or Free? Let's default to Pro unlocked only if key stored,
        // otherwise Free — with an easy 1-click offline Pro evaluation switch in Settings & Pro prompts.
        self.tier = LicenseTier(rawValue: savedTier ?? "") ?? .free
        self.activatedLicenseKey = defaults.string(forKey: keyStorageKey)
    }

    public func isUnlocked(_ feature: ProFeature) -> Bool {
        tier == .pro
    }

    public func canSaveAdditionalDesign(currentCount: Int) -> Bool {
        tier == .pro || currentCount < Self.freeDesignLimit
    }

    /// Validates and activates an offline license key formatted as `FSPRO-XXXX-XXXX-XXXX`.
    /// Designed so a payment provider SDK (Paddle, LemonSqueezy, StoreKit 2) can drop in without altering views.
    @discardableResult
    public func activateOfflineLicenseKey(_ rawKey: String) -> Bool {
        let normalized = rawKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let parts = normalized.split(separator: "-")
        guard parts.count == 4,
              parts[0] == "FSPRO",
              parts[1].count == 4,
              parts[2].count == 4,
              parts[3].count == 4 else {
            return false
        }
        activatedLicenseKey = normalized
        tier = .pro
        return true
    }

    public func enableLocalProPreview() {
        activatedLicenseKey = "FSPRO-LOCAL-EVAL-2026"
        tier = .pro
    }

    public func revertToFreeTier() {
        activatedLicenseKey = nil
        tier = .free
    }
}
