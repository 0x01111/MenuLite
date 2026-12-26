import SwiftUI

extension MonitorWindow {
    var history: some View {
        VStack {
            HStack {
                Text(t("仅保留本次运行最近一小时","Last hour of this session")).foregroundColor(.secondary)
                Spacer()
                Picker("",selection:$range) {
                    ForEach([5,15,60],id:\.self) { Text("\($0) min").tag($0) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:195)
            }
            HStack {
                chart("CPU",0,.teal,nil)
                chart(t("内存估算","Memory estimate"),1,.indigo,nil)
            }
            HStack {
                chart(t("网络 ↓ / ↑","Network ↓ / ↑"),2,.blue,3)
                chart(t("磁盘 读 / 写","Disk R / W"),4,.purple,5)
            }
            Text(t("橙色为上传或写入 · 断线表示无有效采样","Orange shows upload or writes · gaps indicate missing samples"))
                .font(.caption).foregroundColor(.secondary)
        }
    }
    private func chart(_ title:String,_ key:Int,_ color:Color,_ extra:Int?) -> some View {
        let end = Date().timeIntervalSince1970
        let span = Double(range*60)
        let list = model.points.filter { $0.timestamp >= end-span }
        var keys: [Int] = [key]
        if let other = extra { keys.append(other) }
        var ceiling = key == 0 ? 100.0 : 1.0
        for item in list {
            for index in keys { ceiling = max(ceiling,item.values[index] ?? 0) }
        }
        let current: Double? = list.last?.values[key]
        var value = "—"
        var scale = "100%"
        if key == 0 {
            if let v = current { value = String(format:"%.1f%%",v) }
        } else if key == 1 {
            if let v = current { value = String(format:"%.1f GiB",v) }
            scale = String(format:"%.1f GiB",ceiling)
        } else {
            let secondary: Double? = list.last?.values[key+1]
            value = rate(current) + " / " + rate(secondary)
            scale = rate(ceiling)
        }
        return VStack(alignment:.leading) {
            HStack { Text(title).bold(); Spacer(); Text(value).monospacedDigit() }
            Plot(end:end,span:span,list:list,keys:keys,ceiling:ceiling,color:color).frame(minHeight:80)
            HStack {
                Text("−\(range) min")
                Spacer()
                Text(t("上限 ","Scale ") + scale)
                Spacer()
                Text(t("现在","Now"))
            }.font(.caption).foregroundColor(.secondary)
        }.padding(14).background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:12))
    }

}
private struct Plot: View {
    let end: Double
    let span: Double
    let list: [Observation]
    let keys: [Int]
    let ceiling: Double
    let color: Color
    var body: some View {
            Canvas { context,size in
                for y in [0.0,0.5,1.0] {
                    context.fill(Path(CGRect(x:0,y:y*(size.height-1),width:size.width,height:1)),with:.color(.secondary.opacity(0.16)))
                }
                for i in keys {
                    var path = Path()
                    var last: Double?
                    var dot: CGPoint?
                    for point in list {
                        guard let v = point.values[i] else { last = nil; continue }
                        let x = CGFloat(1-(end-point.timestamp)/span)*(size.width-4)+2
                        let y = 2 + CGFloat(1-v/ceiling)*(size.height-4)
                        let p = CGPoint(x:x,y:y)
                        if let prior = last, point.timestamp-prior < 25 { path.addLine(to:p) } else { path.move(to:p) }
                        last = point.timestamp
                        dot = p
                    }
                    let ink:Color = i == keys[0] ? color : .orange
                    context.stroke(path,with:.color(ink),lineWidth:1.5)
                    if let p = dot { context.fill(Path(ellipseIn:CGRect(x:p.x-2,y:p.y-2,width:4,height:4)),with:.color(ink)) }
                }
            }
    }
}
