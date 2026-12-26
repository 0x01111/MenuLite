import AppKit

// Keep the default monochrome title in system template mode.
enum Palette {
    static let colors: [NSColor?] = [nil, .systemTeal, .systemBlue, .systemPurple, .systemPink, .systemOrange]
    static func color(_ index: Int, cpu: Double?, warn: Bool) -> NSColor? {
        if warn, let load = cpu {
            if load >= 90 { return .systemRed }
            if load >= 75 { return .systemOrange }
        }
        return colors.indices.contains(index) ? colors[index] : nil
    }
}

func barImage(_ values: [String], compact: Bool, graph: Bool, history: [Double], color: NSColor? = nil, size: CGFloat = 12) -> NSImage {
    let font = NSFont.monospacedDigitSystemFont(ofSize:compact ? 9 : size, weight:.medium)
    let inset: CGFloat = color == nil ? 0 : 5
    let style: [NSAttributedString.Key:Any] = [.font:font,.foregroundColor:color == nil ? NSColor.black : NSColor.white]
    var lines = [values.joined(separator:"  ")]
    if compact && values.count > 1 {
        let split = (values.count+1)/2
        lines = [values.prefix(split).joined(separator:"  "),values.dropFirst(split).joined(separator:"  ")]
    }
    let width = ceil(lines.map { ($0 as NSString).size(withAttributes:style).width }.max() ?? 0)
    let result = NSImage(size:NSSize(width:width+2*inset+(graph ? 39:0),height:22),flipped:false) { _ in
        if let accent = color {
            (accent.blended(withFraction:0.52,of:.black) ?? .darkGray).setFill()
            NSBezierPath(roundedRect:NSRect(x:0,y:0,width:width+2*inset+(graph ? 39:0),height:22),xRadius:5,yRadius:5).fill()
        }
        for (i,line) in lines.enumerated() {
            let string = line as NSString
            let h = string.size(withAttributes:style).height
            let center: CGFloat = lines.count == 1 ? 11 : (i == 0 ? 16.5 : 5.5)
            string.draw(at:NSPoint(x:inset,y:center-h/2),withAttributes:style)
        }
        if graph {
            let tail = Array(history.suffix(16))
            (color == nil ? NSColor.black : NSColor.white).setFill()
            for (i,v) in tail.enumerated() {
                let x = inset+width+6+CGFloat(16-tail.count+i)*2
                NSRect(x:x,y:3,width:1.5,height:max(1,round(16*v/100))).fill()
            }
        }
        return true
    }
    result.isTemplate = color == nil
    return result
}
