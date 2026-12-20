import Cocoa

extension App {
    // MARK: Menu (rebuilt every time it opens, so hot-plugged displays just show up)

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        ddcRows = [:]
        scaleRows = [:]
        if let update {
            menu.addItem(withTitle: "Update available: ScaleBar \(update.version)…", action: #selector(openUpdate), keyEquivalent: "").target = self
            menu.addItem(.separator())
        }
        let ours = Set(virtuals.values.map { $0.display.displayID })
        var ids = [CGDirectDisplayID](repeating: 0, count: 16), n: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &n)
        let shown = ids.prefix(Int(n)).filter {
            CGDisplayVendorNumber($0) != ourVendor && CGDisplayIsBuiltin($0) == 0
                && (CGDisplayMirrorsDisplay($0) == kCGNullDirectDisplay || ours.contains(CGDisplayMirrorsDisplay($0)))
        }
        let externals = shown.filter { CGDisplayIsBuiltin($0) == 0 }
        for id in shown {
            addDisplay(id, to: menu, ddc: singleExternal && externals == [id])
            if let note = ddcNote(), externals.contains(id), id == externals.last { menu.addItem(info(note)) }
            menu.addItem(.separator())
        }
        if externals.isEmpty { menu.addItem(info("No external display connected")); menu.addItem(.separator()) }
        refreshDDC()
        if paused || !virtuals.isEmpty {
            // Some streaming apps show a black picture on a virtual display. This drops it until resumed.
            menu.addItem(withTitle: paused ? "Resume scaling" : "Pause scaling for video", action: #selector(togglePause), keyEquivalent: "").target = self
        }
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc func togglePause() {
        paused.toggle()
        reconcile()
    }

    func addDisplay(_ id: CGDirectDisplayID, to menu: NSMenu, ddc: Bool) {
        guard let native = virtuals[displayKey(id)]?.panel ?? nativeMode(modes(id)), let cur = CGDisplayCopyDisplayMode(id) else { return }
        let v = virtuals[displayKey(id)]
        menu.addItem(.sectionHeader(title: screenName(id)))

        // A slider over the scales that can be picked. Nothing changes until the checkmark is clicked.
        let all = v?.avail ?? panelStages(id, width: native.pixelWidth) // see reconcile()
        let avail = all.filter { scaleOption(id, $0).ok }
        let now = v?.stage ?? Double(native.pixelWidth) / Double(cur.width)
        if let current = nearest(now, in: avail) { menu.addItem(scaleItem(id, avail, current)) }

        guard CGDisplayIsBuiltin(id) == 0 else { return }
        if ddc {
            for (vcp, symbol, name) in [(UInt8(0x10), "sun.max", "Brightness"), (0x62, "speaker.wave.2", "Volume")] {
                menu.addItem(ddcItem(vcp, symbol, name))
            }
        }
    }

    // Explains why the brightness and volume rows are missing. nil when there's nothing to explain.
    func ddcNote() -> String? {
        guard pref("ddc"), externals > 0 else { return nil }
        if !ddcSupported || avService() == nil { return "Brightness & volume: not supported on this Mac or port" }
        if externals > 1 { return "Brightness & volume: one external monitor at a time" }
        if ddcValues.isEmpty && ddcGaveUp { return "Brightness & volume: monitor didn't respond (turn on DDC/CI)" }
        return nil
    }

    func info(_ text: String) -> NSMenuItem {
        let mi = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        mi.attributedTitle = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        mi.isEnabled = false
        return mi
    }

    var allowVirtual: Bool { virtualSupported && pref("virtualDisplay") }

    func describe(_ m: CGDisplayMode) -> String {
        "\(m.width)×\(m.height)" + (m.pixelWidth > m.width ? " HiDPI" : "") + (m.refreshRate > 0 ? " · \(Int(m.refreshRate.rounded()))Hz" : "")
    }

    func virtualLabel(_ native: CGDisplayMode, _ s: Double) -> String {
        let l = looks(native.pixelWidth, native.pixelHeight, s)
        return "\(l.w)×\(l.h) HiDPI · virtual · \(Int(native.refreshRate.rounded()))Hz"
    }

    func small(_ text: String, _ frame: NSRect, _ size: CGFloat, _ align: NSTextAlignment = .natural) -> NSTextField {
        let t = NSTextField(labelWithString: text)
        t.frame = frame; t.alignment = align; t.lineBreakMode = .byTruncatingTail
        t.font = .monospacedDigitSystemFont(ofSize: size, weight: .regular); t.textColor = .secondaryLabelColor
        return t
    }

    // Real mode whose looks-like size is native/s (rounding to even drifts the ratio by < 0.0075).
    // 1x = the native 1x mode. Every other stage must be HiDPI: a 1x mode below native is just blurry.
    func mode(_ id: CGDirectDisplayID, scale s: Double) -> CGDisplayMode? {
        let ms = modes(id)
        guard let native = nativeMode(ms) else { return nil }
        let fits = { (n: Int, looks: Int) in abs(Double(n) / Double(looks) - s) * 4 < 0.03 }
        return ms.filter { fits(native.pixelWidth, $0.width) && fits(native.pixelHeight, $0.height) && ($0.pixelWidth > $0.width) == (s != 1) }
            .max { $0.refreshRate < $1.refreshRate }
    }

    // What scale s does on display id: the real mode it uses (nil = virtual display), a description, and whether it can be picked.
    func scaleOption(_ id: CGDirectDisplayID, _ s: Double) -> (real: CGDisplayMode?, text: String, ok: Bool) {
        let v = virtuals[displayKey(id)]
        guard let native = v?.panel ?? nativeMode(modes(id)) else { return (nil, "", false) }
        // While mirrored the panel lists the virtual display's modes, not its own, so real modes can't be looked up.
        if let v { return (nil, s == 1 ? describe(v.panel) : virtualLabel(native, s), true) }
        if let real = mode(id, scale: s) { return (real, describe(real), true) }
        if CGDisplayIsBuiltin(id) != 0 { return (nil, "not available on this display", false) }
        if allowVirtual { return (nil, virtualLabel(native, s), true) }
        return (nil, virtualSupported ? "needs the virtual display (off in Settings)" : "needs a virtual display (not supported on this macOS)", false)
    }

    func scaleItem(_ id: CGDirectDisplayID, _ avail: [Double], _ current: Double) -> NSMenuItem {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 46))
        let label = small("", NSRect(x: 16, y: 27, width: 248, height: 16), 11)
        let index = avail.firstIndex(of: current) ?? 0
        let slider = NSSlider(value: Double(index), minValue: 0, maxValue: Double(max(avail.count - 1, 1)), target: self, action: #selector(scaleSlide(_:)))
        slider.frame = NSRect(x: 42, y: 3, width: 186, height: 24) // lines up with the brightness and volume sliders
        if avail.count <= 21 { slider.numberOfTickMarks = max(avail.count, 2) } // more would be a solid bar
        let icon = NSImageView(image: NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right", accessibilityDescription: "Scale") ?? NSImage())
        icon.frame = NSRect(x: 16, y: 5, width: 20, height: 20)
        view.addSubview(icon)
        slider.isEnabled = avail.count > 1
        slider.tag = Int(id)
        slider.setAccessibilityLabel("Scale")
        let apply = NSButton(image: NSImage(systemSymbolName: "checkmark", accessibilityDescription: "Apply scale") ?? NSImage(),
                             target: self, action: #selector(pick(_:)))
        apply.frame = NSRect(x: 236, y: 3, width: 32, height: 24)
        (apply.bezelStyle, apply.controlSize, apply.tag, apply.toolTip) = (.rounded, .small, Int(id), "Apply scale")
        view.addSubview(label); view.addSubview(slider); view.addSubview(apply)
        scaleRows[id] = (avail, current, slider, label, apply)
        scaleSlide(slider)
        let mi = NSMenuItem(); mi.view = view
        return mi
    }

    // Only previews: shows what the slider position would give.
    @objc func scaleSlide(_ slider: NSSlider) {
        let id = CGDirectDisplayID(slider.tag)
        guard let row = scaleRows[id] else { return }
        let i = min(Int(slider.doubleValue.rounded()), row.stages.count - 1)
        slider.doubleValue = Double(i) // snap, since not every slider has tick marks
        let s = row.stages[i]
        row.label.stringValue = "\(s.formatted())x · \(scaleOption(id, s).text)"
        row.apply.isEnabled = s != row.current
    }

    @objc func pick(_ button: NSButton) {
        let id = CGDirectDisplayID(button.tag), k = displayKey(id)
        guard let row = scaleRows[id] else { return }
        let s = row.stages[min(Int(row.slider.doubleValue.rounded()), row.stages.count - 1)]
        let (real, _, ok) = scaleOption(id, s)
        guard ok else { return }
        // cancelTracking only asks the menu to close; it's gone once the run loop is back in default mode. Switching
        // modes under a still-open menu leaves it drawn at the old screen geometry.
        item.menu?.cancelTracking()
        RunLoop.main.perform(inModes: [.default]) { [self] in
            paused = false // picking a scale ends a pause
            if let real {
                UserDefaults.standard.removeObject(forKey: "virtual." + k)
                teardown(k)
                if real.ioDisplayModeID != CGDisplayCopyDisplayMode(id)?.ioDisplayModeID { configure { CGConfigureDisplayWithDisplayMode($0, id, real, nil) } }
                reconcile() // brings back other monitors after a pause
            } else if virtuals[k] != nil && s == 1 {
                UserDefaults.standard.removeObject(forKey: "virtual." + k)
                teardown(k) // also puts the panel back on native
                reconcile()
            } else {
                UserDefaults.standard.set(s, forKey: "virtual." + k)
                reconcile()
            }
        }
    }
}
