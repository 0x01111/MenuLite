import SwiftUI
import UserNotifications
import AppKit

func t(_ zh: String, _ en: String) -> String {
    switch UserDefaults.standard.string(forKey: "language") {
    case "zh": return zh
    case "en": return en
    default: return Locale.preferredLanguages.first?.hasPrefix("zh") == true ? zh : en
    }
}

final class Panel: NSView {
    var theme = 0
    var warn = true
    var swapColor: NSColor?
    var leaders = [(String,Double)]()
    var rows: [(String,String)] = []
    var history: [Double] = []
    override func draw(_ dirtyRect: NSRect) {
        func text(_ value: String, _ x: CGFloat, _ y: CGFloat, _ color: NSColor, _ font: NSFont) {
            (value as NSString).draw(at:NSPoint(x:x,y:y),withAttributes:[.font:font,.foregroundColor:color])
        }
        text("MenuLite",16,454,.labelColor,.boldSystemFont(ofSize:16))
        text(t("最近 40 次 CPU 采样","Last 40 CPU samples"),126,456,.secondaryLabelColor,.systemFont(ofSize:11))
        for i in 0..<40 {
            let x = 16 + CGFloat(i)*6.4
            NSColor.secondaryLabelColor.withAlphaComponent(0.09).setFill()
            NSBezierPath(roundedRect:NSRect(x:x,y:400,width:4,height:44),xRadius:2,yRadius:2).fill()
            let index = i+history.count-40
            guard index >= 0 else { continue }
            let v = history[index]
            (Palette.color(theme,cpu:v,warn:warn) ?? NSColor.systemTeal).setFill()
            NSBezierPath(roundedRect:NSRect(x:x,y:400,width:4,height:max(2,v*0.44)),xRadius:2,yRadius:2).fill()
        }
        for (i,row) in rows.enumerated() {
            let y = CGFloat(369-i*22)
            text(row.0,16,y,.secondaryLabelColor,.systemFont(ofSize:13))
            let font = NSFont.monospacedDigitSystemFont(ofSize:13,weight:.medium)
            let w = (row.1 as NSString).size(withAttributes:[.font:font]).width
            text(row.1,272-w,y,i == 2 ? (swapColor ?? .labelColor) : .labelColor,font)
        }
        text(t("CPU 前三 · 单核 100%", "Top CPU · 100% per core"),16,101,.secondaryLabelColor,.boldSystemFont(ofSize:11))
        if leaders.isEmpty {
            text(t("正在采样…","Sampling…"),16,70,.secondaryLabelColor,.systemFont(ofSize:13))
        }
        for (i,row) in leaders.enumerated() {
            let y = CGFloat(73-i*24)
            let font = NSFont.systemFont(ofSize:13)
            var name = row.0
            while !name.isEmpty && (name as NSString).size(withAttributes:[.font:font]).width > 170 { name.removeLast() }
            text(name + (name == row.0 ? "" : "…"),16,y,.labelColor,font)
            let number = String(format:"%.1f%%",row.1)
            let digits = NSFont.monospacedDigitSystemFont(ofSize:13,weight:.medium)
            text(number,272-(number as NSString).size(withAttributes:[.font:digits]).width,y,.labelColor,digits)
        }
    }
}

