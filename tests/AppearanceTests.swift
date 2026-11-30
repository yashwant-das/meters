import AppKit

@main
struct AppearanceTests {
    @MainActor
    static func main() {
        let suite = "MetersAppearanceTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        Prefs.migrate(in: defaults)
        assert(defaults.bool(forKey: Prefs.usageColorsKey), "New and existing users keep usage colors by default")
        defaults.set(false, forKey: Prefs.usageColorsKey)
        Prefs.migrate(in: defaults)
        assert(!defaults.bool(forKey: Prefs.usageColorsKey), "Migration must preserve an explicit opt-out")
        assert(defaults.string(forKey: Prefs.popoverLayoutKey) == PopoverLayout.grouped.rawValue)
        assert(defaults.string(forKey: Prefs.menuBarStyleKey) == MenuBarStyle.text.rawValue)
        defaults.removePersistentDomain(forName: suite)
        defaults.set(true, forKey: Prefs.iconLabelsKey)
        Prefs.migrate(in: defaults)
        assert(defaults.string(forKey: Prefs.menuBarStyleKey) == MenuBarStyle.symbols.rawValue)

        // Explicit choices survive migration and do not change one another.
        for layout in PopoverLayout.allCases {
            for style in MenuBarStyle.allCases {
                defaults.set(layout.rawValue, forKey: Prefs.popoverLayoutKey)
                defaults.set(style.rawValue, forKey: Prefs.menuBarStyleKey)
                Prefs.migrate(in: defaults)
                assert(defaults.string(forKey: Prefs.popoverLayoutKey) == layout.rawValue)
                assert(defaults.string(forKey: Prefs.menuBarStyleKey) == style.rawValue)
            }
        }
        defaults.set("obsolete", forKey: Prefs.popoverLayoutKey)
        defaults.set("obsolete", forKey: Prefs.menuBarStyleKey)
        Prefs.migrate(in: defaults)
        assert(defaults.string(forKey: Prefs.popoverLayoutKey) == PopoverLayout.grouped.rawValue)
        assert(defaults.string(forKey: Prefs.menuBarStyleKey) == MenuBarStyle.text.rawValue)

        assert(MenuBarPresentation.percent(nil).contains("--%"))
        assert(MenuBarPresentation.percent(.nan).contains("--%"))
        assert(MenuBarPresentation.percent(.infinity).contains("--%"))
        assert(MenuBarPresentation.percent(-10).contains("0%"))
        assert(MenuBarPresentation.percent(130) == "100%")
        assert(MenuBarPresentation.fraction(nil) == nil)
        assert(MenuBarPresentation.fraction(.nan) == nil)
        assert(MenuBarPresentation.fraction(-10) == 0)
        assert(MenuBarPresentation.fraction(130) == 1)
        assert(MenuBarPresentation.level(59.9) == .normal)
        assert(MenuBarPresentation.level(60) == .elevated)
        assert(MenuBarPresentation.level(80) == .high)
        assert(MenuBarPresentation.level(nil) == .normal)
        let withModelSpeed = MenuBarRenderer.title(cpu: 10, ram: 39, gpu: 4, style: .text, omlxSpeed: "42.5")
        assert(withModelSpeed.string.contains("oMLX 42.5 tok/s"), "Speed coverage must be explicitly labeled oMLX")

        for style in [MenuBarStyle.symbols, .meters] {
            let speedTitle = MenuBarRenderer.title(cpu: 10, ram: 39, gpu: 4, style: style, omlxSpeed: "42.5")
            var attachments = 0
            speedTitle.enumerateAttribute(.attachment, in: NSRange(location: 0, length: speedTitle.length)) { value, _, _ in
                if value is NSTextAttachment { attachments += 1 }
            }
            assert(attachments == 4, "Model speed must follow the selected symbol/micro-meter style")
            assert(speedTitle.string.contains("42.5 tok/s"))
            assert(speedTitle.string.contains("oMLX") == (style == .meters))
        }

        let modelMeters = MenuBarRenderer.title(cpu: 10, ram: 39, gpu: 4, style: .meters,
                                                 omlxSpeed: "42.5", omlxHistory: [20, 60, 42.5])
        var modelMeter: NSTextAttachment?
        modelMeters.enumerateAttribute(.attachment, in: NSRange(location: 0, length: modelMeters.length)) { value, _, _ in
            if let value = value as? NSTextAttachment { modelMeter = value }
        }
        assert(modelMeter?.bounds.width == 4 && modelMeter?.bounds.height == 12,
               "oMLX must use the same vertical micro-meter dimensions as the system readings")

        // Disabling usage colors must affect the real rendered readings, including warnings.
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
                for style in MenuBarStyle.allCases {
                    for value: Double? in [nil, 59, 60, 80, 100] {
                        let colored = MenuBarRenderer.title(cpu: value, ram: value, gpu: value, style: style)
                        let neutral = MenuBarRenderer.title(cpu: value, ram: value, gpu: value, style: style, usageColors: false)
                        assert(colored.string == neutral.string)
                        assert(abs(colored.size().width - neutral.size().width) < 0.5)
                        for (title, enabled) in [(colored, true), (neutral, false)] {
                            let reading = (title.string as NSString).range(of: "%")
                            let actual = title.attribute(.foregroundColor, at: reading.location, effectiveRange: nil) as! NSColor
                            let expected: NSColor = !enabled || (value ?? 0) < 60 ? .labelColor : ((value ?? 0) < 80 ? .systemOrange : .systemRed)
                            assert(actual == expected, "Wrong reading color for \(style), \(String(describing: value)), usageColors=\(enabled)")
                            if style == .meters, let value, value >= 60 {
                                var meter: NSImage?
                                title.enumerateAttribute(.attachment, in: NSRange(location: 0, length: title.length)) { attachment, _, stop in
                                    if let image = (attachment as? NSTextAttachment)?.image {
                                        meter = image
                                        stop.pointee = true
                                    }
                                }
                                let cg = meter!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
                                let pixel = NSBitmapImageRep(cgImage: cg).colorAt(x: cg.width / 2, y: cg.height * 3 / 4)!.usingColorSpace(.deviceRGB)!
                                // Render the reference swatch through the same AppKit color space.
                                let swatch = NSImage(size: NSSize(width: 4, height: 12), flipped: false) { rect in
                                    expected.setFill()
                                    rect.fill()
                                    return true
                                }
                                let reference = swatch.cgImage(forProposedRect: nil, context: nil, hints: nil)!
                                let expectedRGB = NSBitmapImageRep(cgImage: reference).colorAt(x: reference.width / 2, y: reference.height * 3 / 4)!.usingColorSpace(.deviceRGB)!
                                assert(abs(pixel.redComponent - expectedRGB.redComponent) < 0.05 &&
                                       abs(pixel.greenComponent - expectedRGB.greenComponent) < 0.05 &&
                                       abs(pixel.blueComponent - expectedRGB.blueComponent) < 0.05,
                                       "Micro-meter fills must follow the same color preference as percentages")
                            }
                        }
                    }
                }
            }
        }

        for style in MenuBarStyle.allCases {
            let title = MenuBarRenderer.title(cpu: 10, ram: 39, gpu: 4, style: style)
            let string = title.string
            assert(string.range(of: "10%")!.lowerBound < string.range(of: "4%")!.lowerBound)
            assert(string.range(of: "4%")!.lowerBound < string.range(of: "39%")!.lowerBound,
                   "Menu order must be CPU, GPU, RAM for \(style)")
            let systemFont = NSFont.menuBarFont(ofSize: 0)
            title.enumerateAttribute(.font, in: NSRange(location: 0, length: title.length)) { value, _, _ in
                guard let font = value as? NSFont else { return }
                assert(font.familyName == systemFont.familyName, "Use the macOS menu bar font, not SF Mono")
                assert(font.pointSize == systemFont.pointSize, "Match the macOS menu bar text size")
            }
        }

        // Check actual AppKit widths, including transitions through three digits.
        for style in MenuBarStyle.allCases {
            let widths = [nil, 0.0, 9.0, 99.0, 100.0].map { value in
                MenuBarRenderer.title(cpu: value, ram: value, gpu: value, style: style).size().width
            }
            assert((widths.max()! - widths.min()!) < 0.5, "Menu width changed for \(style): \(widths)")
        }
        let text = MenuBarRenderer.title(cpu: 10, ram: 39, gpu: nil, style: .text)
        assert(!text.string.contains("|"))
        assert(text.string.contains("CPU") && text.string.contains("RAM") && text.string.contains("GPU"))
        for style in [MenuBarStyle.symbols, .meters] {
            let title = MenuBarRenderer.title(cpu: 10, ram: 39, gpu: nil, style: style)
            var count = 0
            title.enumerateAttribute(.attachment, in: NSRange(location: 0, length: title.length)) { value, _, _ in
                if let attachment = value as? NSTextAttachment {
                    count += 1
                    if style == .symbols {
                        assert(attachment.bounds.height >= 15, "Symbols should be sized like macOS status icons")
                        if let image = attachment.image {
                            let nativeRatio = image.size.width / image.size.height
                            let displayedRatio = attachment.bounds.width / attachment.bounds.height
                            assert(abs(nativeRatio - displayedRatio) < 0.01, "Preserve each SF Symbol’s proportions")
                        }
                    }
                }
            }
            assert(count == 3, "Expected one attachment per metric")
        }
        print("Appearance tests passed (migration, 9 preference combinations, formatting, stable widths, styles)")
    }
}
