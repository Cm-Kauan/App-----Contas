import SwiftUI
import WidgetKit

struct Momento: TimelineEntry {
    let date: Date
    let resumo: ResumoCompartilhado?
}

struct Fornecedor: TimelineProvider {
    private static let exemplo = ResumoCompartilhado(mes: 0, nomeDoMes: "Setembro", disponivel: "R$ 496,50",
                                                     entradas: "R$ 3.314,00", saidas: "R$ 2.817,50", negativo: false)

    func placeholder(in context: Context) -> Momento { Momento(date: .now, resumo: Self.exemplo) }

    func getSnapshot(in context: Context, completion: @escaping (Momento) -> Void) {
        completion(Momento(date: .now, resumo: context.isPreview ? Self.exemplo : ResumoCompartilhado.ler()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Momento>) -> Void) {
        // O app avisa quando os dados mudam. A cada 6 horas conferimos se o mês virou.
        completion(Timeline(entries: [Momento(date: .now, resumo: ResumoCompartilhado.ler())],
                            policy: .after(.now.addingTimeInterval(6 * 3600))))
    }
}

struct WidgetVisao: View {
    let momento: Momento
    @Environment(\.widgetFamily) private var tamanho

    private var doMesAtual: ResumoCompartilhado? {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: momento.date)
        guard let r = momento.resumo, r.mes == 0 || r.mes == (c.year ?? 0) * 100 + (c.month ?? 0) else { return nil }
        return r
    }

    var body: some View {
        Group {
            if let r = doMesAtual {
                VStack(alignment: .leading, spacing: 6) {
                    Label(r.nomeDoMes, systemImage: "leaf.fill").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Text(r.negativo ? "Saídas acima das entradas" : "Disponível").font(.caption).foregroundStyle(.secondary)
                    Text(r.disponivel).font(.title2.bold()).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1).privacySensitive()
                    if tamanho == .systemMedium {
                        HStack {
                            Label(r.entradas, systemImage: "arrow.down.circle.fill")
                            Spacer()
                            Label(r.saidas, systemImage: "arrow.up.circle.fill")
                        }
                        .font(.caption).monospacedDigit().privacySensitive()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "leaf.fill").font(.title2)
                    Text("Abra o app para atualizar").font(.caption).multilineTextAlignment(.center)
                }
                .foregroundStyle(.secondary)
            }
        }
        .containerBackground(.background, for: .widget)
    }
}

@main
struct WidgetFinancas: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "disponivel", provider: Fornecedor()) { WidgetVisao(momento: $0) }
            .configurationDisplayName("Disponível do mês")
            .description("Quanto ainda dá para gastar neste mês.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
