// WidgetCenter has no Objective-C interface, so Blood asks for a redraw through this class.
import WidgetKit

@objc(PressureWidget)
final class PressureWidget: NSObject {
    @objc static func reload() { WidgetCenter.shared.reloadAllTimelines() }
}
