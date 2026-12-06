import Foundation

struct ProjectSnapshot: Codable {
    var formatVersion: Int = 1
    var projects: [Project]
}

struct CloudVersionOption {
    let data: Data
    let modified: Date?
    let projects: [Project]
    let isCurrent: Bool
}

enum ProjectSyncResult {
    case synced([Project])
    case conflicts([ProjectConflict])
    case cloudVersions([CloudVersionOption])
    case waitingForServer
    case offline
    case failed(String)
}

/// All methods are called on a single serial queue. The local project list is
/// always saved separately before this engine is called, so offline edits survive.
final class ProjectSyncEngine {
    private let cloudURL: URL
    private let stateDirectory: URL
    private let baseURL: URL
    private let backupURL: URL
    private let fm: FileManager
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(cloudURL: URL, stateDirectory: URL, fileManager: FileManager = .default) {
        self.cloudURL = cloudURL
        self.stateDirectory = stateDirectory
        self.baseURL = stateDirectory.appendingPathComponent("sync-base.json")
        self.backupURL = stateDirectory.appendingPathComponent("backups", isDirectory: true)
        self.fm = fileManager
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func synchronize(local: [Project], cloudReady: Bool, creationAllowed: Bool,
                     choices: [UUID: ConflictChoice] = [:], expected: [ProjectConflict] = [],
                     protectedIDs: Set<UUID> = []) -> ProjectSyncResult {
        guard cloudReady else { return .offline }
        do { try fm.createDirectory(at: stateDirectory, withIntermediateDirectories: true) }
        catch { return .failed("Cannot create local sync directory: \(error.localizedDescription)") }

        let base: [Project]?
        if fm.fileExists(atPath: baseURL.path) {
            guard let data = try? Data(contentsOf: baseURL), let snapshot = decode(data) else {
                return .failed("The local sync baseline is unreadable. No cloud data was changed.")
            }
            base = snapshot.projects
        } else { base = nil }

        if fm.isUbiquitousItem(at: cloudURL) {
            let status = try? cloudURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]).ubiquitousItemDownloadingStatus
            if status != .current && status != .downloaded {
                try? fm.startDownloadingUbiquitousItem(at: cloudURL)
                return .offline
            }
        }
        let versionResult = readCloudVersions()
        if case let .failure(message) = versionResult { return .failed(message) }
        if case let .success(versions) = versionResult, versions.count > 1 { return .cloudVersions(versions) }

        guard fm.fileExists(atPath: cloudURL.path) else {
            // A missing file after a previous successful sync could be an iCloud
            // placeholder or a deleted file. Never silently recreate it.
            guard base == nil, creationAllowed, !local.isEmpty else { return .offline }
            guard let data = encode(local) else { return .failed("Cannot encode projects.") }
            do { try fm.createDirectory(at: cloudURL.deletingLastPathComponent(), withIntermediateDirectories: true) }
            catch { return .offline }
            var coordinationError: NSError?
            var created = false
            let coordinator = NSFileCoordinator(filePresenter: nil)
            coordinator.coordinate(writingItemAt: cloudURL, options: [], error: &coordinationError) { url in
                guard !self.fm.fileExists(atPath: url.path) else { return }
                do { try data.write(to: url, options: [.withoutOverwriting]); created = true } catch { }
            }
            guard coordinationError == nil, created else { return .offline }
            guard saveBase(data) else { return .failed("Projects were uploaded, but the local sync baseline could not be saved.") }
            return .synced(local)
        }