final class MenuLite: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner,.sound])
    }
    private var timeline = Timeline()
    private var dashboard: Dashboard?
    private var window: NSWindow?
    private var checkingRelease = false
    private var gates = Array(repeating:AlertGate(),count:4)

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }
    @objc private func reveal(_ notification: Notification) { showWindow() }
    @objc func showWindow() {
        if let window = window {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps:true)
            return
        }
        let model = Dashboard()
        model.fields = enabled
        model.names = fields
        model.history = { [weak self] in self?.timeline.points ?? [] }
        model.apply = { [weak self] ids in
            guard let self = self else { return }
            self.enabled = ids
            self.updateOrder()
            self.renderTitle()
        }
        model.applyLanguage = { [weak self] code in
            guard let self = self else { return }
            self.defaults.set(code, forKey: "language")
            self.window?.title = t("MenuLite · 监控与设置","MenuLite · Monitor & Settings")
            self.dashboard?.names = self.fields
            self.rebuildMenu()
            self.panel.needsDisplay = true
        }
        model.notifications = { [weak self] on in self?.permission(on) }
        model.check = { [weak self] in self?.checkUpdate(manual:true) }
        dashboard = model
        let win = NSWindow(contentRect:NSRect(x:0,y:0,width:810,height:580),
            styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        win.title = t("MenuLite · 监控与设置","MenuLite · Monitor & Settings")
        win.isReleasedWhenClosed = false
        win.delegate = self
        win.contentView = NSHostingView(rootView: MonitorWindow(model:model))
        win.setContentSize(NSSize(width:810,height:580))
        win.center()
        window = win
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func windowWillClose(_ notification: Notification) {
        dashboard?.stop()
        window?.contentView = nil
        window = nil
        dashboard = nil
    }

    private func permission(_ on: Bool) {
        gates = Array(repeating:AlertGate(),count:4)
        guard on else { return }
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound]) { ok,error in
            DispatchQueue.main.async {
                if !ok {
                    self.defaults.set(false,forKey:"alerts")
                    self.dashboard?.note = error?.localizedDescription ?? t("请在系统设置中允许通知。","Allow notifications in System Settings.")
                }
            }
        }
    }
    private func notify(_ index:Int,_ text:String) {
        let content = UNMutableNotificationContent()
        content.title = "MenuLite"
        content.body = text
        content.sound = .default
        let request = UNNotificationRequest(identifier:"menulite-\(index)",content:content,trigger:nil)
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error { DispatchQueue.main.async { self.dashboard?.note = error.localizedDescription } }
        }
    }
    private func evaluate(_ temp: Double?, swap: SwapAlert, at time: Double) {
        guard defaults.bool(forKey:"alerts") else { return }
        let active = swap.active(requirePressure:defaults.bool(forKey:"swapPressure"),elevated:Sample.elevatedPressure())
        if gates[3].fire(active,at:time,duration:30) {
            notify(3,t("Swap 已用量持续 30 秒达到或超过 ","Swap used for 30 seconds ≥ ")+"\(swap.limit) GiB")
        }
        let cpuLimit = defaults.integer(forKey:"cpuLimit")
        let tempLimit = defaults.integer(forKey:"tempLimit")
        let lowLimit = defaults.integer(forKey:"lowLimit")
        if gates[0].fire((cpuLoad ?? -1) >= Double(cpuLimit),at:time,duration:30) {
            notify(0,t("CPU 已持续 30 秒达到或超过 ","CPU for 30 seconds ≥ ")+"\(cpuLimit)%")
        }
        if gates[1].fire((temp ?? -1) >= Double(tempLimit),at:time,duration:30) {
            notify(1,t("最高核心温度持续 30 秒达到或超过 ","Core temperature for 30 seconds ≥ ")+"\(tempLimit)°C")
        }
        if gates[2].fire((unpluggedPercent ?? 101) <= lowLimit,at:time,duration:0) {
            notify(2,t("电量偏低 ","Low battery ")+"\(unpluggedPercent ?? 0)%")
        }
    }
    private var unpluggedPercent: Int?
    private func checkUpdate(manual:Bool) {
        guard !checkingRelease else { return }
        let now = Date().timeIntervalSince1970
        if !manual && (!defaults.bool(forKey:"updates") || now-defaults.double(forKey:"checkedAt") < 86400) { return }
        checkingRelease = true
        defaults.set(now,forKey:"checkedAt")
        if manual { dashboard?.note = t("正在检查…","Checking…") }
        Task { @MainActor in
            defer { self.checkingRelease = false }
            do {
                let version = try await Updater.latest()
                guard newer(version,than:Updater.installed) else {
                    self.dashboard?.note = t("已是最新版本","Up to date")
                    return
                }
                let prompt = NSAlert()
                prompt.messageText = "MenuLite "+version
                prompt.informativeText = t("下载并验证更新，安装后重新打开？","Download, verify, install and reopen?")
                prompt.addButton(withTitle:t("更新","Update"))
                prompt.addButton(withTitle:t("稍后","Later"))
                self.dashboard?.note = prompt.messageText
                guard prompt.runModal() == .alertFirstButtonReturn else { return }
                self.dashboard?.note = t("正在验证更新…","Verifying update…")
                do { try await Updater.install(version) }
                catch {
                    self.dashboard?.note = error.localizedDescription
                    NSAlert(error:error).runModal()
                    return
                }
                NSApp.terminate(nil)
            } catch {
                self.dashboard?.note = error.localizedDescription
                if manual && self.dashboard == nil { NSAlert(error:error).runModal() }
            }
        }
    }

    private let hardware = NSMenu()
    private let order = NSMenu()
    private var smartStatus = "—"
    private var written = "—"
    private var nextHealth = 0.0
    private var checking = false
    private var batteryStats = BatteryDetails([:])
    private var cpuLoad: Double?

    private func refreshHealth() {
        guard !checking, ProcessInfo.processInfo.systemUptime >= nextHealth else { return }
        checking = true
        DispatchQueue.global(qos:.utility).async {
            let health = readHealth()
            DispatchQueue.main.async {
                self.checking = false
                self.nextHealth = ProcessInfo.processInfo.systemUptime + 300
                if health.available != 0 {
                    let state = health.warning == 0 ? t("无严重警告","No critical warning") : String(format:"0x%02X",health.warning)
                    self.smartStatus = state + " · " + t("已用 ","Used ") + String(health.used) + "%"
                    let (gib,date) = WriteBaseline(defaults:self.defaults).measure(health.units)
                    let time = DateFormatter.localizedString(from:date,dateStyle:.none,timeStyle:.short)
                    self.written = String(format:"%.2f GiB",gib) + t(" · 自 "," · Since ") + time
                } else {
                    self.smartStatus = "—"
                    self.written = "—"
                }
                self.updateHardware()
            }
        }
    }

    private func updateHardware() {
        let ratio = batteryStats.ratio.map { String(format:"%.0f%%",$0) } ?? "—"
        let cycles = batteryStats.cycles.map(String.init) ?? "—"
        let watts = batteryStats.watts.map { String(format:"%+.1f W",$0) } ?? "—"
        let rows = [
            t("满充 / 设计容量","Full / design capacity") + "    " + ratio,
            t("循环次数","Cycles") + "    " + cycles,
            t("电池功率（+充 / −放）","Battery (+ in / − out)") + "    " + watts,
            "NVMe SMART    " + smartStatus,
            t("今日写入","Written today") + "    " + written
        ]
        if hardware.items.isEmpty {
            for title in rows { hardware.addItem(withTitle:title,action:nil,keyEquivalent:"") }
        } else {
            for (item,title) in zip(hardware.items,rows) { item.title = title }
        }
    }

    private func updateOrder() {
        if dashboard?.fields != enabled { dashboard?.fields = enabled }
        order.removeAllItems()
        for (index,key) in enabled.enumerated() {
            let item = order.addItem(withTitle:"\(index+1)   " + fields[key], action:#selector(moveFirst(_:)),keyEquivalent:"")
            item.tag = key
            item.target = self
        }
    }
    @objc func moveFirst(_ item: NSMenuItem) {
        enabled = [item.tag] + enabled.filter { $0 != item.tag }
        updateOrder()
        renderTitle()
    }
    @objc func chooseTheme(_ item: NSMenuItem) {
        defaults.set(item.tag,forKey:"theme")
        panel.theme = item.tag
        item.menu?.items.forEach { $0.state = $0 === item ? .on : .off }
        renderTitle()
    }
    private var drive: DriveSample?
    private var processTimer: Timer?
    private var baseline: ProcessSample?
    private var loginItem: NSMenuItem?
    private var compact: Bool { defaults.bool(forKey:"compact") }
    private var graph: Bool { defaults.bool(forKey:"graph") }

    func menuWillOpen(_ menu: NSMenu) {
        loginItem?.state = Login.enabled ? .on : .off
        batteryStats = BatteryDetails.capture()
        updateHardware()
        refreshHealth()
        panel.leaders = []
        panel.needsDisplay = true
        baseline = ProcessSample.capture()
        processTimer?.invalidate()
        let timer = Timer(timeInterval:1.5,repeats:true) { [weak self] _ in
            guard let self = self, let old = self.baseline else { return }
            let now = ProcessSample.capture()
            self.panel.leaders = now.top(after:old)
            self.panel.needsDisplay = true
            self.baseline = now
        }
        RunLoop.main.add(timer,forMode:.common)
        processTimer = timer
    }
    func menuDidClose(_ menu: NSMenu) {
        processTimer?.invalidate()
        processTimer = nil
        baseline = nil
        panel.leaders = []
    }
    @objc func appearance(_ item: NSMenuItem) {
        guard let key = item.representedObject as? String else { return }
        defaults.set(item.state != .on,forKey:key)
        item.state = defaults.bool(forKey:key) ? .on : .off
        renderTitle()
    }
    @objc func login(_ item: NSMenuItem) {
        do { try Login.toggle() }
        catch { NSAlert(error:error).runModal() }
        item.state = Login.enabled ? .on : .off
    }

    private let status = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
    private let panel = Panel(frame:NSRect(x:0,y:0,width:288,height:486))
    private let defaults = UserDefaults.standard
    private var previous: Sample?
    private var timer: Timer?
    private var lastSlow = -Double.infinity
    private var power = "—", storage = "—"
    private var fields: [String] {
        ["CPU",t("内存","Memory"),t("下载","Download"),t("上传","Upload"),t("CPU 温度","CPU °C"),t("磁盘读取","Disk read"),t("磁盘写入","Disk write"),t("交换内存 (Swap)","Swap")]
    }
    private var enabled: [Int] {
        get {
            let indices = (defaults.array(forKey:"fields") as? [Int] ?? []).filter { fields.indices.contains($0) }
            return indices.isEmpty ? [0,1] : indices
        }
        set { defaults.set(newValue,forKey:"fields") }
    }
    private var interval: Int {
        let i = defaults.integer(forKey:"seconds")
        return [1,3,5,10].contains(i) ? i : 3
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        if defaults.bool(forKey:"alerts") { UNUserNotificationCenter.current().delegate = self }
        DistributedNotificationCenter.default().addObserver(self, selector:#selector(reveal(_:)),
            name:Notification.Name("io.github.0x01111.MenuLite.show"),object:nil)
        defaults.register(defaults:["warn":true,"font":12,"cpuLimit":90,"tempLimit":90,"lowLimit":15,"swapLimit":4,"swapPressure":true])
        panel.warn = defaults.bool(forKey:"warn")
        panel.theme = defaults.integer(forKey:"theme")
        rebuildMenu()
        status.button?.font = .monospacedDigitSystemFont(ofSize:12,weight:.medium)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(wake),name:NSWorkspace.didWakeNotification,object:nil)
        refresh()
        schedule()
        if CommandLine.arguments.contains("--settings") { showWindow() }
    }
    private func rebuildMenu() {
        let menu = NSMenu()
        menu.delegate = self
        let top = NSMenuItem()
        top.view = panel
        menu.addItem(top)
        menu.addItem(.separator())
        func submenu(_ title: String, _ options: [String], _ action: Selector) -> NSMenu {
            let parent = menu.addItem(withTitle:title,action:nil,keyEquivalent:"")
            let child = NSMenu()
            parent.submenu = child
            for (i,name) in options.enumerated() {
                let option = child.addItem(withTitle:name,action:action,keyEquivalent:"")
                option.target = self
                option.tag = i
            }
            return child
        }
        menu.addItem(withTitle:t("监控与设置…","Monitor & Settings…"),action:#selector(showWindow),keyEquivalent:",").target = self
        menu.addItem(withTitle:t("电池与 SSD","Battery & SSD"),action:nil,keyEquivalent:"").submenu = hardware
        let choices = submenu(t("菜单栏显示","Menu bar fields"), fields, #selector(field(_:)))
        for item in choices.items { item.state = enabled.contains(item.tag) ? .on : .off }
        menu.addItem(withTitle:t("移到首位","Move field to front"),action:nil,keyEquivalent:"").submenu = order
        updateOrder()
        let themes = submenu(t("配色","Theme"),[t("系统","System"),t("青绿","Teal"),t("海蓝","Blue"),
            t("紫罗兰","Violet"),t("玫红","Rose"),t("琥珀","Amber")],#selector(chooseTheme(_:)))
        for item in themes.items { item.state = panel.theme == item.tag ? .on : .off }
        let speeds = submenu(t("刷新间隔","Refresh interval"),["1 s","3 s","5 s","10 s"],#selector(speed(_:)))
        for item in speeds.items { item.state = [1,3,5,10][item.tag] == interval ? .on : .off }
        for (key,title) in [("warn",t("CPU 高负载变色","CPU load colors")),("compact",t("双行紧凑显示","Compact two-line layout")),("graph",t("CPU 迷你图","CPU mini graph"))] {
            let item = menu.addItem(withTitle:title,action:#selector(appearance(_:)),keyEquivalent:"")
            item.representedObject = key
            item.target = self
            item.state = defaults.bool(forKey:key) ? .on : .off
        }
        menu.addItem(.separator())
        loginItem = menu.addItem(withTitle:t("登录时启动","Launch at login"),action:#selector(login(_:)),keyEquivalent:"")
        loginItem?.target = self
        menu.addItem(withTitle:t("打开活动监视器","Open Activity Monitor"),action:#selector(activity),keyEquivalent:"").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle:t("退出 MenuLite","Quit MenuLite"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        status.menu = menu
    }
    @objc func activity() {
        NSWorkspace.shared.open(URL(fileURLWithPath:"/System/Applications/Utilities/Activity Monitor.app"))
    }
    @objc func field(_ item: NSMenuItem) {
        var chosen = enabled
        if chosen.contains(item.tag) {
            guard chosen.count > 1 else { NSSound.beep(); return }
            chosen.removeAll { $0 == item.tag }
        } else { chosen.append(item.tag) }
        enabled = chosen
        updateOrder()
        item.state = chosen.contains(item.tag) ? .on : .off
        renderTitle()
    }
    @objc func speed(_ item: NSMenuItem) {
        defaults.set([1,3,5,10][item.tag],forKey:"seconds")
        item.menu?.items.forEach { $0.state = $0 === item ? .on : .off }
        schedule()
    }
    @objc func wake() {
        previous = nil
        drive = nil
        lastSlow = -Double.infinity
        nextHealth = 0
        panel.history.removeAll()
        refresh()
    }
    private func schedule() {
        timer?.invalidate()
        let clock = Timer(timeInterval: Double(interval), repeats:true) { [weak self] _ in self?.refresh() }
        clock.tolerance = Double(interval)*0.1
        RunLoop.main.add(clock,forMode:.common)
        timer = clock
    }
    private var titles = [String]()
    private func renderTitle() {
        let icons = defaults.bool(forKey:"icons")
        let keys = ["◉","▤","↓","↑","♨","⇣","⇡","⇄"]
        let values = enabled.map { i -> String in
            if !icons { return titles[i] }
            let value = titles[i].drop(while: { !$0.isNumber && $0 != "—" })
            return keys[i]+String(value)
        }
        let title = values.joined(separator:"  ")
        guard let button = status.button else { return }
        button.setAccessibilityLabel("MenuLite " + title)
        panel.warn = defaults.bool(forKey:"warn")
        panel.needsDisplay = true
        let cpuColor = Palette.color(panel.theme,cpu:cpuLoad,warn:panel.warn)
        var color = cpuColor
        if enabled.contains(7), let swapColor = panel.swapColor,
           !panel.warn || (cpuLoad ?? 0) < 75 || swapColor == .systemRed {
            color = swapColor
        }
        let size = CGFloat(min(15,max(10,defaults.integer(forKey:"font"))))
        button.font = .monospacedDigitSystemFont(ofSize:size,weight:.medium)
        if compact || graph || color != nil {
            button.title = ""
            button.image = barImage(values,compact:compact,graph:graph,history:panel.history,color:color,size:size)
        } else {
            button.image = nil
            if button.title != title { button.title = title }
        }
    }
    private func refresh() {
        let sample = Sample.capture()
        let delta = sample.delta(previous)
        cpuLoad = delta.cpu
        previous = sample
        refreshHealth()
        if processTimer != nil {
            batteryStats = BatteryDetails.capture()
            updateHardware()
        }
        if sample.time-lastSlow >= 30 {
            let reading = batteryReading()
            power = batteryLabel(reading) ?? "—"
            unpluggedPercent = reading?.ac == false ? reading?.level : nil
            checkUpdate(manual:false)
            storage = disk() ?? "—"
            lastSlow = sample.time
        }
        let thermal = Thermal.current()
        let temp = thermal?.summary.cpu_max.map { String(format:"%.0f°C",$0) } ?? "—"
        let ssd = thermal?.summary.ssd.map { String(format:"%.0f°C",$0) } ?? "—"
        let fans = thermal?.fans.compactMap { $0.actual.map { String(format:"%.0f",$0) } } ?? []
        let cpu = delta.cpu.map { String(format:"%.0f%%",$0) } ?? "—"
        let mem = sample.memory.map { String(format:"%.1f",$0) } ?? "—"
        let down = rate(delta.down), up = rate(delta.up)
        let current = DriveSample.capture()
        let io = current.rates(after:drive)
        drive = current
        timeline.append(Observation(timestamp:Date().timeIntervalSince1970,
            values:[delta.cpu,sample.memory,delta.down,delta.up,io.0,io.1]))
        let alert = SwapAlert(used:sample.swapGiB,limit:defaults.integer(forKey:"swapLimit"))
        let colors: [NSColor?] = [nil,.systemYellow,.systemOrange,.systemRed]
        panel.swapColor = colors[alert.severity]
        evaluate(thermal?.summary.cpu_max,swap:alert,at:sample.time)
        let read = rate(io.0), write = rate(io.1)
        let swap = sample.swap
        titles = ["CPU "+cpu,"RAM "+mem+"G","↓"+down,"↑"+up,temp,"R "+read,"W "+write,"Swap "+swap.compact]
        if let value = delta.cpu {
            panel.history.append(value)
            if panel.history.count > 40 { panel.history.removeFirst() }
        }
        renderTitle()
        panel.rows = [
            ("CPU",cpu),
            (t("内存估算","Memory est."),mem + " / " + String(format:"%.0f GiB",Double(sample.metrics.total)/1073741824)),
            (fields[7],swap.detail),
            (t("下载","Download"),down), (t("上传","Upload"),up),
            (fields[5],read),(fields[6],write),
            (t("可用磁盘","Disk free"),storage), (t("电池","Battery"),power),
            (t("最热核心","Hottest core"),temp), ("SSD",ssd),
            (t("风扇","Fans"),fans.isEmpty ? "—" : fans.joined(separator:" / ")+" RPM")]
        panel.needsDisplay = true
    }
}

// Finder can launch copies from different volumes. Keep a single status item.
if !CommandLine.arguments.contains("--replacing-running-version"),
   let id = Bundle.main.bundleIdentifier,
   NSRunningApplication.runningApplications(withBundleIdentifier:id).contains(where: {
       $0.processIdentifier != getpid() && !$0.isTerminated
   }) {
    DistributedNotificationCenter.default().postNotificationName(
        Notification.Name("io.github.0x01111.MenuLite.show"),object:nil,userInfo:nil,deliverImmediately:true)
    exit(0)
}
let app = NSApplication.shared
let delegate = MenuLite()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
