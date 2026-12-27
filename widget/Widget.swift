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
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: session.isOn ? "drop.fill" : "drop")
                .font(.title)
                .foregroundStyle(session.isOn ? .red : .secondary)
                .widgetAccentable()
            Spacer(minLength: 0)
            Text(session.isOn ? "Awake" : "Can sleep").font(.headline)
            Group {
                switch session {
                case .off: Text("Click to keep awake")
                case .forever: Text("Until you turn it off")
                case .until(let end): Text("Until \(end, style: .time)")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct Choice: View {
    let title: String
    let command: String

    var body: some View {
        Link(destination: link(command)) {
            Text(title)
                .font(.callout.weight(.medium))
                .foregroundStyle(Color.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        }
    }
}

struct PressureView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        HStack(spacing: 12) {
            Status(session: entry.session)
            if family == .systemMedium {
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    GridRow { Choice(title: "30m", command: "30m"); Choice(title: "1h", command: "1h") }
                    GridRow { Choice(title: "2h", command: "2h"); Choice(title: "4h", command: "4h") }
                    GridRow { Choice(title: "On", command: "on"); Choice(title: "Off", command: "off") }
                }
            }
        }
        .widgetURL(link("toggle"))
        .containerBackground(.background, for: .widget)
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
