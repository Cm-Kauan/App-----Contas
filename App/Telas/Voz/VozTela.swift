import FinancasCore
import SwiftUI

/// Gravar -> transcrever -> separar -> revisar. Nada é gravado no banco antes de "Lançar itens".
struct VozTela: View {
    private enum Etapa {
        case preparando
        case gravando
        case processando(String)
        case revisao(texto: String, itens: [LancamentoInterpretado], nota: String)
        case falha(String)
    }

    @Environment(Loja.self) private var loja
    @Environment(\.dismiss) private var fechar
    let pedido: PedidoDeVoz
    @State private var etapa = Etapa.preparando
    @State private var gravador = GravadorDeVoz()
    @State private var trabalho: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Group {
                switch etapa {
                case .preparando: ProgressView("Preparando...")
                case .gravando: gravacao
                case .processando(let aviso): ProgressView(aviso).multilineTextAlignment(.center)
                case .revisao(let texto, let itens, let nota):
                    RevisaoDoLote(texto: texto, itens: itens, nota: nota, gravarDeNovo: gravar)
                case .falha(let motivo): falha(motivo)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Cor.fundo)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { fechar() } } }
        }
        .tint(Cor.destaque)
        .avisoDeErro(naFolha: true)
        .interactiveDismissDisabled()
        .onAppear {
            guard trabalho == nil else { return }
            switch pedido {
            case .gravar: gravar()
            case .texto(let t): trabalho = Task { await entender(t, noAparelho: nil) }
            }
        }
        .onDisappear {
            trabalho?.cancel()
            gravador.cancelar()
        }
        .onChange(of: gravador.parouSozinho) { _, parou in if parou { terminar() } }
    }

    private var gravacao: some View {
        VStack(spacing: 28) {
            Spacer()
            Text("Pode falar").font(.title2.bold())
            Text("Ex.: “Gastei 50 reais no mercado e recebi 80 de um freelance”")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            Onda(niveis: gravador.niveis).frame(height: 90)
            Text(Duration.seconds(gravador.segundos).formatted(.time(pattern: .minuteSecond)))
                .font(.title.monospacedDigit())
                .accessibilityLabel("Tempo de gravação: \(Int(gravador.segundos)) segundos")
            Spacer()
            Button(action: terminar) {
                Label("Terminei", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).foregroundStyle(Cor.sobreDestaque)
            Button("Cancelar gravação", role: .cancel) { fechar() }
        }
        .padding(24)
    }

    private func falha(_ motivo: String) -> some View {
        ContentUnavailableView {
            Label("Não deu para entender", systemImage: "waveform.badge.exclamationmark")
        } description: {
            Text(motivo)
        } actions: {
            Button("Tentar de novo", action: gravar).buttonStyle(.borderedProminent).foregroundStyle(Cor.sobreDestaque)
            Button("Escrever os itens") { etapa = .revisao(texto: "", itens: [], nota: "") }
        }
    }

    private func gravar() {
        trabalho?.cancel()
        gravador.cancelar()
        let novo = GravadorDeVoz()
        gravador = novo
        etapa = .preparando
        trabalho = Task {
            do {
                try await novo.comecar()
                guard !Task.isCancelled else { return novo.cancelar() }
                etapa = .gravando
                await Transcritor.prepararIdioma()
            } catch is CancellationError {
                novo.cancelar()
            } catch {
                novo.cancelar()
                if !Task.isCancelled { etapa = .falha(error.localizedDescription) }
            }
        }
    }

    private func terminar() {
        guard case .gravando = etapa else { return }
        guard let arquivo = gravador.terminar() else { return }
        etapa = .processando("Transcrevendo sua fala...\nNa primeira vez, o iPhone pode baixar o idioma.")
        trabalho?.cancel()
        trabalho = Task {
            defer { try? FileManager.default.removeItem(at: arquivo) }
            do {
                let fala = try await Transcritor.transcrever(arquivo)
                try Task.checkCancellation()
                await entender(fala.texto, noAparelho: fala.noAparelho)
            } catch {
                if !Task.isCancelled { etapa = .falha(error.localizedDescription) }
            }
        }
    }

    private func entender(_ texto: String, noAparelho: Bool?) async {
        etapa = .processando("Separando os lançamentos...")
        let r = await ExtratorDeLancamentos.extrair(texto, categorias: loja.dados.categorias)
        guard !Task.isCancelled else { return }
        var notas = [r.usouIA ? "Separado pela IA do iPhone, com valores conferidos." : "Separado pelas regras do app."]
        if noAparelho == true { notas.insert("Transcrito no aparelho.", at: 0) }
        if noAparelho == false { notas.insert("Transcrito pelo serviço de fala da Apple, pela internet.", at: 0) }
        etapa = .revisao(texto: texto, itens: r.itens, nota: notas.joined(separator: " "))
    }
}

