import Foundation

/// Resolves the shared App Group container URL dynamically across Xcode, TestFlight,
/// Sideloadly, and SideStore (which often rewrite bundle IDs and App Group entitlements).
enum AppGroupHelper {
    private static let stateFileName = "wordlock_state_v1.json"
    private static let defaultGroupID = "group.com.wordlock.app"
    private static let fileCoordinator = NSFileCoordinator()

    struct ContainerResolution {
        let directoryURL: URL
        let groupID: String
        let isSharedAppGroup: Bool
    }

    static func resolveContainer() -> ContainerResolution {
        let fileManager = FileManager.default

        for candidate in candidateGroupIDs() {
            if let url = fileManager.containerURL(forSecurityApplicationGroupIdentifier: candidate) {
                return ContainerResolution(
                    directoryURL: url,
                    groupID: candidate,
                    isSharedAppGroup: true
                )
            }
        }

        let fallback = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        ensureDirectoryExists(fallback)
        return ContainerResolution(
            directoryURL: fallback,
            groupID: "מקומי (ללא App Group)",
            isSharedAppGroup: false
        )
    }

    static var stateFileURL: URL {
        let resolution = resolveContainer()
        ensureDirectoryExists(resolution.directoryURL)
        return resolution.directoryURL.appendingPathComponent(stateFileName)
    }

    static func loadStore() -> PersistedStore? {
        let url = stateFileURL
        var loadedData: Data?
        var coordinatorError: NSError?

        fileCoordinator.coordinate(readingItemAt: url, options: [], error: &coordinatorError) { readURL in
            loadedData = try? Data(contentsOf: readURL)
        }

        guard let data = loadedData else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(PersistedStore.self, from: data)
    }

    static func saveStore(_ store: PersistedStore) {
        let url = stateFileURL
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(store) else { return }

        var coordinatorError: NSError?
        fileCoordinator.coordinate(writingItemAt: url, options: .forReplacing, error: &coordinatorError) { writeURL in
            try? data.write(to: writeURL, options: [.atomic])
        }
    }

    // MARK: - Group ID Discovery

    private static func candidateGroupIDs() -> [String] {
        var candidates: [String] = []

        for group in provisionAppGroups() where !candidates.contains(group) {
            candidates.append(group)
        }

        if let bundleID = Bundle.main.bundleIdentifier {
            let mainBundleID = stripWidgetSuffix(from: bundleID)
            let derivedGroup = "group.\(mainBundleID)"
            if !candidates.contains(derivedGroup) {
                candidates.append(derivedGroup)
            }
        }

        if !candidates.contains(defaultGroupID) {
            candidates.append(defaultGroupID)
        }

        return candidates
    }

    private static func stripWidgetSuffix(from bundleID: String) -> String {
        let suffixes = [".WordLockWidget", ".Widget", ".widget"]
        for suffix in suffixes where bundleID.hasSuffix(suffix) {
            return String(bundleID.dropLast(suffix.count))
        }
        return bundleID
    }

    /// Reads the embedded.mobileprovision plist payload so sideloaded builds with
    /// rewritten App Group identifiers (e.g. group.com.user.wordlock) resolve automatically.
    private static func provisionAppGroups() -> [String] {
        guard let provisionURL = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let rawData = try? Data(contentsOf: provisionURL) else {
            return []
        }

        let content = String(decoding: rawData, as: UTF8.self)
        guard let startRange = content.range(of: "<plist"),
              let endRange = content.range(of: "</plist>", range: startRange.lowerBound..<content.endIndex) else {
            return []
        }

        let plistXML = String(content[startRange.lowerBound..<endRange.upperBound])
        guard let plistData = plistXML.data(using: .utf8),
              let plist = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String] else {
            return []
        }

        return groups
    }

    private static func ensureDirectoryExists(_ url: URL) {
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
