import FinancasCore
import SwiftUI

struct BotaoDoSino: View {
    @Environment(Loja.self) private var loja
    @State private var aberto = false

    var body: some View {
        let quantidade = loja.dados.alertas(hoje: .hoje).count
        Button { aberto = true } label: {
            Image(systemName: quantidade > 0 ? "bell.badge.fill" : "bell").font(.title3)
                .symbolRenderingMode(quantidade > 0 ? .multicolor : .monochrome)
                .frame(minWidth: 32, minHeight: 36)
        }
        .accessibilityLabel(quantidade == 0 ? "Avisos: nenhum" : "Avisos: \(quantidade)")
        .sheet(isPresented: $aberto) { AlertasTela() }
    }
}

/// O que o sino mostra: atrasados, próximos 7 dias e limites perto do fim.
struct AlertasTela: View {
    @Environment(Loja.self) private var loja
    @Environment(\.dismiss) private var fechar

    var body: some View {
        let alertas = loja.dados.alertas(hoje: .hoje)
        NavigationStack {
            List {
                if alertas.isEmpty {
                    ListaVazia(icone: "bell", titulo: "Tudo em dia", explicacao: "Vencimentos dos próximos 7 dias, itens atrasados e limites aparecem aqui.")
                }
                Group {
                    Section { ForEach(alertas) { linha($0) } }
                    PreferenciasDeAvisos()
                }
                .listRowBackground(Cor.cartao)
            }
            .listaDoApp()
            .navigationTitle("Avisos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fechar") { fechar() } } }
        }
        .tint(Cor.destaque)
        .avisoDeErro(naFolha: true)
    }

    private func linha(_ a: Alerta) -> some View {
        let icone = switch a.tipo {
        case .conta: "calendar"
        case .fatura: "creditcard"
        case .entrada: "arrow.down"
        case .limite: "gauge.with.needle"
        case .tarefa: "checklist"
        }
        return HStack(spacing: 12) {
            IconeRedondo(icone: icone, cor: a.urgente ? Cor.saida : a.tipo == .limite ? Cor.alerta : Cor.destaque)
            VStack(alignment: .leading, spacing: 2) {
                Text(a.titulo).font(.body.weight(.medium))
                Text(a.detalhe).font(.caption).foregroundStyle(a.urgente ? Cor.saida : .secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Chaves de notificação, usadas no sino e nos Ajustes.
struct PreferenciasDeAvisos: View {
    @AppStorage(Avisos.chaveVencimentos) private var vencimentos = false
    @AppStorage(Avisos.chaveBackup) private var backup = false
    @State private var semPermissao = false

    var body: some View {
        Section {
            Toggle("Avisar no dia do vencimento, às 9h", isOn: ligar($vencimentos))
            Toggle("Lembrar do backup todo domingo", isOn: ligar($backup))
        } header: {
            Text("Notificações")
        } footer: {
            Text(semPermissao
                ? "As notificações estão desligadas no iPhone. Libere em Ajustes do iPhone > Apps > \(AppInfo.nome) > Notificações."
                : "As notificações mostram só o nome da conta, nunca o valor.")
        }
    }

    private func ligar(_ chave: Binding<Bool>) -> Binding<Bool> {
        Binding(get: { chave.wrappedValue }, set: { novo in
            guard novo else {
                chave.wrappedValue = false
                return
            }
            Task {
                let liberado = await Avisos.pedirPermissao()
                chave.wrappedValue = liberado
                semPermissao = !liberado
            }
        })
    }
}