/// Barras que acompanham o volume da voz.
private struct Onda: View {
    let niveis: [Double]
    @Environment(\.accessibilityReduceMotion) private var menosMovimento

    var body: some View {
        GeometryReader { g in
            HStack(spacing: 4) {
                ForEach(Array(niveis.enumerated()), id: \.offset) { _, n in
                    Capsule().fill(Cor.destaque).frame(maxWidth: .infinity).frame(height: max(6, g.size.height * n))
                }
            }
            .frame(maxHeight: .infinity)
        }
        .animation(menosMovimento ? nil : .linear(duration: 0.08), value: niveis)
        .accessibilityHidden(true)
    }
}

/// "Entendi 3 lançamentos": conferir, editar, remover, adicionar e só então lançar.
struct RevisaoDoLote: View {
    @Environment(Loja.self) private var loja
    @Environment(Navegador.self) private var navegador
    @Environment(\.dismiss) private var fechar
    let texto: String
    let nota: String
    let gravarDeNovo: () -> Void
    @State private var itens: [LancamentoInterpretado]
    @State private var cartao: UUID?
    @State private var editando: Edicao<LancamentoInterpretado>?

    init(texto: String, itens: [LancamentoInterpretado], nota: String, gravarDeNovo: @escaping () -> Void) {
        self.texto = texto
        self.nota = nota
        self.gravarDeNovo = gravarDeNovo
        _itens = State(initialValue: itens)
    }

    private var temCredito: Bool { itens.contains { $0.tipo == .gasto && $0.forma == .credito } }

