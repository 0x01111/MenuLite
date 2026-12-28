import Foundation
import IOKit.ps

struct Traffic {
    let down: UInt64
    let up: UInt64
}

struct Sample {
    var time = ProcessInfo.processInfo.systemUptime
    var metrics = readMetrics()
    var links = [UInt32:Traffic]()
    static func capture() -> Sample {
        var result = Sample()
        _ = withUnsafeMutablePointer(to: &result.links) { pointer in
            readLinks(pointer) { ptr, index, down, up in
                ptr!.assumingMemoryBound(to: [UInt32:Traffic].self).pointee[index] = Traffic(down:down, up:up)
            }
        }
        return result
    }
    var swapGiB: Double? {
        metrics.swapOK == 0 ? nil : Double(metrics.swapUsed) / 1073741824
    }
    static func elevatedPressure() -> Bool {
        var level: Int32 = 0
        var size = MemoryLayout.size(ofValue:level)
        return sysctlbyname("kern.memorystatus_vm_pressure_level",&level,&size,nil,0) == 0
            && (level == 2 || level == 4)
    }
    var swap: (detail: String, compact: String) {
        guard metrics.swapOK != 0 else { return ("—", "—") }
        let used = Double(metrics.swapUsed) / 1048576
        let total = Double(metrics.swapTotal) / 1048576
        let detail = total < 1024
            ? String(format:"%.0f / %.0f MiB",used,total)
            : String(format:"%.2f / %.2f GiB",used/1024,total/1024)
        let compact = used < 1024 ? String(format:"%.0fM",used) : String(format:"%.1fG",used/1024)
        return (detail, compact)
    }
    var memory: Double? {
        guard metrics.vmOK != 0 else { return nil }
        return Double(metrics.active + metrics.wired + metrics.compressed) / 1073741824
    }
    func delta(_ old: Sample?) -> (cpu: Double?, down: Double?, up: Double?) {
        guard let old = old, time > old.time, time - old.time < 30 else { return (nil,nil,nil) }
        let m = metrics, p = old.metrics
        let busy = Double(m.user &- p.user) + Double(m.system &- p.system) + Double(m.nice &- p.nice)
        let total = busy + Double(m.idle &- p.idle)
        let cpu = m.cpuOK != 0 && p.cpuOK != 0 && total > 0 ? busy*100/total : nil
        let rates = transferRates(links,old.links,time-old.time)
        return (cpu,rates.0,rates.1)
    }
}

func transferRates<Key>(_ current: [Key: Traffic], _ previous: [Key: Traffic], _ elapsed: Double) -> (Double?,Double?) {
    guard elapsed > 0 && elapsed < 30 else { return (nil,nil) }
    var down = 0.0, up = 0.0, matched = false
    for (i, link) in current {
        guard let last = previous[i], link.down >= last.down, link.up >= last.up else { continue }
        down += Double(link.down-last.down)
        up += Double(link.up-last.up)
        matched = true
    }
    return (matched ? down/elapsed : nil, matched ? up/elapsed : nil)
}

struct Thermal: Decodable {
    struct Summary: Decodable { let cpu_max: Double?; let ssd: Double? }
    struct Fan: Decodable { let actual: Double? }
    let timestamp: Double
    let summary: Summary
    let fans: [Fan]
    static func decode(_ data: Data, now: Double) -> Thermal? {
        guard let value = try? JSONDecoder().decode(Self.self, from: data),
              (0...15).contains(now-value.timestamp) else { return nil }
        return value
    }
    static func current() -> Thermal? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath:"/var/run/smartfan_state.json")) else { return nil }
        return decode(data, now:Date().timeIntervalSince1970)
    }
}

func batteryReading() -> (level:Int, ac:Bool)? {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
    for source in sources {
        guard let d = IOPSGetPowerSourceDescription(info,source)?.takeUnretainedValue() as? [String:Any],
              d["Type"] as? String == "InternalBattery",
              let charge = d["Current Capacity"] as? Int,
              let max = d["Max Capacity"] as? Int, max > 0 else { continue }
        return (charge*100/max,d["Power Source State"] as? String == "AC Power")
    }
    return nil
}

func disk() -> String? {
    guard let a = try? FileManager.default.attributesOfFileSystem(forPath:NSHomeDirectory()),
          let free = a[.systemFreeSize] as? NSNumber, let total = a[.systemSize] as? NSNumber else { return nil }
    return String(format:"%.0f / %.0f GiB",free.doubleValue/1073741824,total.doubleValue/1073741824)
}

func rate(_ value: Double?) -> String {
    guard let v = value else { return "—" }
    if v >= 1048576 { return String(format:"%.1f MiB/s", v/1048576) }
    return String(format:"%.0f KiB/s",v/1024)
}


func batteryLabel(_ reading: (level:Int, ac:Bool)?) -> String? {
    guard let r = reading else { return nil }
    return "\(r.level)%" + (r.ac ? " · AC" : "")
}
