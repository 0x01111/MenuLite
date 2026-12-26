import Foundation
import IOKit
import ServiceManagement

struct DriveSample {
    var time = ProcessInfo.processInfo.systemUptime
    var counters = [UInt64: Traffic]()

    static func capture() -> DriveSample {
        var sample = DriveSample()
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,
            IOServiceMatching("IOBlockStorageDriver"), &iterator) == KERN_SUCCESS else { return sample }
        defer { IOObjectRelease(iterator) }
        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            defer { IOObjectRelease(service) }
            var id: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(service,&id) == KERN_SUCCESS,
                  let stats = IORegistryEntryCreateCFProperty(service,"Statistics" as CFString,nil,0)?
                    .takeRetainedValue() as? [String:Any],
                  let read = stats["Bytes (Read)"] as? NSNumber,
                  let write = stats["Bytes (Write)"] as? NSNumber else { continue }
            sample.counters[id] = Traffic(down:read.uint64Value,up:write.uint64Value)
        }
        return sample
    }

    func rates(after previous: DriveSample?) -> (Double?,Double?) {
        guard let old = previous else { return (nil,nil) }
        return transferRates(counters,old.counters,time-old.time)
    }
}

struct TaskCounter {
    var rss: UInt64 = 0
    let start: UInt64
    let nanos: UInt64
    let name: String
}

struct ProcessSample {
    var time = ProcessInfo.processInfo.systemUptime
    var tasks = [Int32:TaskCounter]()

    static func capture() -> ProcessSample {
        var frame = ProcessSample()
        var pids = [Int32](repeating:0,count:max(128,Int(proc_listallpids(nil,0))+256))
        let length = Int32(pids.count * MemoryLayout<Int32>.size)
        let count = proc_listallpids(&pids,length)
        guard count > 0 else { return frame }
        let size = Int32(MemoryLayout<proc_taskallinfo>.size)
        for pid in pids.prefix(Int(count)) where pid > 0 {
            var info = proc_taskallinfo()
            guard proc_pidinfo(pid,PROC_PIDTASKALLINFO,0,&info,size) == size else { continue }
            let b = info.pbsd, t = info.ptinfo
            let name = withUnsafeBytes(of:b.pbi_name) { String(decoding:$0.prefix { $0 != 0 },as:UTF8.self) }
            frame.tasks[pid] = TaskCounter(rss:t.pti_resident_size,start:b.pbi_start_tvsec*1_000_000 + b.pbi_start_tvusec,
                nanos:t.pti_total_user+t.pti_total_system, name:name.isEmpty ? "PID \(pid)" : name)
        }
        return frame
    }

    func top(after old: ProcessSample) -> [(String,Double)] {
        let dt = time-old.time
        guard dt > 0, dt < 30 else { return [] }
        var rows = [(String,Double)]()
        for (pid,task) in tasks {
            guard let prior = old.tasks[pid], task.start == prior.start, task.nanos > prior.nanos else { continue }
            rows.append((task.name,Double(task.nanos-prior.nanos)/1e7/dt))
        }
        return Array(rows.sorted { $0.1 > $1.1 }.prefix(3))
    }
}

struct Login {
    static let label = "io.github.0x01111.MenuLite"
    static let file = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/LaunchAgents/\(label).plist")

    static var enabled: Bool {
        if #available(macOS 13, *) { return SMAppService.mainApp.status == .enabled }
        return FileManager.default.fileExists(atPath:file.path)
    }

    static func toggle() throws {
        if #available(macOS 13, *) {
            let app = SMAppService.mainApp
            if app.status == .enabled { try app.unregister() }
            else {
                if app.status != .requiresApproval { try app.register() }
                if app.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            }
        } else {
            try configure(at:file, app:Bundle.main.bundlePath, enable:!enabled)
        }
    }

    static func configure(at url: URL, app: String, enable: Bool) throws {
        let fm = FileManager.default
        if enable {
            try fm.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
            let plist: [String:Any] = ["Label":label,"RunAtLoad":true,
                "ProgramArguments":["/usr/bin/open","-g",app]]
            let data = try PropertyListSerialization.data(fromPropertyList:plist,format:.xml,options:0)
            try data.write(to:url,options:.withoutOverwriting)
        } else {
            let data = try Data(contentsOf:url)
            let plist = try PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any]
            guard plist?["Label"] as? String == label else { throw CocoaError(.fileReadCorruptFile) }
            try fm.removeItem(at:url)
        }
    }
}

struct BatteryDetails {
    let ratio: Double?
    let cycles: Int?
    let watts: Double?

    init(_ properties: [String:Any]) {
        func number(_ key: String) -> NSNumber? { properties[key] as? NSNumber }
        cycles = number("CycleCount")?.intValue
        if let design = number("DesignCapacity")?.doubleValue, design > 0,
           let full = (number("AppleRawMaxCapacity") ?? number("MaxCapacity"))?.doubleValue,
           full > 100 {
            ratio = full * 100 / design
        } else { ratio = nil }
        if let voltage = number("Voltage")?.doubleValue, voltage > 0,
           let current = (number("InstantAmperage") ?? number("Amperage"))?.int32Value {
            watts = Double(current) * voltage / 1_000_000
        } else { watts = nil }
    }

    static func capture() -> BatteryDetails {
        let service = IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return BatteryDetails([:]) }
        defer { IOObjectRelease(service) }
        var properties = [String:Any]()
        for key in ["CycleCount","DesignCapacity","AppleRawMaxCapacity","MaxCapacity","Voltage","InstantAmperage","Amperage"] {
            properties[key] = IORegistryEntryCreateCFProperty(service,key as CFString,nil,0)?.takeRetainedValue()
        }
        return BatteryDetails(properties)
    }
}

struct WriteBaseline {
    let defaults: UserDefaults

    // NVMe Data Units Written are thousands of 512-byte units.
    func measure(_ units: UInt64, now: Date = Date()) -> (Double,Date) {
        let key = "nvmeBaseline"
        if let saved = defaults.dictionary(forKey:key),
           let date = saved["date"] as? Date, date <= now,
           Calendar.current.isDate(date,inSameDayAs:now),
           let first = (saved["units"] as? NSNumber)?.uint64Value, first <= units {
            return (Double(units-first) * 512000 / 1073741824,date)
        }
        defaults.set(["date":now,"units":NSNumber(value:units)],forKey:key)
        return (0,now)
    }
}
