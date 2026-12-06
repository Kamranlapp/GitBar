import Foundation

struct Project: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var path: String
    var repoURL: String?
    var devCommand: String
    var localhostURL: String
    var lastUsedAt: Date
}

/// The project selection and last-used time are local UI state, not conflicts.
private func sameProject(_ lhs: Project?, _ rhs: Project?) -> Bool {
    switch (lhs, rhs) {
    case (nil, nil): return true
    case let (a?, b?):
        return a.name == b.name && a.path == b.path && (a.repoURL ?? "") == (b.repoURL ?? "") && a.devCommand == b.devCommand && a.localhostURL == b.localhostURL
    default: return false
    }
}

private func normalizedPath(_ path: String) -> String {
    URL(fileURLWithPath: NSString(string: path).expandingTildeInPath).standardizedFileURL.path
}

private func normalizedRepo(_ value: String?) -> String? {
    guard var result = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !result.isEmpty else { return nil }
    while result.hasSuffix("/") { result.removeLast() }
    if result.hasSuffix(".git") { result.removeLast(4) }
    return result
}

enum ConflictChoice { case local, cloud }
struct ProjectConflict {
    let id: UUID
    let local: Project?
    let cloud: Project?
}
struct ProjectMergeResult {
    let projects: [Project]
    let conflicts: [ProjectConflict]
}

enum ProjectMerger {
    /// Existing cloud IDs are canonical. Only match a newly seen local record if
    /// exactly one cloud record has the same path or the same name and Git URL.
    static func reconcileIDs(local: [Project], cloud: [Project]) -> [Project] {
        var used = Set<UUID>()
        return local.map { original in
            var project = original
            if cloud.contains(where: { $0.id == original.id }) { used.insert(original.id); return project }
            let matches = cloud.filter { other in
                guard !used.contains(other.id) else { return false }
                if normalizedPath(other.path) == normalizedPath(original.path) { return true }
                guard let repo = normalizedRepo(original.repoURL), repo == normalizedRepo(other.repoURL) else { return false }
                return other.name.caseInsensitiveCompare(original.name) == .orderedSame
            }
            if matches.count == 1 { project.id = matches[0].id; used.insert(project.id) }
            return project
        }
    }

    static func merge(base: [Project]?, local: [Project], cloud: [Project], choices: [UUID: ConflictChoice] = [:]) -> ProjectMergeResult {
        let local = base == nil ? reconcileIDs(local: local, cloud: cloud) : local
        let baseByID = Dictionary(base?.map { ($0.id, $0) } ?? [], uniquingKeysWith: { first, _ in first })
        let localByID = Dictionary(local.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let cloudByID = Dictionary(cloud.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let allIDs = Set(baseByID.keys).union(localByID.keys).union(cloudByID.keys)
        var result: [Project] = []
        var conflicts: [ProjectConflict] = []
        for id in allIDs.sorted(by: { $0.uuidString < $1.uuidString }) {
            let old = baseByID[id], here = localByID[id], remote = cloudByID[id]
            let selected: Project?
            if sameProject(here, remote) { selected = here ?? remote }
            else if base != nil && sameProject(here, old) { selected = remote }
            else if base != nil && sameProject(remote, old) { selected = here }
            else if base == nil && (here == nil || remote == nil) { selected = here ?? remote }
            else if let choice = choices[id] { selected = choice == .local ? here : remote }
            else { conflicts.append(ProjectConflict(id: id, local: here, cloud: remote)); selected = here }
            if var selected {
                if let localProject = here { selected.lastUsedAt = localProject.lastUsedAt }
                result.append(selected)
            }
        }
        return ProjectMergeResult(projects: result, conflicts: conflicts)
    }
}
