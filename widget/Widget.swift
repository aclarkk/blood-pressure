// The Notification Center and desktop widget. WidgetKit only accepts SwiftUI, so this can't be
// Blood. It decides nothing: it shows the session the app shared, and its buttons are links that
// the app handles (see `Command.from_url` in src/logic.blood).
import SwiftUI
import WidgetKit

enum Session {
    case off, forever, until(Date)

    // Written by `share` in src/app.blood.
    static func current() -> Session {
        let app = "app.bloodpressure" as CFString
        CFPreferencesAppSynchronize(app)
        let shared = CFPreferencesCopyAppValue("session" as CFString, app) as? Int ?? 0
        if shared == -1 { return .forever }
        let end = Date(timeIntervalSinceReferenceDate: TimeInterval(shared))
        return end > .now ? .until(end) : .off
    }

    var isOn: Bool { if case .off = self { false } else { true } }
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
        if case .until(let end) = session { entries.append(Entry(date: end, session: .off)) }
        completion(Timeline(entries: entries, policy: .never))
    }
}

func link(_ command: String) -> URL { URL(string: "bloodpressure://\(command)")! }

struct Status: View {
    let session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Drop()
                .fill(session.isOn ? Brand.red : Brand.quiet)
                .frame(width: 27, height: 38)
                .accessibilityHidden(true)
                .widgetAccentable()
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
        case .until(let end): "until \(end.formatted(date: .omitted, time: .shortened))"
        }
    }
}

struct Choice: View {
    let title: String
    let command: String
    let label: String
    var size: CGFloat = 14
    var color = Brand.red

    var body: some View {
        Link(destination: link(command)) {
            Label(text: title, size: size).fill(color)
        }
        .accessibilityLabel(label)
    }
}

struct Choices: View {
    let session: Session

    var body: some View {
        Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            GridRow {
                Choice(title: "15M", command: "15m", label: "15 minutes")
                Choice(title: "30M", command: "30m", label: "30 minutes")
            }
            GridRow {
                Choice(title: "1H", command: "1h", label: "1 hour")
                Choice(title: "∞", command: "on", label: "Indefinitely", size: 28)
            }
            GridRow {
                Choice(title: "TURN OFF", command: "off", label: "Turn off", color: session.isOn ? Brand.ink : Brand.slab)
                    .gridCellColumns(2)
            }
        }
    }
}

struct PressureView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        HStack(spacing: 12) {
            Status(session: entry.session)
            if family == .systemMedium { Choices(session: entry.session) }
        }
        .widgetURL(link("toggle"))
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
    }
}
