import AppIntents
import SwiftUI
import WidgetKit
import AppKit

struct OpenGitBarIntent: AppIntent {
    static let title: LocalizedStringResource = "Open GitBar"

    func perform() async throws -> some IntentResult {
        let application = URL(fileURLWithPath: "/Applications/GitBar.app")
        _ = try await NSWorkspace.shared.openApplication(at: application, configuration: NSWorkspace.OpenConfiguration())
        return .result()
    }
}

@main
struct GitBarControls: WidgetBundle {
    var body: some Widget { OpenGitBarControl() }
}

struct OpenGitBarControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "local.gitbar.open") {
            ControlWidgetButton(action: OpenGitBarIntent()) {
                Label("Open GitBar", systemImage: "chevron.left.forwardslash.chevron.right")
            }
        }
        .displayName("GitBar")
        .description("Open the GitBar menu.")
    }
}
