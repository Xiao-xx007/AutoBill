import AutoBillCore
import SwiftUI

/// M0 空壳界面，M1 起替换为正式界面。
struct ContentView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "yensign.circle")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
            Text("AutoBill")
                .font(.title.bold())
            Text("¥" + Money.format(cents: 0))
                .font(.title2)
            Text("安装成功，功能开发中")
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}
