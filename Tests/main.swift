import Foundation
var a = Sample()
a.time = 10
a.metrics.cpuOK = 1
a.metrics.user = UInt32.max-4
a.metrics.idle = 10
a.links = [1:Traffic(down:100,up:10)]
var b = a
b.time = 12
b.metrics.user = 5
b.metrics.idle = 40
b.links = [1:Traffic(down:300,up:90),2:Traffic(down:100000,up:999)]
let result = b.delta(a)
precondition(result.cpu == 25 && result.down == 100 && result.up == 40)
precondition(b.delta(nil).cpu == nil)
b.links[1] = Traffic(down:0,up:0)
precondition(b.delta(a).down == nil)
b.time = 50
precondition(b.delta(a).cpu == nil)
let data = Data(#"{"timestamp":20,"summary":{"cpu_max":51},"fans":[{"actual":2000}]}"#.utf8)
precondition(Thermal.decode(data,now:22)?.fans.first?.actual == 2000)
precondition(Thermal.decode(data,now:36) == nil && Thermal.decode(data,now:19) == nil)
let start = Sample.capture()
Thread.sleep(forTimeInterval:1)
let end = Sample.capture()
let d = end.delta(start)
precondition(d.cpu != nil && end.memory != nil)
print("CPU",d.cpu!, "RAM",end.memory!, "links",end.links.count, rate(d.down),rate(d.up))
print("Battery",batteryLabel(batteryReading()) ?? "—","Disk",disk() ?? "—","Fans",Thermal.current()?.fans.count ?? 0)
let driveA = DriveSample(time:1,counters:[1:Traffic(down:500,up:30)])
let driveB = DriveSample(time:3,counters:[1:Traffic(down:900,up:90),2:Traffic(down:200,up:100)])
let speed = driveB.rates(after:driveA)
precondition(speed.0 == 200 && speed.1 == 30 && driveA.rates(after:nil).0 == nil)
let p1 = ProcessSample(time:1,tasks:[1:TaskCounter(start:1,nanos:0,name:"A"),2:TaskCounter(start:2,nanos:0,name:"B")])
let p2 = ProcessSample(time:3,tasks:[1:TaskCounter(start:1,nanos:3_000_000_000,name:"A"),2:TaskCounter(start:3,nanos:5_000_000_000,name:"C")])
let top = p2.top(after:p1)
precondition(top.count == 1 && top[0].0 == "A" && top[0].1 == 150)
let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at:dir) }
let file = dir.appendingPathComponent("test.plist")
try Login.configure(at:file,app:"/Applications/Menu Lite.app",enable:true)
let plist = try PropertyListSerialization.propertyList(from:Data(contentsOf:file),format:nil) as! [String:Any]
precondition(plist["ProgramArguments"] as? [String] == ["/usr/bin/open","-g","/Applications/Menu Lite.app"])
try Login.configure(at:file,app:"",enable:false)
precondition(!FileManager.default.fileExists(atPath:file.path))
let drives = DriveSample.capture()
let processes = ProcessSample.capture()
Thread.sleep(forTimeInterval:0.5)
let ranking = ProcessSample.capture().top(after:processes)
let io = DriveSample.capture().rates(after:drives)
print("Drives",drives.counters.count,rate(io.0),rate(io.1),"Top entries",ranking.count)
let batteryTest = BatteryDetails(["InstantAmperage":NSNumber(value:UInt64.max-999),
                                  "Voltage":12000,"CycleCount":5,"AppleRawMaxCapacity":1050,"DesignCapacity":1000])
precondition(batteryTest.ratio == 105 && batteryTest.watts == -12 && batteryTest.cycles == 5)
precondition(BatteryDetails([:]).watts == nil)
let suite = "MenuLiteTests." + UUID().uuidString
let prefs = UserDefaults(suiteName:suite)!
defer { prefs.removePersistentDomain(forName:suite) }
let day = WriteBaseline(defaults:prefs)
let noon = Calendar.current.startOfDay(for:Date()).addingTimeInterval(43200)
precondition(day.measure(10,now:noon).0 == 0)
precondition(day.measure(11,now:noon).0 == 512000.0/1073741824)
precondition(day.measure(3,now:noon).0 == 0)
precondition(day.measure(50,now:noon.addingTimeInterval(86400)).0 == 0)
let health = readHealth()
print("NVMe available",health.available,"used",health.used,"warning",health.warning)
print("Battery cycles",BatteryDetails.capture().cycles ?? -1)
var history = Timeline()
for i in 0...3601 { history.append(Observation(timestamp:Double(i),values:[20])) }
precondition(history.points.count == 3601 && history.points.first?.timestamp == 1)
history.append(Observation(timestamp:0,values:[]))
precondition(history.points.count == 1)
var gate = AlertGate()
precondition(!gate.fire(true,at:0,duration:30))
precondition(!gate.fire(false,at:25,duration:30))
precondition(!gate.fire(true,at:30,duration:30))
precondition(gate.fire(true,at:60,duration:30))
precondition(!gate.fire(true,at:959,duration:30))
precondition(gate.fire(true,at:960,duration:30))
precondition(newer("1.10.0",than:"1.9.0"))
precondition(!newer("1.0.0",than:"1.0.0"))
precondition(!newer("../../2.0.0",than:"1.0.0"))
let loads = appLoads(ProcessSample.capture(),previous:processes)
precondition(!loads.isEmpty && loads.contains { $0.cpu != nil })
print("App groups",loads.count,"TCP",loads.reduce(0) { $0+($1.tcp ?? 0) })
var swapSample = Sample()
swapSample.metrics.swapOK = 0
precondition(swapSample.swap == ("—","—"))
swapSample.metrics.swapOK = 1
swapSample.metrics.swapUsed = 0
swapSample.metrics.swapTotal = 0
precondition(swapSample.swap == ("0 / 0 MiB","0M"))
swapSample.metrics.swapUsed = 905 * 1048576
swapSample.metrics.swapTotal = 2147483648
precondition(swapSample.swap == ("0.88 / 2.00 GiB","905M"))
print("Tests passed")
for (used,level) in [(0.99,0),(1.0,1),(2.0,2),(3.99,2),(4.0,3)] {
    precondition(SwapAlert(used:used,limit:4).severity == level)
}
precondition(SwapAlert(used:nil,limit:4).severity == 0)
let highSwap = SwapAlert(used:2,limit:2)
precondition(!highSwap.active(requirePressure:true,elevated:false))
precondition(highSwap.active(requirePressure:false,elevated:false))
precondition(highSwap.active(requirePressure:true,elevated:true))
var swapGate = AlertGate()
for (time,expected) in [(0,false),(29,false),(30,true),(929,false),(930,true)] {
    precondition(swapGate.fire(true,at:Double(time),duration:30) == expected)
}
print("Swap alert tests passed")
