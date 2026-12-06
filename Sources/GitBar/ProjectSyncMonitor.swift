import Foundation

extension Notification.Name {
    static let gitBarProjectsChanged = Notification.Name("GitBarProjectsChanged")
}

/// The initial metadata query prevents an empty or not-yet-downloaded iCloud
/// folder from being mistaken for a new account during migration.
final class ProjectSyncMonitor: NSObject, NSFilePresenter {
    let cloudURL: URL
    private let cloudRoot: URL
    private let onChange: () -> Void
    private let forceLocalTestMode: Bool
    private let query = NSMetadataQuery()
    private var scanFinished = false
    private var matchingCloudItem = false
    private var timer: Timer?

    var presentedItemURL: URL? { cloudURL }
    let presentedItemOperationQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "local.gitbar.icloud-presenter"
        queue.maxConcurrentOperationCount = 1
        return queue
    }()

    init(onChange: @escaping () -> Void) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        cloudRoot = home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
        cloudURL = cloudRoot.appendingPathComponent("K/GitBar/projects.json")
        forceLocalTestMode = false
        self.onChange = onChange
        super.init()
    }

    #if DEBUG
    init(testRoot: URL, onChange: @escaping () -> Void) {
        cloudRoot = testRoot
        cloudURL = testRoot.appendingPathComponent("cloud/projects.json")
        forceLocalTestMode = true
        self.onChange = onChange
        super.init()
    }
    #endif

    func start() {
        NSFileCoordinator.addFilePresenter(self)
        if forceLocalTestMode {
            scanFinished = true
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.onChange() }
            return
        }
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, "projects.json")
        query.operationQueue = .main
        NotificationCenter.default.addObserver(self, selector: #selector(queryFinished), name: .NSMetadataQueryDidFinishGathering, object: query)
        NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidUpdate, object: query)
        _ = query.start()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.onChange() }
    }

    deinit {
        timer?.invalidate()
        query.stop()
        NotificationCenter.default.removeObserver(self)
        NSFileCoordinator.removeFilePresenter(self)
    }

    var cloudReady: Bool {
        if forceLocalTestMode { return true }
        return FileManager.default.ubiquityIdentityToken != nil && FileManager.default.fileExists(atPath: cloudRoot.path)
    }
    var creationAllowed: Bool { scanFinished && !matchingCloudItem }

    @objc private func queryFinished() { scanFinished = true; refreshQuery() }
    @objc private func queryUpdated() { refreshQuery() }
    private func refreshQuery() {
        query.disableUpdates()
        let matches = query.results.compactMap { ($0 as? NSMetadataItem)?.value(forAttribute: NSMetadataItemURLKey) as? URL }
            .filter { $0.standardizedFileURL == cloudURL.standardizedFileURL }
        matchingCloudItem = !matches.isEmpty
        query.enableUpdates()
        for url in matches { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
        onChange()
    }
    func presentedItemDidChange() { DispatchQueue.main.async { [weak self] in self?.onChange() } }
    func presentedItemDidGain(_ version: NSFileVersion) { DispatchQueue.main.async { [weak self] in self?.onChange() } }
}
