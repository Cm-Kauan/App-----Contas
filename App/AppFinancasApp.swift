import FinancasCore
import SwiftUI

@main
struct AppFinancasApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 64)).foregroundStyle(.green)
                Text("Olá!").font(.largeTitle.bold())
                Text("\(AppInfo.nome) está instalado.")
                Text("Teste: \(Dinheiro.formatar(123_456))").foregroundStyle(.secondary)
            }
        }
    }
}
