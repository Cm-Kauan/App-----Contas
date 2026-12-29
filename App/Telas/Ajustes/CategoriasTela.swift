import FinancasCore
import SwiftUI

struct CategoriasTela: View {
    @Environment(Loja.self) private var loja
    @State private var editando: Edicao<Categoria>?

    var body: some View {
        List {
            Section {
                ForEach(loja.dados.categorias) { c in
                    Button { editando = Edicao(c, novo: false) } label: {
                        HStack(spacing: 12) {
                            IconeRedondo(icone: c.icone, cor: Cor.porNome(c.cor))
                            Text(c.nome).foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                        }
                    }
                }
                .onMove { origem, destino in
                    loja.alterar { d in
                        d.categorias.move(fromOffsets: origem, toOffset: destino)
                        for i in d.categorias.indices { d.categorias[i].ordem = i }
                    }
                }
            } footer: {
                Text("Toque para editar. Segure e arraste para mudar a ordem.")
            }
            .listRowBackground(Cor.cartao)
        }
        .listaDoApp()
        .navigationTitle("Categorias")
        .toolbar {
            Button("Nova categoria", systemImage: "plus") {
                let ordem = (loja.dados.categorias.map(\.ordem).max() ?? 0) + 1
                editando = Edicao(Categoria(nome: "", icone: "tag.fill", cor: "azul", ordem: ordem), novo: true)
            }
        }
        .sheet(item: $editando) { CategoriaFormulario(edicao: $0) }
    }
}

struct CategoriaFormulario: View {
    @Environment(Loja.self) private var loja
    let novo: Bool
    @State private var item: Categoria

    private static let icones: [(simbolo: String, nome: String)] = [
        ("tag.fill", "Etiqueta"), ("fork.knife", "Talheres"), ("cart.fill", "Carrinho"), ("cup.and.saucer.fill", "Café"),
        ("car.fill", "Carro"), ("bus.fill", "Ônibus"), ("fuelpump.fill", "Combustível"), ("airplane", "Avião"),
        ("house.fill", "Casa"), ("lightbulb.fill", "Lâmpada"), ("wifi", "Internet"), ("wrench.and.screwdriver.fill", "Ferramentas"),
        ("cross.case.fill", "Saúde"), ("dumbbell.fill", "Academia"), ("pawprint.fill", "Animais"), ("figure.and.child.holdinghands", "Família"),
        ("gamecontroller.fill", "Jogos"), ("film.fill", "Cinema"), ("music.note", "Música"), ("gift.fill", "Presente"),
        ("book.fill", "Livro"), ("graduationcap.fill", "Formatura"), ("tshirt.fill", "Roupa"), ("scissors", "Tesoura"),
        ("briefcase.fill", "Trabalho"), ("creditcard.fill", "Cartão"), ("iphone", "Celular"), ("square.grid.2x2.fill", "Outros"),
    ]

    init(edicao: Edicao<Categoria>) {
        novo = edicao.novo
        _item = State(initialValue: edicao.item)
    }

    private var repetida: Bool {
        loja.dados.categorias.contains {
            $0.id != item.id && $0.nome.localizedCaseInsensitiveCompare(item.nome.semEspacosNasPontas) == .orderedSame
        }
    }

    var body: some View {
        let fixa = item.id == Categoria.idOutros
        Formulario(titulo: novo ? "Nova categoria" : "Editar categoria",
                   podeSalvar: !item.nome.semEspacosNasPontas.isEmpty && !repetida,
                   salvar: {
                       item.nome = item.nome.semEspacosNasPontas
                       return loja.alterar { $0.categorias.salvar(item) }
                   },
                   apagar: novo || fixa ? nil : { loja.alterar { $0.apagarCategoria(item.id) } }) {
            Section {
                TextField("Nome", text: $item.nome)
            } footer: {
                if repetida { Text("Já existe uma categoria com esse nome. Escolha outro.").foregroundStyle(Cor.saida) }
                else if fixa { Text("Esta categoria não pode ser apagada: ela recebe os itens das categorias que você apagar.") }
                else if !novo { Text("Ao apagar, os lançamentos desta categoria passam para Outros.") }
            }
            Section("Cor") {
                grade(Cor.nomes, minimo: 44) { nome in
                    Circle().fill(Cor.porNome(nome)).frame(width: 34, height: 34)
                        .overlay { if item.cor == nome { Image(systemName: "checkmark").foregroundStyle(Cor.cartao).bold() } }
                        .marcavel("Cor \(nome)", marcado: item.cor == nome) { item.cor = nome }
                }
            }
            Section("Ícone") {
                grade(Self.icones.map(\.simbolo), minimo: 48) { simbolo in
                    let marcado = item.icone == simbolo
                    Image(systemName: simbolo).font(.title3)
                        .frame(width: 44, height: 44)
                        .foregroundStyle(marcado ? Cor.cartao : Cor.porNome(item.cor))
                        .background(marcado ? Cor.porNome(item.cor) : Cor.porNome(item.cor).opacity(0.12), in: .rect(cornerRadius: 12))
                        .marcavel("Ícone \(Self.icones.first { $0.simbolo == simbolo }?.nome ?? "")", marcado: marcado) {
                            item.icone = simbolo
                        }
                }
            }
        }
    }

    private func grade<Celula: View>(_ itens: [String], minimo: CGFloat, @ViewBuilder celula: @escaping (String) -> Celula) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimo))], spacing: 10) {
            ForEach(itens, id: \.self) { celula($0) }
        }
        .padding(.vertical, 6)
    }
}

private extension View {
    func marcavel(_ nome: String, marcado: Bool, acao: @escaping () -> Void) -> some View {
        Button(action: acao) { self }
            .buttonStyle(.plain)
            .accessibilityLabel(nome)
            .accessibilityAddTraits(marcado ? .isSelected : [])
    }
}
