import SwiftUI

extension MonitorWindow {
    var layout: some View {
        VStack(alignment:.leading,spacing:12) {
            Text(t("拖动已启用的项目以排序，在菜单栏的「菜单栏显示」中增减项目。","Drag enabled fields to reorder. Use Menu bar fields in the status menu to add or remove fields."))
            List {
                ForEach(model.fields,id:\.self) { i in
                    HStack { Image(systemName:"line.3.horizontal").foregroundColor(.secondary); Text(model.names[i]); Spacer() }.padding(6)
                }.onMove { indices,to in model.fields.move(fromOffsets:indices,toOffset:to); model.apply(model.fields) }
            }.cornerRadius(8)
            Picker(t("单行字号","Single-line font size"),selection:$fontSize) {
                ForEach(10...15,id:\.self) { Text("\($0) pt").tag($0) }
            }.frame(width:240).onChange(of:fontSize) { _ in model.apply(model.fields) }
            Toggle(t("用图标代替字段名","Use icons instead of labels"),isOn:$icons)
                .onChange(of:icons) { _ in model.apply(model.fields) }
            Text(t("双行保持 9 pt，适配菜单栏高度。","Two-line text stays at 9 pt to fit the menu bar.")).foregroundColor(.secondary)
        }
    }
}
