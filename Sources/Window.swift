import SwiftUI

final class Dashboard: ObservableObject {
    @Published var points = [Observation]()
    @Published var rows = [AppLoad]()
    @Published var fields = [Int]()
    @Published var tab = 0
    @Published var note = ""
    @Published var language = UserDefaults.standard.string(forKey: "language") ?? "auto"
    var names = [String]()
    var apply: ([Int]) -> Void = { _ in }
    var applyLanguage: (String) -> Void = { _ in }
    var history: () -> [Observation] = { [] }
    var notifications: (Bool) -> Void = { _ in }
    var check: () -> Void = {}
    var frame: ProcessSample?
    var request = 0
    var busy = false
    func stop() {
        request += 1
        frame = nil
        rows = []
        points = []
    }
    func refresh() {
        if tab == 0 { points = history() }
        guard tab == 1, !busy else { return }
        let token = request, old = frame
        busy = true
        DispatchQueue.global(qos:.utility).async {
            let current = ProcessSample.capture()
            let result = appLoads(current,previous:old)
            DispatchQueue.main.async {
                self.busy = false
                guard self.request == token else { return }
                self.frame = current
                self.rows = result
            }
        }
    }
}

struct MonitorWindow: View {
    @ObservedObject var model: Dashboard
    @State var range = 15
    @State var sort = 0
    @AppStorage("font") var fontSize = 12
    @AppStorage("icons") var icons = false
    @AppStorage("alerts") var alerts = false
    @AppStorage("updates") var updates = false
    @AppStorage("cpuLimit") var cpu = 90
    @AppStorage("tempLimit") var temp = 90
    @AppStorage("swapLimit") var swapLimit = 4
    @AppStorage("swapPressure") var swapPressure = true
    @AppStorage("lowLimit") var low = 15
    var tabs: [String] { [t("历史趋势","History"), t("应用与连接","Apps & TCP"), t("菜单栏","Menu bar"), t("通知与更新","Alerts & updates")] }

    var body: some View {
        VStack(spacing:16) {
            HStack {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:40,height:40)
                VStack(alignment:.leading) {
                    Text("MenuLite").font(.title2.bold())
                    Text("v1.0.0").font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Picker("",selection:$model.language) {
                    Text(t("自动","Auto")).tag("auto")
                    Text("EN").tag("en")
                    Text("中文").tag("zh")
                }.labelsHidden().pickerStyle(.menu).frame(width:76)
                .help(t("切换语言","Switch language"))
                .onChange(of:model.language) { model.applyLanguage($0) }
                Picker("",selection:$model.tab) {
                    ForEach(0..<4,id:\.self) { i in Text(tabs[i]).tag(i) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:440)
            }
            Divider()
            switch model.tab {
            case 0: history
            case 1: processes
            case 2: layout
            default: alertsView
            }
            Spacer(minLength:0)
        }.padding(22).frame(minWidth:740,minHeight:530)
        .onAppear { model.refresh() }
        .onChange(of:model.tab) { _ in model.stop(); model.refresh() }
        .onReceive(Timer.publish(every:3,on:.main,in:.common).autoconnect()) { _ in model.refresh() }
    }

}
