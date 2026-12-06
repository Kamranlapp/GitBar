import Foundation

@main struct ProjectMergeTests {
    static func main() {
        func expect(_ value: @autoclosure () -> Bool, _ message: String) {
            if !value() { fatalError(message) }
        }
        func project(_ name: String, _ path: String, id: UUID = UUID()) -> Project {
            Project(id: id, name: name, path: path, repoURL: "https://github.com/me/\(name)", devCommand: "npm run dev", localhostURL: "http://localhost:3000", lastUsedAt: Date())
        }
        let original = project("one", "/tmp/one")
        var same = original; same.id = UUID(); same.lastUsedAt = .distantPast
        let initial = ProjectMerger.merge(base: nil, local: [same], cloud: [original])
        expect(initial.conflicts.isEmpty && initial.projects.count == 1 && initial.projects[0].id == original.id, "initial identical records merge")
        var local = original; local.devCommand = "npm start"
        var cloud = original; cloud.localhostURL = "http://localhost:4321"
        let divergent = ProjectMerger.merge(base: [original], local: [local], cloud: [cloud])
        expect(divergent.conflicts.count == 1, "concurrent modifications conflict")
        let picked = ProjectMerger.merge(base: [original], local: [local], cloud: [cloud], choices: [original.id: .cloud])
        expect(picked.conflicts.isEmpty && picked.projects.first?.localhostURL == cloud.localhostURL, "explicit cloud resolution")
        expect(ProjectMerger.merge(base: [original], local: [], cloud: [original]).projects.isEmpty, "local deletion propagates")
        expect(ProjectMerger.merge(base: [original], local: [], cloud: [cloud]).conflicts.count == 1, "delete versus edit conflicts")
        let extra = project("two", "/tmp/two")
        let offlineMerge = ProjectMerger.merge(base: [original], local: [original, extra], cloud: [cloud])
        expect(offlineMerge.projects.count == 2 && offlineMerge.conflicts.isEmpty, "independent offline changes merge")
        print("Project merge tests passed")
    }
}
