import FinancasCore
import SwiftUI

struct Raiz: View {
    @Environment(Loja.self) private var loja
    @Environment(Cadeado.self) private var cadeado
    @Environment(Navegador.self) private var navegador
    @Environment(\.scenePhase) private var fase
    @AppStorage(Avisos.chaveVencimentos) private var avisarVencimentos = false
    @AppStorage(Avisos.chaveBackup) private var lembrarBackup = false

    /// Quando qualquer parte muda, as notificações são reagendadas.
    private struct PedidoDeAgenda: Equatable {
        let dados: DadosFinanceiros
        let vencimentos: Bool
        let backup: Bool
    }

    var body: some View {
        @Bindable var navegador = navegador
        VStack(spacing: 0) {
            Cabecalho()
            if navegador.area == .financeiro {
                TabView(selection: $navegador.aba) {
                    Tab("Resumo", systemImage: "chart.pie", value: Aba.resumo) { ResumoTela() }
                    Tab("Entradas", systemImage: "arrow.down.circle", value: Aba.entradas) { EntradasTela() }
                    Tab("Contas", systemImage: "calendar", value: Aba.contas) { ContasTela() }
                    Tab("Gastos", systemImage: "cart", value: Aba.gastos) { GastosTela() }
                    Tab("Mais", systemImage: "ellipsis.circle", value: Aba.mais) { MaisTela() }
                }
            } else {
                TarefasTela()
            }
        }
        .background(Cor.fundo)
        .sheet(item: $navegador.voz) { VozTela(pedido: $0) }
        .avisoDeErro(naFolha: false)
        #if targetEnvironment(simulator)
        .sheet(isPresented: .constant(Demonstracao.argumento("tela") != nil)) {
            Demonstracao.telaExtra(Demonstracao.argumento("tela") ?? "")
        }
        #endif
        .onChange(of: navegador.gravarQuandoPuder && !cadeado.bloqueado, initial: true) { _, podeGravar in
            guard podeGravar else { return }
            navegador.gravarQuandoPuder = false
            if navegador.voz == nil { navegador.voz = .gravar }
        }
        .onChange(of: fase, initial: true) { _, nova in
            if nova == .active { ContasAutomaticas.preparar(loja) }
            if nova == .background { Task { await BackupAutomatico.salvar(loja) } }
        }
        .task(id: PedidoDeAgenda(dados: loja.dados, vencimentos: avisarVencimentos, backup: lembrarBackup)) {
            // Espera um instante para juntar várias mudanças seguidas em um único agendamento.
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { await Avisos.reagendar(loja.dados) }
        }
    }
}

/// Topo fixo: área, ajustes e, no Financeiro, o seletor de mês.
struct Cabecalho: View {
    @Environment(Navegador.self) private var navegador
    @State private var ajustes = false

    var body: some View {
        @Bindable var navegador = navegador
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                Picker("Área", selection: $navegador.area) {
                    ForEach(Area.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                BotaoDoSino()
                Button("Ajustes", systemImage: "gearshape") { ajustes = true }
                    .labelStyle(.iconOnly).font(.title3)
            }
            if navegador.area == .financeiro { SeletorDeMes(mes: $navegador.mes) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Cor.fundo)
        .sheet(isPresented: $ajustes) { AjustesTela() }
    }
}

/// "2026 ▾   Agosto | Setembro | Outubro"
struct SeletorDeMes: View {
    @Binding var mes: MesAno
    @Environment(\.dynamicTypeSize) private var tamanho

    var body: some View {
        HStack(spacing: 6) {
            Menu {
                Picker("Ano", selection: Binding(get: { mes.ano }, set: { mes = MesAno(ano: $0, mes: mes.mes) })) {
                    ForEach((mes.ano - 5)...(mes.ano + 5), id: \.self) { Text(String($0)).tag($0) }
                }
                Button("Ir para o mês atual", systemImage: "calendar") { mes = Dia.hoje.mesAno }
            } label: {
                Label(String(mes.ano), systemImage: "chevron.down")
                    .labelStyle(AnoComSeta()).font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(Cor.cartao, in: .capsule)
            }
            .accessibilityLabel("Ano \(String(mes.ano))")

            vizinho(mes.anterior, dica: "Mês anterior")
            Menu {
                Picker("Mês", selection: Binding(get: { mes.mes }, set: { mes = MesAno(ano: mes.ano, mes: $0) })) {
                    ForEach(1...12, id: \.self) { Text(MesAno.nomes[$0 - 1]).tag($0) }
                }
            } label: {
                Text(mes.nome).font(.headline).lineLimit(1).minimumScaleFactor(0.6)
                    .foregroundStyle(Cor.sobreDestaque)
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(Cor.destaque, in: .capsule)
            }
            .accessibilityLabel("Mês escolhido: \(mes.nomeComAno)")
            vizinho(mes.proximo, dica: "Próximo mês")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func vizinho(_ outro: MesAno, dica: String) -> some View {
        Button { mes = outro } label: {
            Group {
                // Com letras muito grandes não cabem três nomes: os vizinhos viram setas.
                if tamanho.isAccessibilitySize { Image(systemName: outro < mes ? "chevron.left" : "chevron.right") }
                else { Text(outro.nome).lineLimit(1).minimumScaleFactor(0.6) }
            }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: tamanho.isAccessibilitySize ? 44 : .infinity).padding(.vertical, 8).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(dica): \(outro.nomeComAno)")
    }

    private struct AnoComSeta: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 4) { configuration.title; configuration.icon.imageScale(.small) }
        }
    }
}
