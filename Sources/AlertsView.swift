import SwiftUI

extension MonitorWindow {
    var alertsView: some View {
        VStack(alignment:.leading,spacing:15) {
            Toggle(t("允许发送系统通知","Enable system notifications"),isOn:$alerts)
                .onChange(of:alerts) { model.notifications($0) }
            Group {
                Stepper(t("整机 CPU 持续 30 秒","CPU for 30 seconds") + " ≥ \(cpu)%",value:$cpu,in:50...100,step:5)
                Stepper(t("最热核心持续 30 秒","Hottest core for 30 seconds") + " ≥ \(temp) °C",value:$temp,in:60...105,step:5)
                Stepper(t("电池供电时电量","Battery while unplugged") + " ≤ \(low)%",value:$low,in:5...40,step:5)
                Stepper(t("Swap 已用量持续 30 秒","Swap used for 30 seconds") + " ≥ \(swapLimit) GiB",value:$swapLimit,in:1...64)
                Toggle(t("仅在内存压力较高时发送 Swap 通知","Only notify about swap under elevated memory pressure"),isOn:$swapPressure)
            }.disabled(!alerts)
            Text(t("温度需要 SmartFan。每类提醒最短间隔 15 分钟。","Temperature requires SmartFan. Each alert is limited to once per 15 minutes.")).foregroundColor(.secondary)
            Divider()
            Toggle(t("每天自动检查 GitHub 更新","Check GitHub daily for updates"),isOn:$updates)
            Text(t("检查更新只访问 GitHub，不上传监控数据。安装前先确认并验证签名。","Update checks contact GitHub without sending metrics. Installation requires confirmation and signature verification.")).foregroundColor(.secondary)
            Button(t("立即检查更新","Check for updates")) { model.check() }
            Text(model.note).foregroundColor(.secondary)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}


