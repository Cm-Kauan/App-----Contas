import FinancasCore
import SwiftUI

struct TarefasTela: View {
    @Environment(Loja.self) private var loja
    @State private var editando: Edicao<Tarefa>?

    var body: some View {
        let pendentes = loja.dados.tarefas.filter { !$0.concluida }
            .sorted { ($0.dia?.codigo ?? .max, $0.titulo) < ($1.dia?.codigo ?? .max, $1.titulo) }
        let concluidas = loja.dados.tarefas.filter(\.concluida).sorted { $0.titulo < $1.titulo }

        VStack(spacing: 0) {
            HStack {
                Text("Tarefas").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: nova) { Label("Adicionar", systemImage: "plus").font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).foregroundStyle(Cor.sobreDestaque)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            List {
                if loja.dados.tarefas.isEmpty {
                    ListaVazia(icone: "checklist", titulo: "Nenhuma tarefa",
                               explicacao: "Anote pendências como “pagar o IPVA” e, se quiser, receba um lembrete.",
                               acao: ("Adicionar tarefa", nova))
                }
                if !pendentes.isEmpty { Section("A fazer") { ForEach(pendentes) { linha($0) } } }
                if !concluidas.isEmpty { Section("Concluídas") { ForEach(concluidas) { linha($0) } } }
            }
            .listaDoApp()
        }
        .background(Cor.fundo)
        .sheet(item: $editando) { TarefaFormulario(edicao: $0) }
    }

    private func linha(_ t: Tarefa) -> some View {
        HStack(spacing: 12) {
            Button {
                var mudada = t
                mudada.concluida.toggle()
                loja.alterar { $0.tarefas.salvar(mudada) }
            } label: {
                Image(systemName: t.concluida ? "checkmark.circle.fill" : "circle").font(.title2)
                    .foregroundStyle(t.concluida ? Cor.entrada : Color.secondary)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(t.concluida ? "Reabrir \(t.titulo)" : "Concluir \(t.titulo)")

            Button { editando = Edicao(t, novo: false) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.titulo).strikethrough(t.concluida).foregroundStyle(t.concluida ? Color.secondary : Color.primary)
                    if let detalhe = detalhe(t) {
                        Text(detalhe.texto).font(.caption).foregroundStyle(detalhe.atrasada ? Cor.saida : Color.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .accessibilityHint("Toque duas vezes para editar")
        }
        .buttonStyle(.borderless)
        .listRowBackground(Cor.cartao)
        .swipeActions {
            Button("Apagar", systemImage: "trash", role: .destructive) { loja.alterar { $0.tarefas.apagar(t.id) } }
        }
    }

    private func detalhe(_ t: Tarefa) -> (texto: String, atrasada: Bool)? {
        var partes = [String]()
        let atrasada = !t.concluida && (t.dia.map { $0 < .hoje } ?? false)
        if let dia = t.dia { partes.append(atrasada ? "Atrasada: era para \(dia.textoCurto)" : dia == .hoje ? "Hoje" : dia.texto) }
        if let l = t.lembrete, !t.concluida {
            partes.append("Lembrete em \(l.dia.textoCurto) às \(String(format: "%02d:%02d", l.hora, l.minuto))")
        }
        return partes.isEmpty ? nil : (partes.joined(separator: " · "), atrasada)
    }

    private func nova() { editando = Edicao(Tarefa(titulo: ""), novo: true) }
}

struct TarefaFormulario: View {
    @Environment(Loja.self) private var loja
    let novo: Bool
    @State private var item: Tarefa
    @State private var semPermissao = false

    init(edicao: Edicao<Tarefa>) {
        novo = edicao.novo
        _item = State(initialValue: edicao.item)
    }

    var body: some View {
        Formulario(titulo: novo ? "Nova tarefa" : "Editar tarefa",
                   podeSalvar: !item.titulo.semEspacosNasPontas.isEmpty,
                   salvar: {
                       item.titulo = item.titulo.semEspacosNasPontas
                       return loja.alterar { $0.tarefas.salvar(item) }
                   },
                   apagar: novo ? nil : { loja.alterar { $0.tarefas.apagar(item.id) } }) {
            Section { TextField("O que precisa ser feito?", text: $item.titulo, axis: .vertical) }
            Section {
                Toggle("Definir data", isOn: Binding(get: { item.dia != nil }, set: { item.dia = $0 ? .hoje : nil }))
                if item.dia != nil {
                    DatePicker("Data", selection: Binding(get: { item.dia ?? .hoje }, set: { item.dia = $0 }).comoData, displayedComponents: .date)
                }
            }
            Section {
                Toggle("Lembrar", isOn: Binding(get: { item.lembrete != nil }, set: { ligar($0) }))
                if item.lembrete != nil {
                    DatePicker("Quando", selection: Binding(get: { quando }, set: { mudar($0) }))
                }
            } footer: {
                if semPermissao {
                    Text("As notificações estão desligadas. Libere em Ajustes do iPhone > Apps > \(AppInfo.nome) > Notificações.").foregroundStyle(Cor.saida)
                } else if item.lembrete != nil && quando < Date() {
                    Text("Este horário já passou. Escolha outro para receber o lembrete.").foregroundStyle(Cor.alerta)
                }
            }
        }
    }

    private var quando: Date {
        item.lembrete.map { $0.dia.data(hora: $0.hora, minuto: $0.minuto) } ?? Date()
    }

    private func mudar(_ d: Date) {
        let c = Calendar.gregorianoLocal.dateComponents([.hour, .minute], from: d)
        item.lembrete = Lembrete(dia: Dia(d), hora: c.hour ?? 9, minuto: c.minute ?? 0)
    }

    private func ligar(_ ligado: Bool) {
        guard ligado else {
            item.lembrete = nil
            return
        }
        // Sugere as 9h do dia da tarefa ou, se já passou, daqui a uma hora.
        let sugestao = (item.dia ?? Dia.hoje.somando(dias: 1)).data(hora: 9)
        mudar(sugestao > Date() ? sugestao : Date().addingTimeInterval(3600))
        Task { semPermissao = !(await Avisos.pedirPermissao()) }
    }
}
