import Foundation

@main struct ProjectSyncEngineTests {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("gitbar-sync-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let cloud = root.appendingPathComponent("cloud/projects.json")
        let a = ProjectSyncEngine(cloudURL: cloud, stateDirectory: root.appendingPathComponent("a"))
        let b = ProjectSyncEngine(cloudURL: cloud, stateDirectory: root.appendingPathComponent("b"))
        func expect(_ value: @autoclosure () -> Bool, _ message: String) { if !value() { fatalError(message) } }
        func synced(_ result: ProjectSyncResult) -> [Project] {
            guard case let .synced(projects) = result else { fatalError("Expected synced, got \(result)") }
            return projects
        }
        let first = Project(id: UUID(), name: "One", path: "/tmp/one", repoURL: "", devCommand: "npm run dev", localhostURL: "http://localhost:3000", lastUsedAt: Date())
        if case .offline = a.synchronize(local: [first], cloudReady: false, creationAllowed: true) {} else { fatalError("offline must not upload") }
        expect(!FileManager.default.fileExists(atPath: cloud.path), "offline did not create file")
        if case .offline = a.synchronize(local: [first], cloudReady: true, creationAllowed: false) {} else { fatalError("must wait for metadata") }
        expect(!FileManager.default.fileExists(atPath: cloud.path), "metadata gate")
        _ = synced(a.synchronize(local: [first], cloudReady: true, creationAllowed: true))
        let onB = synced(b.synchronize(local: [], cloudReady: true, creationAllowed: true))
        expect(onB.count == 1 && onB[0].id == first.id, "empty second device imports")
        var editedA = first; editedA.devCommand = "npm start"
        _ = synced(a.synchronize(local: [editedA], cloudReady: true, creationAllowed: true))
        var editedB = onB[0]; editedB.localhostURL = "http://localhost:4000"
        let before = try Data(contentsOf: cloud)
        guard case let .conflicts(conflicts) = b.synchronize(local: [editedB], cloudReady: true, creationAllowed: true) else { fatalError("expected conflict") }
        expect(conflicts.count == 1, "concurrent edit detected")
        let unchanged = try Data(contentsOf: cloud)
        expect(unchanged == before, "unresolved conflict never overwrites cloud")
        var changedAgain = editedA; changedAgain.devCommand = "npm run changed-again"
        _ = synced(a.synchronize(local: [changedAgain], cloudReady: true, creationAllowed: true))
        let changedCloud = try Data(contentsOf: cloud)
        guard case let .conflicts(updatedConflicts) = b.synchronize(local: [editedB], cloudReady: true, creationAllowed: true, choices: [first.id: .local], expected: conflicts) else { fatalError("stale decision must be rejected") }
        let afterStaleDecision = try Data(contentsOf: cloud)
        expect(afterStaleDecision == changedCloud && updatedConflicts.count == 1, "stale decision never overwrites a newer cloud version")
        let resolved = synced(b.synchronize(local: [editedB], cloudReady: true, creationAllowed: true, choices: [first.id: .local], expected: updatedConflicts))
        expect(resolved[0].localhostURL == "http://localhost:4000", "selected local version used")
        let pulled = synced(a.synchronize(local: [changedAgain], cloudReady: true, creationAllowed: true))
        expect(pulled[0].localhostURL == "http://localhost:4000", "resolved choice reaches other device")
        _ = synced(a.synchronize(local: [], cloudReady: true, creationAllowed: true))
        if case .waitingForServer = b.synchronize(local: resolved, cloudReady: true, creationAllowed: true, protectedIDs: [first.id]) {} else { fatalError("running server must block project deletion") }
        expect(synced(b.synchronize(local: resolved, cloudReady: true, creationAllowed: true)).isEmpty, "deletion reaches second device")
        try Data("bad".utf8).write(to: cloud)
        if case .failed = b.synchronize(local: [], cloudReady: true, creationAllowed: true) {} else { fatalError("corrupt cloud must fail") }
        let corrupt = try String(contentsOf: cloud, encoding: .utf8)
        expect(corrupt == "bad", "corrupt file is not overwritten")
        print("Project sync engine tests passed")
    }
}
