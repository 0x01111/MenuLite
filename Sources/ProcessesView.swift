import SwiftUI

extension MonitorWindow {
    var ranked: [AppLoad] {
        func metric(_ row: AppLoad) -> Double {
            if sort == 0 { return row.cpu ?? -1 }
            if sort == 1 { return Double(row.rss) }
            return Double(row.tcp ?? -1)
        }
        var rows: [AppLoad] = model.rows
        if sort == 2 { rows.removeAll { ($0.tcp ?? 0) < 1 } }
        rows.sort { (a:AppLoad,b:AppLoad) -> Bool in
            let x = metric(a)
            let y = metric(b)
            if x == y { return a.id < b.id }
            return x > y
        }
        return rows
    }
    private func line(_ row:AppLoad) -> some View {
        let cpuText = row.cpu.map { String(format:"%.1f%%",$0) } ?? "—"
        let tcpText = row.tcp.map { String($0) } ?? "—"
        let texts = [String(row.count),cpuText,String(row.rss/1048576),tcpText]
        return HStack {
            Text(row.name).lineLimit(1).help(row.id)
            Spacer()
            ForEach(0..<4,id:\.self) { i in Text(texts[i]).frame(width:78,alignment:.trailing) }
        }.monospacedDigit().padding(10).background(Color.primary.opacity(0.04),in:RoundedRectangle(cornerRadius:6))
    }
    var processes: some View {
        VStack {
            HStack {
                Text(t("应用及后台进程","Apps and background processes")).bold()
                Spacer()
                Picker(t("排序","Sort"),selection:$sort) {
                    Text("CPU").tag(0); Text("RSS").tag(1); Text("TCP").tag(2)
                }.pickerStyle(.segmented).frame(width:235)
            }
            HStack {
                Text(t("名称","Name")); Spacer()
                ForEach([t("进程","Procs"),"CPU","RSS MiB","TCP"],id:\.self) { Text($0).frame(width:78,alignment:.trailing) }
            }.foregroundColor(.secondary).padding(.horizontal,10)
            ScrollView {
                LazyVStack(spacing:4) {
                    if ranked.isEmpty { Text(t("暂无匹配数据","No matching samples")).padding() }
                    ForEach(ranked) { row in
                        line(row)
                    }
                }
            }
            Text(t("单核 100% · RSS 含共享页 · TCP 为可读的已建立连接描述符数","100% per core · RSS includes shared pages · TCP counts readable established descriptors")).font(.caption).foregroundColor(.secondary)
        }
    }
}
