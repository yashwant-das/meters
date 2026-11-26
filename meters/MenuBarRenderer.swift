import AppKit
import CoreText

@MainActor
enum MenuBarRenderer {
    static let symbolHeight: CGFloat = 16

    static func title(cpu: Double?, ram: Double?, gpu: Double?, style: MenuBarStyle, usageColors: Bool = true, omlxSpeed: String? = nil, omlxHistory: [Double?] = []) -> NSAttributedString {
        let systemFont = NSFont.menuBarFont(ofSize: 0)
        let digitDescriptor = systemFont.fontDescriptor.addingAttributes([
            .featureSettings: [[
                NSFontDescriptor.FeatureKey.typeIdentifier: kNumberSpacingType,
                NSFontDescriptor.FeatureKey.selectorIdentifier: kMonospacedNumbersSelector
            ]]
        ])
        let digitFont = NSFont(descriptor: digitDescriptor, size: systemFont.pointSize) ?? systemFont
        let label: [NSAttributedString.Key: Any] = [
            .font: systemFont,
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        let result = NSMutableAttributedString()
        for (name, symbol, value) in [("CPU", "cpu", cpu), ("GPU", "display", gpu), ("RAM", "memorychip", ram)] {
            if result.length > 0 { result.append(NSAttributedString(string: "   ", attributes: label)) }
            if style == .symbols, let image = symbolImage(symbol) {
                let width = symbolHeight * image.size.width / image.size.height
                let baseline = (systemFont.capHeight - symbolHeight) / 2
                result.append(attachment(image, width: width, height: symbolHeight, baseline: baseline))
                result.append(NSAttributedString(string: " ", attributes: label))
            } else {
                result.append(NSAttributedString(string: name + " ", attributes: label))
            }
            if style == .meters {
                result.append(attachment(meterImage(value, usageColors: usageColors), width: 4, height: 12))
                result.append(NSAttributedString(string: " ", attributes: label))
            }
            // Figure spaces/dashes occupy digit widths without changing the system typeface.
            let reading = MenuBarPresentation.percent(value).replacingOccurrences(of: "--", with: "\u{2012}\u{2012}")
            result.append(NSAttributedString(string: reading, attributes: [
                .font: digitFont,
                .kern: 0,
                .ligature: 0,
                .foregroundColor: color(value, usageColors: usageColors)
            ]))
        }
        if let speed = omlxSpeed, !speed.isEmpty {
            result.append(NSAttributedString(string: "   ", attributes: label))
            if style == .symbols, let image = symbolImage("square.stack.3d.up", description: "oMLX generation speed") {
                let width = symbolHeight * image.size.width / image.size.height
                result.append(attachment(image, width: width, height: symbolHeight, baseline: (systemFont.capHeight - symbolHeight) / 2))
                result.append(NSAttributedString(string: " ", attributes: label))
            } else {
                result.append(NSAttributedString(string: "oMLX ", attributes: label))
            }
            if style == .meters {
                result.append(attachment(speedMeterImage(omlxHistory), width: 4, height: 12))
                result.append(NSAttributedString(string: " ", attributes: label))
            }
            result.append(NSAttributedString(string: speed, attributes: [.font: digitFont, .foregroundColor: NSColor.labelColor]))
            result.append(NSAttributedString(string: " tok/s", attributes: label))
        }
        return result
    }

    private static func color(_ value: Double?, usageColors: Bool) -> NSColor {
        guard usageColors else { return .labelColor }
        switch MenuBarPresentation.level(value) {
        case .normal: return .labelColor
        case .elevated: return .systemOrange
        case .high: return .systemRed
        }
    }

    private static func symbolImage(_ name: String, description: String? = nil) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: symbolHeight, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.labelColor]))
        return NSImage(systemSymbolName: name, accessibilityDescription: description ?? name)?.withSymbolConfiguration(configuration)
    }

    private static func attachment(_ image: NSImage, width: CGFloat, height: CGFloat, baseline: CGFloat = -2) -> NSAttributedString {
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = NSRect(x: 0, y: baseline, width: width, height: height)
        return NSAttributedString(attachment: attachment)
    }

    /// Throughput has no percentage ceiling: compare the current sample with its
    /// recent measured peak. Missing samples never become fabricated zero throughput.
    private static func speedMeterImage(_ history: [Double?]) -> NSImage {
        let samples = history.suffix(30).map { value -> Double? in
            guard let value, value.isFinite, value >= 0 else { return nil }
            return value
        }
        let peak = samples.compactMap { $0 }.max() ?? 0
        let current = samples.last ?? nil
        let percent = current.map { peak > 0 ? ($0 / peak) * 100 : 0 }
        // High throughput is not resource pressure; keep this meter neutral.
        return meterImage(percent, usageColors: false)
    }

    private static func meterImage(_ value: Double?, usageColors: Bool) -> NSImage {
        let fraction = MenuBarPresentation.fraction(value)
        let image = NSImage(size: NSSize(width: 4, height: 12), flipped: false) { rect in
            NSColor.labelColor.withAlphaComponent(0.14).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
            if let fraction, fraction > 0 {
                color(value, usageColors: usageColors).setFill()
                NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: 4, height: max(1, 12 * fraction)),
                             xRadius: 1, yRadius: 1).fill()
            }
            return true
        }
        return image
    }
}
