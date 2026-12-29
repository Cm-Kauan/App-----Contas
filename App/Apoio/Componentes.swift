import FinancasCore
import SwiftUI

extension Dia {
    static var hoje: Dia { Dia(Date()) }
}

extension Binding where Value == Dia {
    /// Permite usar um `Dia` direto no DatePicker.
    var comoData: Binding<Date> {
        Binding<Date>(get: { wrappedValue.data() }, set: { wrappedValue = Dia($0) })
    }
}

/// Campo de dinheiro no estilo dos apps de banco: os algarismos entram pelos centavos.
struct CampoDinheiro: View {
    let titulo: String
    @Binding var centavos: Int
    @State private var texto = ""

    var body: some View {
        LabeledContent(titulo) {
            TextField("R$ 0,00", text: $texto)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .accessibilityLabel(titulo)
        }
        .onAppear { texto = formatado(centavos) }
        .onChange(of: texto) { _, novo in
            let algarismos = String(novo.filter { $0.isASCII && $0.isNumber }.drop { $0 == "0" }.prefix(11))
            centavos = Int(algarismos) ?? 0
            let certo = formatado(centavos)
            if texto != certo { texto = certo }
        }
        .onChange(of: centavos) { _, novo in
            let certo = formatado(novo)
            if texto != certo { texto = certo }
        }
    }

    private func formatado(_ v: Int) -> String { v == 0 ? "" : Dinheiro.formatar(v) }
}

/// Cartão branco arredondado, base visual do app.
struct Cartela<Conteudo: View>: View {
    @ViewBuilder var conteudo: Conteudo

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { conteudo }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Cor.cartao, in: .rect(cornerRadius: 24))
    }
}

struct IconeRedondo: View {
    let icone: String
    let cor: Color
    @ScaledMetric(relativeTo: .body) private var lado = 38.0

    var body: some View {
        Image(systemName: icone)
            .font(.system(size: lado * 0.42, weight: .semibold))
            .foregroundStyle(cor)
            .frame(width: lado, height: lado)
            .background(cor.opacity(0.15), in: .circle)
            .accessibilityHidden(true)
    }
}

/// Situação alternada com um toque. Usa ícone e texto, além da cor.
struct BotaoSituacao: View {
    let feito: Bool
    let textoFeito: String
    let textoPendente: String
    let item: String
    let acao: () -> Void

    var body: some View {
        Button(action: acao) {
            HStack(spacing: 4) {
                Image(systemName: feito ? "checkmark.circle.fill" : "clock")
                Text(feito ? textoFeito : textoPendente)
            }
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .foregroundStyle(feito ? Cor.entrada : Cor.alerta)
                .background((feito ? Cor.entrada : Cor.alerta).opacity(0.14), in: .capsule)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(item): \(feito ? textoFeito : textoPendente)")
        .accessibilityHint("Toque duas vezes para mudar para \(feito ? textoPendente : textoFeito)")
    }
}

/// Linha padrão das listas. Com letras muito grandes, o valor passa para baixo do nome.
struct LinhaDeLista<Extra: View>: View {
    let icone: String
    let cor: Color
    let titulo: String
    let detalhe: String
    let valor: String
    var corDoValor: Color = .primary
    let editar: () -> Void
    @ViewBuilder var extra: Extra
    @Environment(\.dynamicTypeSize) private var tamanho

