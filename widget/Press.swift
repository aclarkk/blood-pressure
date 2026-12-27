// What a click on the widget does. A plain link would close Notification Center, so this runs in
// the widget's own process and passes the link to the app in the background.
//
// macOS finds this type through widget/Metadata.appintents. After changing its name, title or
// parameters, run widget/metadata.sh, which needs the full Xcode.
import AppIntents
import AppKit

struct Press: AppIntent {
    static let title: LocalizedStringResource = "Change Session"
    static let isDiscoverable = false

    @Parameter(title: "Command") var command: String

    init() {}
    init(_ command: String) { self.command = command }

    func perform() async throws -> some IntentResult {
        guard let url = URL(string: "bloodpressure://\(command)") else { return .result() }
        let before = Session.current()
        let quietly = NSWorkspace.OpenConfiguration()
        quietly.activates = false
        quietly.addsToRecentItems = false
        _ = try await NSWorkspace.shared.open(url, configuration: quietly)
        // macOS redraws the widget as soon as this returns, so give the app up to two seconds to act.
        for _ in 0..<40 where Session.current() == before {
            try await Task.sleep(for: .milliseconds(50))
        }
        return .result()
    }
}