        guard let cloudData = coordinatedRead(), let remote = decode(cloudData) else {
            return .failed("iCloud projects are not available or are invalid. No data was overwritten.")
        }
        let preliminary = ProjectMerger.merge(base: base, local: local, cloud: remote.projects)
        if !preliminary.conflicts.isEmpty {
            guard expected.count == preliminary.conflicts.count,
                  preliminary.conflicts.allSatisfy({ current in
                      expected.contains { $0.id == current.id && equivalentConflict($0, current) } && choices[current.id] != nil
                  }) else { return .conflicts(preliminary.conflicts) }
        }
        let merged = ProjectMerger.merge(base: base, local: local, cloud: remote.projects, choices: choices)
        if !protectedIDs.isSubset(of: Set(merged.projects.map(\.id))) { return .waitingForServer }
        guard merged.conflicts.isEmpty, let newData = encode(merged.projects) else {
            return .failed("Cannot merge projects.")
        }
        if let localData = encode(local), localData != newData {
            do { try backup(localData, label: "before-merge-local") }
            catch { return .failed("Cannot back up local projects; no cloud data was changed.") }
        }
        // Re-read within the coordinated write to avoid replacing a newer update.
        var coordinationError: NSError?
        var changedWhileWriting = false
        var written = false
        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(writingItemAt: cloudURL, options: .forReplacing, error: &coordinationError) { url in
            guard let current = try? Data(contentsOf: url), current == cloudData else { changedWhileWriting = true; return }
            do {
                if current != newData {
                    try self.backup(current, label: "before-sync")
                    try newData.write(to: url, options: .atomic)
                }
                written = true
            } catch { }
        }
        if changedWhileWriting { return .failed("iCloud changed while syncing; retrying will preserve both versions.") }
        guard coordinationError == nil, written else { return .offline }
        guard saveBase(newData) else { return .failed("The cloud was updated, but the local sync baseline could not be saved.") }
        return .synced(merged.projects)
    }

    func resolveCloudVersion(selectedData: Data, expected: [CloudVersionOption]) -> Bool {
        guard case let .success(current) = readCloudVersions(), current.count == expected.count,
              current.allSatisfy({ v in expected.contains { $0.data == v.data && $0.isCurrent == v.isCurrent } }),
              current.contains(where: { $0.data == selectedData }), let existing = coordinatedRead() else { return false }
        do { for version in current { try backup(version.data, label: "icloud-conflict") } } catch { return false }
        var error: NSError?
        var written = false
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: cloudURL, options: .forReplacing, error: &error) { url in
            guard let data = try? Data(contentsOf: url), data == existing else { return }
            do { try selectedData.write(to: url, options: .atomic); written = true } catch { }
        }
        guard error == nil, written else { return false }
        // Versions remain on disk in our backups before marking conflicts resolved.
        for conflict in NSFileVersion.unresolvedConflictVersionsOfItem(at: cloudURL) ?? [] {
            guard let data = try? Data(contentsOf: conflict.url), expected.contains(where: { !$0.isCurrent && $0.data == data }) else { continue }
            conflict.isResolved = true
        }
        return true
    }

    private func equivalentConflict(_ lhs: ProjectConflict, _ rhs: ProjectConflict) -> Bool {
        func equal(_ a: Project?, _ b: Project?) -> Bool {
            switch (a, b) { case (nil, nil): return true; case let (a?, b?):
                return a.id == b.id && a.name == b.name && a.path == b.path && a.repoURL == b.repoURL && a.devCommand == b.devCommand && a.localhostURL == b.localhostURL
            default: return false }
        }
        return equal(lhs.local, rhs.local) && equal(lhs.cloud, rhs.cloud)
    }

    private enum VersionRead { case success([CloudVersionOption]), failure(String) }
    private func readCloudVersions() -> VersionRead {
        let versions = NSFileVersion.unresolvedConflictVersionsOfItem(at: cloudURL) ?? []
        guard !versions.isEmpty else { return .success([]) }
        guard let currentData = coordinatedRead(), let current = decode(currentData) else {
            return .failure("The current iCloud version could not be read; conflicts were not changed.")
        }
        var result = [CloudVersionOption(data: currentData, modified: NSFileVersion.currentVersionOfItem(at: cloudURL)?.modificationDate, projects: current.projects, isCurrent: true)]
        for version in versions {
            guard let data = try? Data(contentsOf: version.url), let snapshot = decode(data) else {
                return .failure("An iCloud conflict version could not be read; conflicts were not changed.")
            }
            result.append(CloudVersionOption(data: data, modified: version.modificationDate, projects: snapshot.projects, isCurrent: false))
        }
        return .success(result)
    }

    private func coordinatedRead() -> Data? {
        if fm.isUbiquitousItem(at: cloudURL) { try? fm.startDownloadingUbiquitousItem(at: cloudURL) }
        var error: NSError?
        var data: Data?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: cloudURL, options: [], error: &error) { url in data = try? Data(contentsOf: url) }
        return error == nil ? data : nil
    }
    private func decode(_ data: Data) -> ProjectSnapshot? {
        guard let value = try? decoder.decode(ProjectSnapshot.self, from: data), value.formatVersion == 1,
              Set(value.projects.map(\.id)).count == value.projects.count else { return nil }
        return value
    }
    private func encode(_ projects: [Project]) -> Data? {
        let stable = projects.map { project in
            var value = project
            value.lastUsedAt = .distantPast
            return value
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        return try? encoder.encode(ProjectSnapshot(projects: stable))
    }
    private func saveBase(_ data: Data) -> Bool {
        do { try data.write(to: baseURL, options: .atomic); return true } catch { return false }
    }
    private func backup(_ data: Data, label: String) throws {
        try fm.createDirectory(at: backupURL, withIntermediateDirectories: true)
        try data.write(to: backupURL.appendingPathComponent("\(label)-\(UUID().uuidString).json"), options: .atomic)
    }
}
