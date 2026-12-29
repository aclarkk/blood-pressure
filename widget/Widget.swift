// The Notification Center and desktop widget. WidgetKit only accepts SwiftUI, so this can't be
// Blood. It decides nothing: it shows the session the app shared, and its buttons pass links to the
// app (see Press.swift here and `Command.from_url` in src/logic.blood).
import AppIntents
import AppKit
import SwiftUI
import WidgetKit

enum Session: Equatable {
    /// `job` lasts until the processes that asked for it exit; see src/jobs.blood.
    case off, forever, job, until(Date, minutes: Int)

    // Written by `share` in src/app.blood.
    static func current() -> Session {
        let id = "app.bloodpressure"
        // An app that crashed or was forced to quit leaves its last session behind, but macOS has
        // already let the Mac sleep.
        if NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty { return .off }
        let app = id as CFString
        CFPreferencesAppSynchronize(app)
        let shared = CFPreferencesCopyAppValue("session" as CFString, app) as? Int ?? 0
        if shared == -1 { return .forever }
        if shared == -2 { return .job }
        let end = Date(timeIntervalSinceReferenceDate: TimeInterval(shared))
        let minutes = CFPreferencesCopyAppValue("minutes" as CFString, app) as? Int ?? 0
        return end > .now ? .until(end, minutes: minutes) : .off
    }

    var isOn: Bool { if case .off = self { false } else { true } }
    var isForever: Bool { if case .forever = self { true } else { false } }
    func isTimed(_ length: Int) -> Bool { if case .until(_, length) = self { true } else { false } }
}

struct Entry: TimelineEntry {
    let date: Date
    let session: Session
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, session: .off) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: .now, session: .current()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let session = Session.current()
        var entries = [Entry(date: .now, session: session)]
        if case .until(let end, _) = session { entries.append(Entry(date: end, session: .off)) }
        // The app asks for a redraw at every change, except when it dies. While it should be awake, look
        // again now and then; more often than this and macOS starts rationing.
        completion(Timeline(entries: entries, policy: session.isOn ? .after(.now + 30 * 60) : .never))
    }
}

struct Status: View {
    let session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Mark(isOn: session.isOn)
                .frame(height: 46)
            Spacer(minLength: 0)
            Lettering(text: session.isOn ? "AWAKE" : "OFF", face: .display, size: 40, tear: 0.35)
                .foregroundStyle(session.isOn ? Brand.red : Brand.quiet)
                .widgetAccentable()
            Lettering(text: detail, face: .text, size: 11)
                .foregroundStyle(Brand.ink)
                // Descenders come and go with the wording; the headline shouldn't move with them.
                .frame(height: 12, alignment: .top)
                .padding(.top, 9)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var detail: String {
        switch session {
        case .off: "click to stay up"
        case .forever: "until you stop it"
        case .job: "until a job is done"
        case .until(let end, _): "until \(end.formatted(date: .omitted, time: .shortened))"
        }
    }
}

struct Choice: View {
    let title: String
    let command: String
    let label: String
    var size: CGFloat = 14
    /// The running session came from this button, so it's lit and a click ends the session.
    var picked = false

    var body: some View {
        Button(intent: Press(picked ? "off" : command)) {
            if picked {
                Label(text: title, size: size).fill(Brand.red).widgetAccentable()
            } else {
                Label().fill(Brand.slab)
                    .overlay { Lettering(text: title, face: .label, size: size).foregroundStyle(Brand.ink) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
}

struct Choices: View {
    let session: Session

    var body: some View {
        Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            GridRow {
                Choice(title: "15M", command: "15m", label: "15 minutes", picked: session.isTimed(15))
                Choice(title: "30M", command: "30m", label: "30 minutes", picked: session.isTimed(30))
            }
            GridRow {
                Choice(title: "1H", command: "1h", label: "1 hour", picked: session.isTimed(60))
                Choice(title: "∞", command: "on", label: "Indefinitely", size: 28, picked: session.isForever)
            }
            GridRow {
                Choice(title: "TURN OFF", command: "off", label: "Turn off")
                    .opacity(session.isOn ? 1 : 0.4)
                    .gridCellColumns(2)
            }
        }
    }
}

struct PressureView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var margins
    let entry: Entry

    var body: some View {
        HStack(spacing: 0) {
            // The margins are part of the button: a click outside one opens the app and closes the panel.
            Button(intent: Press("toggle")) {
                Status(session: entry.session)
                    .padding(.init(top: margins.top, leading: margins.leading, bottom: margins.bottom, trailing: 12))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if family == .systemMedium {
                Choices(session: entry.session)
                    .padding(.init(top: margins.top, leading: 0, bottom: margins.bottom, trailing: margins.trailing))
                    .frame(maxWidth: .infinity)
            }
        }
        .containerBackground(Brand.ground, for: .widget)
    }
}

@main
struct PressureWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BloodPressure", provider: Provider()) { PressureView(entry: $0) }
            .configurationDisplayName("Blood Pressure")
            .description("Keep this Mac awake.")
            .supportedFamilies([.systemSmall, .systemMedium])
            .contentMarginsDisabled()
    }
}