    var body: some View {
        let grande = tamanho.isAccessibilitySize
        let arranjo = grande
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        arranjo {
            Button(action: editar) {
                HStack(spacing: 12) {
                    IconeRedondo(icone: icone, cor: cor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(titulo).font(.body.weight(.medium)).foregroundStyle(Color.primary)
                        Text(detalhe).font(.caption).foregroundStyle(Color.secondary)
                    }
                    .multilineTextAlignment(.leading)
                    if !grande { Spacer(minLength: 4) }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(titulo), \(valor), \(detalhe)")
            .accessibilityHint("Toque duas vezes para editar")
            .accessibilityAddTraits(.isButton)

            VStack(alignment: grande ? .leading : .trailing, spacing: 6) {
                Text(valor).font(.callout.weight(.semibold)).monospacedDigit().foregroundStyle(corDoValor)
                    .accessibilityHidden(true)
                extra
            }
        }
        .padding(.vertical, 4)
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}

struct ItemDoRodape: Identifiable {
    let titulo: String
    let valor: Int
    let icone: String
    let cor: Color
    var id: String { titulo }
}

/// Totais fixos no pé das listas.
struct Rodape: View {
    let itens: [ItemDoRodape]
    @Environment(\.dynamicTypeSize) private var tamanho

    var body: some View {
        // Com letras muito grandes, uma linha por total, para não cobrir a lista.
        let grande = tamanho.isAccessibilitySize
        let arranjo = grande ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 8))
        let interno = grande ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
        arranjo {
            ForEach(itens) { item in
                interno {
                    Label(item.titulo, systemImage: item.icone).font(.caption).foregroundStyle(item.cor)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if grande { Spacer(minLength: 0) }
                    Text(Dinheiro.formatar(item.valor)).font(.subheadline.weight(.bold)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(14)
        .background(Cor.cartao, in: .rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

/// Título da lista, botão de adicionar e busca.
struct TopoDaLista: View {
    let titulo: String
    let adicionar: () -> Void
    @Binding var busca: String

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(titulo).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: adicionar) { Label("Adicionar", systemImage: "plus").font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(Cor.destaque)
                    .foregroundStyle(Cor.sobreDestaque)
            }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Buscar pelo nome", text: $busca).autocorrectionDisabled().submitLabel(.done)
                if !busca.isEmpty {
                    Button("Limpar busca", systemImage: "xmark.circle.fill") { busca = "" }
                        .labelStyle(.iconOnly).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Cor.cartao, in: .capsule)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

/// Lista vazia que explica o que fazer.
struct ListaVazia: View {
    let icone: String
    let titulo: String
    let explicacao: String
    var acao: (titulo: String, executar: () -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(titulo, systemImage: icone)
        } description: {
            Text(explicacao)
        } actions: {
            if let acao {
                Button(acao.titulo, action: acao.executar)
                    .buttonStyle(.borderedProminent).tint(Cor.destaque).foregroundStyle(Cor.sobreDestaque)
            }
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}

/// Moldura dos formulários: Cancelar, Salvar e, ao editar, Apagar com confirmação.
struct Formulario<Conteudo: View>: View {
    let titulo: String
    let podeSalvar: Bool
    let salvar: () -> Bool
    var apagar: (() -> Bool)?
    @ViewBuilder var conteudo: Conteudo
    @Environment(\.dismiss) private var fechar
    @State private var confirmando = false

    var body: some View {
        NavigationStack {
            Form {
                conteudo
                if apagar != nil {
                    Section { Button("Apagar", systemImage: "trash", role: .destructive) { confirmando = true } }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Cor.fundo)
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { fechar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") { if salvar() { fechar() } }.disabled(!podeSalvar)
                }
            }
            .confirmationDialog("Apagar este item?", isPresented: $confirmando, titleVisibility: .visible) {
                Button("Apagar", role: .destructive) { if apagar?() == true { fechar() } }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Esta ação não pode ser desfeita.")
            }
        }
        .tint(Cor.destaque)
        .avisoDeErro(naFolha: true)
    }
}

struct SeletorDeCategoria: View {
    @Environment(Loja.self) private var loja
    @Binding var categoria: UUID

    var body: some View {
        Picker("Categoria", selection: $categoria) {
            ForEach(loja.dados.categorias) { Label($0.nome, systemImage: $0.icone).tag($0.id) }
        }
    }
}

extension View {
    /// Aparência comum das listas.
    func listaDoApp() -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Cor.fundo)
            .contentMargins(.top, 8, for: .scrollContent)
            .scrollDismissesKeyboard(.immediately)
    }
}

extension String {
    var semEspacosNasPontas: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
