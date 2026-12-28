import Foundation

struct Observation {
    let timestamp: TimeInterval
    let values: [Double?]
}

struct Timeline {
    private(set) var points = [Observation]()
    mutating func append(_ point: Observation) {
        if let last = points.last, last.timestamp > point.timestamp { points.removeAll() }
        points.append(point)
        if let first = points.first, first.timestamp < point.timestamp-3600 {
            points.removeFirst(points.prefix { $0.timestamp < point.timestamp-3600 }.count)
        }
    }
}

struct AppLoad: Identifiable {
    let id: String
    var cpu: Double?
    var rss: UInt64 = 0
    var tcp: Int?
    var count = 0
    var name: String {
        id.hasSuffix(".app") ? URL(fileURLWithPath:id).deletingPathExtension().lastPathComponent : id
    }
}

func appLoads(_ current: ProcessSample, previous: ProcessSample?) -> [AppLoad] {
    var groups = [String:AppLoad]()
    var path = [CChar](repeating:0,count:4096)
    for (pid,task) in current.tasks {
        var key = task.name
        if proc_pidpath(pid,&path,4096) > 0 {
            let executable = String(cString:path)
            if let range = executable.range(of:".app/Contents/") {
                key = String(executable[..<range.lowerBound])+".app"
            }
        }
        var row = groups[key] ?? AppLoad(id:key)
        row.count += 1
        row.rss += task.rss
        let sockets = establishedTCP(pid)
        if sockets >= 0 { row.tcp = (row.tcp ?? 0) + Int(sockets) }
        if let old = previous, let before = old.tasks[pid], task.start == before.start,
           task.nanos >= before.nanos, current.time > old.time, current.time-old.time < 30 {
            row.cpu = (row.cpu ?? 0) + Double(task.nanos-before.nanos)/1e7/(current.time-old.time)
        }
        groups[key] = row
    }
    return Array(groups.values)
}

struct SwapAlert {
    let used: Double?
    let limit: Int
    var severity: Int {
        guard let value = used, value > 0 else { return 0 }
        if value >= Double(limit) { return 3 }
        if value >= 2 { return 2 }
        return value >= 1 ? 1 : 0
    }
    func active(requirePressure: Bool, elevated: @autoclosure () -> Bool) -> Bool {
        severity == 3 && (!requirePressure || elevated())
    }
}

struct AlertGate {
    private var start: Double?
    private var last = -Double.infinity
    mutating func fire(_ active: Bool, at time: Double, duration: Double) -> Bool {
        guard active else { start = nil; return false }
        if start == nil { start = time }
        guard time-(start ?? time) >= duration && time-last >= 900 else { return false }
        last = time
        return true
    }
}

func newer(_ candidate: String, than installed: String) -> Bool {
    func parts(_ s: String) -> [Int]? {
        let a = s.components(separatedBy:".")
        guard a.count == 3, a.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } && Int($0) != nil }) else { return nil }
        return a.compactMap(Int.init)
    }
    guard let a = parts(candidate), let b = parts(installed) else { return false }
    return b.lexicographicallyPrecedes(a)
}
