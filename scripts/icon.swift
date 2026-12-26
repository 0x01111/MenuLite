import AppKit

let dir = URL(fileURLWithPath: "build/AppIcon.iconset")
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = base * scale
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: size,
            pixelsHigh: size,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let c = NSGraphicsContext.current!.cgContext
        c.setAllowsAntialiasing(true)
        c.setShouldAntialias(true)
        c.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)

        // macOS Big Sur+ squircle tile with proper Dock margin (824x824 centered)
        let tileRect = NSRect(x: 100, y: 100, width: 824, height: 824)
        let tile = NSBezierPath(roundedRect: tileRect, xRadius: 185, yRadius: 185)

        // Soft outer shadow
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -18), blur: 36,
                    color: NSColor(srgbRed: 0.02, green: 0.04, blue: 0.14, alpha: 0.45).cgColor)
        NSColor(srgbRed: 0.05, green: 0.09, blue: 0.25, alpha: 1).setFill()
        tile.fill()
        c.restoreGState()

        // Rich slate-indigo-to-cobalt gradient
        c.saveGState()
        tile.addClip()
        NSGradient(
            colors: [
                NSColor(srgbRed: 0.04, green: 0.07, blue: 0.20, alpha: 1),
                NSColor(srgbRed: 0.10, green: 0.18, blue: 0.44, alpha: 1),
                NSColor(srgbRed: 0.16, green: 0.34, blue: 0.72, alpha: 1),
            ],
            atLocations: [0.0, 0.55, 1.0],
            colorSpace: .sRGB
        )!.draw(in: tileRect, angle: 65)

        // Subtle radial glow behind activity bars
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let glowColors = [
            NSColor(srgbRed: 0.25, green: 0.85, blue: 1.0, alpha: 0.24).cgColor,
            NSColor(srgbRed: 0.10, green: 0.30, blue: 0.80, alpha: 0.0).cgColor,
        ] as CFArray
        if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
            c.drawRadialGradient(
                glow,
                startCenter: CGPoint(x: 610, y: 500), startRadius: 0,
                endCenter: CGPoint(x: 512, y: 480), endRadius: 430,
                options: [.drawsBeforeStartLocation]
            )
        }

        // Top subtle glass rim highlight
        let innerRect = tileRect.insetBy(dx: 4, dy: 4)
        let innerBorder = NSBezierPath(roundedRect: innerRect, xRadius: 181, yRadius: 181)
        NSColor(white: 1, alpha: 0.18).setStroke()
        innerBorder.lineWidth = 6
        innerBorder.stroke()

        // Translucent macOS menu-bar capsule across the top
        let barRect = NSRect(x: 212, y: 724, width: 600, height: 74)
        let barPath = NSBezierPath(roundedRect: barRect, xRadius: 37, yRadius: 37)
        NSColor(white: 1, alpha: 0.18).setFill()
        barPath.fill()
        NSColor(white: 1, alpha: 0.28).setStroke()
        barPath.lineWidth = 3
        barPath.stroke()

        // Subtle status dots inside the menu bar pill
        let dotPositions: [(CGFloat, NSColor)] = [
            (270, NSColor(srgbRed: 0.32, green: 0.96, blue: 0.84, alpha: 0.95)),
            (324, NSColor(white: 1, alpha: 0.72)),
            (378, NSColor(white: 1, alpha: 0.48)),
        ]
        for (dx, color) in dotPositions {
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: dx - 14, y: 747, width: 28, height: 28)).fill()
        }
        // Minimal pill bar on the right side of the menu bar
        NSColor(white: 1, alpha: 0.55).setFill()
        NSBezierPath(roundedRect: NSRect(x: 610, y: 748, width: 158, height: 26), xRadius: 13, yRadius: 13).fill()

        // 4 sculptural rounded vertical activity bars
        let barHeights: [CGFloat] = [196, 344, 266, 444]
        let barWidth: CGFloat = 96
        let gap: CGFloat = 52
        let startX: CGFloat = (1024 - (4 * barWidth + 3 * gap)) / 2
        let baseY: CGFloat = 216

        for (i, h) in barHeights.enumerated() {
            let x = startX + CGFloat(i) * (barWidth + gap)
            let rect = NSRect(x: x, y: baseY, width: barWidth, height: h)
            let path = NSBezierPath(roundedRect: rect, xRadius: 44, yRadius: 44)

            c.saveGState()
            c.setShadow(offset: CGSize(width: 0, height: -10), blur: 18,
                        color: NSColor(srgbRed: 0.01, green: 0.04, blue: 0.14, alpha: 0.42).cgColor)
            if i == 3 {
                // Peak bar highlighted in cyan-mint gradient
                NSGradient(
                    starting: NSColor(srgbRed: 0.52, green: 1.0, blue: 0.90, alpha: 1),
                    ending: NSColor(srgbRed: 0.14, green: 0.84, blue: 0.88, alpha: 1)
                )!.draw(in: path, angle: -90)
            } else {
                // Cool white glass gradient
                let topAlpha: CGFloat = i == 0 ? 0.84 : (i == 1 ? 0.96 : 0.90)
                NSGradient(
                    starting: NSColor(white: 1.0, alpha: topAlpha),
                    ending: NSColor(srgbRed: 0.78, green: 0.88, blue: 1.0, alpha: topAlpha - 0.12)
                )!.draw(in: path, angle: -90)
            }
            c.restoreGState()
        }

        c.restoreGState()
        NSGraphicsContext.restoreGraphicsState()

        let name = "icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
    }
}