    var body: some View {
        List {
            Group {
                if !texto.isEmpty {
                    Section("Você disse") { Text("“\(texto)”").italic() }
                }
                Section {
                    if itens.isEmpty {
                        Text("Nenhum valor encontrado. Diga o valor de cada item, como “20 reais de uber”, ou toque em Adicionar item.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(itens) { linha($0) }
                        .onDelete { itens.remove(atOffsets: $0) }
                    Button("Adicionar item", systemImage: "plus") {
                        editando = Edicao(LancamentoInterpretado(tipo: .gasto, nome: "", valor: 0), novo: true)
                    }
                } header: {
                    Text(titulo).font(.title3.bold()).foregroundStyle(.primary).textCase(nil)
                } footer: {
                    Text(nota)
                }
                if temCredito { secaoDoCartao }
                Section {
                    LabeledContent("Saldo do lote") {
                        Text(Dinheiro.formatar(itens.saldoDoLote)).font(.headline).monospacedDigit()
                            .foregroundStyle(itens.saldoDoLote < 0 ? Cor.saida : Cor.entrada)
                    }
                }
            }
            .listRowBackground(Cor.cartao)
        }
        .listaDoApp()
        .navigationTitle("Revisar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button("Gravar de novo", systemImage: "mic", action: gravarDeNovo) } }
        .safeAreaInset(edge: .bottom) {
            Button(action: lancar) {
                Text(itens.count == 1 ? "Lançar item" : "Lançar itens").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).foregroundStyle(Cor.sobreDestaque)
            .disabled(itens.isEmpty)
            .padding(.horizontal, 20).padding(.bottom, 8)
        }
        .sheet(item: $editando) { e in
            LancamentoFormulario(edicao: e) { itens.salvar($0) } remover: { itens.apagar($0) }
        }
        .onAppear { if cartao == nil { cartao = loja.dados.cartoes.first?.id } }
    }

    private var titulo: String {
        switch itens.count {
        case 0: return "Não encontrei lançamentos"
        case 1: return "Entendi 1 lançamento"
        default: return "Entendi \(itens.count) lançamentos"
        }
    }

    private var secaoDoCartao: some View {
        Section {
            if loja.dados.cartoes.isEmpty {
                Text("Nenhum cartão cadastrado: os itens no crédito entram como gastos do mês, à vista.").foregroundStyle(.secondary)
            } else {
                Picker("Cartão das compras no crédito", selection: $cartao) {
                    ForEach(loja.dados.cartoes) { Text($0.apelido).tag(Optional($0.id)) }
                }
            }
        }
    }

    private func linha(_ i: LancamentoInterpretado) -> some View {
        let categoria = loja.dados.categoria(i.categoria)
        let (icone, cor): (String, Color) = switch i.tipo {
        case .gasto: (categoria.icone, Cor.porNome(categoria.cor))
        case .entrada: ("arrow.down", Cor.entrada)
        case .investimento: ("chart.line.uptrend.xyaxis", Cor.porNome("verde"))
        }
        var detalhes = [i.tipo.nome]
        if i.tipo == .gasto {
            detalhes.append(categoria.nome)
            detalhes.append(i.parcelas > 1 ? "\(i.forma.nome) em \(i.parcelas)x" : i.forma.nome)
        }
        if i.diasAtras > 0 { detalhes.append(Dia.hoje.somando(dias: -i.diasAtras).textoCurto) }
        return LinhaDeLista(icone: icone, cor: cor, titulo: i.nome, detalhe: detalhes.joined(separator: " · "),
                            valor: Dinheiro.formatar(i.tipo == .entrada ? i.valor : -i.valor),
                            corDoValor: i.tipo == .entrada ? Cor.entrada : Cor.saida,
                            editar: { editando = Edicao(i, novo: false) }) {
            Button("Remover \(i.nome)", systemImage: "trash") { itens.apagar(i.id) }
                .labelStyle(.iconOnly).buttonStyle(.borderless).foregroundStyle(.secondary).frame(minWidth: 44, minHeight: 32)
        }
    }

    private func lancar() {
        guard loja.alterar({ $0.lancar(itens, hoje: .hoje, cartao: cartao) }) else { return }
        navegador.mes = Dia.hoje.mesAno
        fechar()
    }
}

struct LancamentoFormulario: View {
    @Environment(Loja.self) private var loja
    let novo: Bool
    let guardar: (LancamentoInterpretado) -> Void
    let remover: (UUID) -> Void
    @State private var item: LancamentoInterpretado

    init(edicao: Edicao<LancamentoInterpretado>, guardar: @escaping (LancamentoInterpretado) -> Void, remover: @escaping (UUID) -> Void) {
        novo = edicao.novo
        self.guardar = guardar
        self.remover = remover
        _item = State(initialValue: edicao.item)
    }

    var body: some View {
        Formulario(titulo: novo ? "Novo item" : "Editar item",
                   podeSalvar: !item.nome.semEspacosNasPontas.isEmpty && item.valor > 0,
                   salvar: {
                       item.nome = item.nome.semEspacosNasPontas
                       if item.forma != .credito || item.tipo != .gasto { item.parcelas = 1 }
                       guardar(item)
                       return true
                   },
                   apagar: novo ? nil : { remover(item.id); return true }) {
            Section {
                Picker("Tipo", selection: $item.tipo) {
                    ForEach(TipoLancamento.allCases, id: \.self) { Text($0.nome).tag($0) }
                }
                .pickerStyle(.segmented)
                TextField("Nome", text: $item.nome)
                CampoDinheiro(titulo: item.parcelas > 1 ? "Valor total" : "Valor", centavos: $item.valor)
                DatePicker("Data", selection: Binding(
                    get: { Dia.hoje.somando(dias: -item.diasAtras).data() },
                    set: { nova in item.diasAtras = max(0, Calendar.gregorianoLocal.dateComponents([.day], from: Dia(nova).data(), to: Dia.hoje.data()).day ?? 0) }),
                    in: ...Dia.hoje.data(hora: 23, minuto: 59), displayedComponents: .date)
            }
            if item.tipo == .gasto {
                Section {
                    SeletorDeCategoria(categoria: $item.categoria)
                    Picker("Forma de pagamento", selection: $item.forma) {
                        ForEach(FormaPagamento.allCases, id: \.self) { Text($0.nome).tag($0) }
                    }
                    if item.forma == .credito {
                        Stepper(item.parcelas == 1 ? "À vista" : "\(item.parcelas) parcelas", value: $item.parcelas, in: 1...Cartao.maximoDeParcelas)
                    }
                }
            }
        }
    }
}
