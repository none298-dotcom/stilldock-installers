// TEST DRIVER, only in the CI test copy (never in the repo's app). A command file polled on the main thread; it calls the real buttons'
// actions and evaluates JavaScript in the real checkout page. No network, no state of its own.
import AppKit
import WebKit

@MainActor enum FlowDriver {
    static var dir = ""
    static func start() {
        guard let d = ProcessInfo.processInfo.environment["STILLDOCK_FLOWDRIVE"], !d.isEmpty else { return }
        dir = d
        let t = Timer(timeInterval: 0.25, repeats: true) { _ in MainActor.assumeIsolated { poll() } }
        RunLoop.main.add(t, forMode: .common)
    }

    static func poll() {
        let f = dir + "/cmd.txt"
        guard let raw = try? String(contentsOfFile: f, encoding: .utf8) else { return }
        try? FileManager.default.removeItem(atPath: f)
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        guard p.count >= 2 else { return }
        let id = p[0], verb = p[1], arg = p.count > 2 ? p[2] : ""
        func done(_ s: String) { try? s.write(toFile: dir + "/res-\(id).txt", atomically: true, encoding: .utf8) }
        switch verb {
        case "dump": done(dump())
        case "click": done(click(arg))
        case "purchase":
            done(NSApp.sendAction(Selector(("buyStillDock")), to: NSApp.delegate, from: nil) ? "purchase menu action sent" : "action not handled")
        case "buy":
            // same two calls as the upgrade page's CTA handler (UpgradeFlow.pick): close the page, then ProPurchase.buy for the annual plan
            for w in NSApp.windows where w.isVisible && w.title == "Keep your Dock exactly in place" { w.close() }
            ProPurchase.buy(.annual, place: "bottom", offer: false, message: { _ in }, entitled: { })
            done("buy called (annual)")
        case "clickscreen":
            // a real left click at a SCREEN point (x y, origin top-left, as in the screenshots), delivered through the window like a mouse
            let c = arg.split(separator: " ").compactMap { Double($0) }
            guard c.count == 2, let w = NSApp.windows.first(where: { $0.isVisible && $0.title == "Purchase Still Dock" }), let sc = NSScreen.main else { done("clickscreen: no window"); return }
            let p = NSPoint(x: c[0] - w.frame.minX, y: (sc.frame.height - c[1]) - w.frame.minY)
            w.makeKeyAndOrderFront(nil)
            for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let e = NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) }
            }
            done("clickscreen sent")
        case "typetext":
            // text goes to whatever has the keyboard focus in the checkout window (the Stripe email field after a click), through the text-input path real typing uses
            guard let w = NSApp.windows.first(where: { $0.isVisible && $0.title == "Purchase Still Dock" }) else { done("typetext: no window"); return }
            if let tic = w.firstResponder as? NSTextInputClient {
                tic.insertText(arg, replacementRange: NSRange(location: NSNotFound, length: 0)); done("typetext via text input client (\(arg.count) chars)")
            } else {
                for ch in arg { let st = String(ch)
                    for t in [NSEvent.EventType.keyDown, .keyUp] {
                        if let e = NSEvent.keyEvent(with: t, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: st, charactersIgnoringModifiers: st, isARepeat: false, keyCode: 0) { NSApp.postEvent(e, atStart: false) }
                    }
                }
                done("typetext via key events (\(arg.count) chars), responder \(String(describing: type(of: w.firstResponder)))")
            }
        case "mouse": done(mouse(arg))
        case "primary":
            for w in NSApp.windows.sorted(by: { $0.orderedIndex < $1.orderedIndex }) where w.isVisible {
                if let v = find(w.contentView, { String(describing: type(of: $0)) == "PillButton" && !$0.isHiddenOrHasHiddenAncestor }) as? NSButton { let t = v.title; v.performClick(nil); done("primary: \(t)"); return }
            }
            done("no primary")
        case "js":
            guard let wv = webView() else { done("no web view"); return }
            wv.evaluateJavaScript(arg) { r, e in done(e != nil ? "ERR \(e!.localizedDescription)" : "\(r ?? "nil")") }
        case "webinfo":
            guard let wv = webView() else { done("no web view"); return }
            done("url=\(wv.url?.absoluteString.replacingOccurrences(of: "referral=[^&]*", with: "referral=<code>", options: .regularExpression) ?? "nil") loading=\(wv.isLoading)")
        case "failnav":
            // test only: the same call the window makes when the checkout page fails to load (-1009 offline), so the real browser fallback runs
            for w in NSApp.windows where w.isVisible && w.title == "Purchase Still Dock" {
                if let c = w.windowController as? CheckoutWindowController { c.navigationFailed(NSError(domain: NSURLErrorDomain, code: -1009)); done("failnav sent"); return }
            }
            done("failnav: no checkout window")
        case "weburl":
            // test only: the checkout window's full address, to a file in the driver folder (never printed)
            guard let c = NSApp.windows.first(where: { $0.title == "Purchase Still Dock" })?.windowController as? CheckoutWindowController, let u = c.originalRequest?.url?.absoluteString else { done("no url"); return }
            try? u.write(toFile: dir + "/url.txt", atomically: true, encoding: .utf8); done("url saved")
        case "closewindow":
            for w in NSApp.windows where w.isVisible && w.title == arg { w.performClose(nil); done("closed \(w.title)"); return }
            done("no window titled \(arg)")
        default: done("unknown verb")
        }
    }

    static func webView() -> WKWebView? {
        for w in NSApp.windows where w.isVisible { if let v = find(w.contentView, { $0 is WKWebView }) as? WKWebView { return v } }
        return nil
    }

    static func find(_ v: NSView?, _ test: (NSView) -> Bool) -> NSView? {
        guard let v else { return nil }
        if test(v) { return v }
        for s in v.subviews { if let r = find(s, test) { return r } }
        return nil
    }

    static func label(_ v: NSView) -> String {
        var parts: [String] = []
        if let b = v as? NSButton { parts.append(b.title); parts.append(b.attributedTitle.string) }
        if let t = v as? NSTextField { parts.append(t.stringValue) }
        if let l = v.accessibilityLabel() { parts.append(l) }
        if let t = v.accessibilityTitle() { parts.append(t) }
        return parts.filter { !$0.isEmpty }.joined(separator: " | ")
    }

    static func walk(_ v: NSView, _ depth: Int, _ out: inout [String]) {
        let l = label(v)
        let interesting = v is NSControl || v is WKWebView || !l.isEmpty
        if interesting {
            let f = v.convert(v.bounds, to: nil)
            out.append(String(repeating: " ", count: min(depth, 12)) + "\(type(of: v)) hidden=\(v.isHiddenOrHasHiddenAncestor) [\(Int(f.minX)),\(Int(f.minY)),\(Int(f.width)),\(Int(f.height))] \(l.prefix(90))")
        }
        for s in v.subviews { walk(s, depth + 1, &out) }
    }

    static func dump() -> String {
        var out: [String] = []
        for w in NSApp.windows where w.isVisible {
            out.append("WINDOW \"\(w.title)\" \(type(of: w)) frame=\(w.frame) key=\(w.isKeyWindow)")
            if let c = w.contentView { walk(c, 1, &out) }
        }
        return out.joined(separator: "\n")
    }

    static func click(_ needle: String) -> String {
        let n = needle.lowercased()
        for w in NSApp.windows.sorted(by: { $0.orderedIndex < $1.orderedIndex }) where w.isVisible {
            if let v = find(w.contentView, { !$0.isHiddenOrHasHiddenAncestor && label($0).lowercased().contains(n) && ($0 is NSControl) }) {
                if let b = v as? NSButton { b.performClick(nil); return "clicked button \"\(label(v).prefix(60))\" in \"\(w.title)\"" }
                if let c = v as? NSControl { c.performClick(nil); return "clicked control \(type(of: c)) \"\(label(v).prefix(60))\"" }
            }
        }
        // custom views (cards): press through accessibility
        for w in NSApp.windows.sorted(by: { $0.orderedIndex < $1.orderedIndex }) where w.isVisible {
            if let v = find(w.contentView, { !$0.isHiddenOrHasHiddenAncestor && label($0).lowercased().contains(n) }) {
                if v.accessibilityPerformPress() { return "pressed \(type(of: v)) \"\(label(v).prefix(60))\"" }
            }
        }
        return "NOT FOUND: \(needle)"
    }

    /// A real left click (down and up through the window's own event dispatch) on the centre of the first visible view whose label matches.
    static func mouse(_ needle: String) -> String {
        let n = needle.lowercased()
        for w in NSApp.windows.sorted(by: { $0.orderedIndex < $1.orderedIndex }) where w.isVisible {
            if let v = find(w.contentView, { !$0.isHiddenOrHasHiddenAncestor && label($0).lowercased().contains(n) && !($0 is NSTextField) }) {
                let r = v.convert(v.bounds, to: nil)
                let p = NSPoint(x: r.midX, y: r.midY)
                w.makeKeyAndOrderFront(nil)
                for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    if let e = NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) }
                }
                return "mouse click on \(type(of: v)) \"\(label(v).prefix(50))\" in \"\(w.title)\""
            }
        }
        return "NOT FOUND (mouse): \(needle)"
    }
}
