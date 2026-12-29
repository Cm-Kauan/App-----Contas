import FinancasCore
import Foundation
import SwiftData

// Como os dados são gravados no iPhone.
//
// REGRA DE OURO: nunca altere um esquema que já foi instalado. Para mudar algo, crie `EsquemaV2`,
// acrescente-o ao `PlanoDeMigracao` e aponte os `typealias` para ele. Assim os dados antigos continuam abrindo.
//
// Datas viram números (20260915) e enums viram textos, que são formatos estáveis e simples de migrar.

/// Liga um registro do banco ao seu valor correspondente no FinancasCore.
protocol Registro: PersistentModel {
    associatedtype Valor: Identifiable, Equatable where Valor.ID == UUID
    var chave: UUID { get }
    var valor: Valor { get }
    init(_ valor: Valor)
    func aplicar(_ valor: Valor)
}

enum EsquemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [RegistroCategoria.self, RegistroEntrada.self, RegistroContaFixa.self, RegistroGasto.self, RegistroCartao.self,
         RegistroFaturaPaga.self, RegistroMeta.self, RegistroInvestimento.self, RegistroTarefa.self]
    }

    @Model final class RegistroCategoria {
        var chave: UUID = UUID()
        var nome: String = ""
        var icone: String = ""
        var cor: String = ""
        var ordem: Int = 0
        var limite: Int?

        init(_ v: Categoria) { aplicar(v) }

        func aplicar(_ v: Categoria) {
            chave = v.id; nome = v.nome; icone = v.icone; cor = v.cor; ordem = v.ordem; limite = v.limite
        }

        var valor: Categoria { Categoria(id: chave, nome: nome, icone: icone, cor: cor, ordem: ordem, limite: limite) }
    }

    @Model final class RegistroEntrada {
        var chave: UUID = UUID()
        var nome: String = ""
        var centavos: Int = 0
        var dia: Int = 20_260_101
        var recebido: Bool = false
        var serie: UUID = UUID()
        var diaPreferido: Int = 1

        init(_ v: Entrada) { aplicar(v) }

        func aplicar(_ v: Entrada) {
            chave = v.id; nome = v.nome; centavos = v.valor; dia = v.dia.codigo
            recebido = v.recebido; serie = v.serie; diaPreferido = v.diaPreferido
        }

        var valor: Entrada {
            Entrada(id: chave, nome: nome, valor: centavos, dia: Dia(codigo: dia), recebido: recebido,
                    serie: serie, diaPreferido: diaPreferido)
        }
    }

    @Model final class RegistroContaFixa {
        var chave: UUID = UUID()
        var nome: String = ""
        var centavos: Int = 0
        var mes: Int = 202_601
        var diaVencimento: Int = 1
        var categoria: UUID = UUID()
        var pago: Bool = false
        var serie: UUID = UUID()

        init(_ v: ContaFixa) { aplicar(v) }

        func aplicar(_ v: ContaFixa) {
            chave = v.id; nome = v.nome; centavos = v.valor; mes = v.mes.codigo; diaVencimento = v.diaVencimento
            categoria = v.categoria; pago = v.pago; serie = v.serie
        }

        var valor: ContaFixa {
            ContaFixa(id: chave, nome: nome, valor: centavos, mes: MesAno(codigo: mes), diaVencimento: diaVencimento,
                      categoria: categoria, pago: pago, serie: serie)
        }
    }

    @Model final class RegistroGasto {
        var chave: UUID = UUID()
        var nome: String = ""
        var centavos: Int = 0
        var categoria: UUID = UUID()
        var dia: Int = 20_260_101
        var forma: String = "pix"
        var cartao: UUID?
        var parcelas: Int = 1
        var primeiraFatura: Int?

        init(_ v: Gasto) { aplicar(v) }

        func aplicar(_ v: Gasto) {
            chave = v.id; nome = v.nome; centavos = v.valor; categoria = v.categoria; dia = v.dia.codigo
            forma = v.forma.rawValue; cartao = v.cartao; parcelas = v.parcelas; primeiraFatura = v.primeiraFatura?.codigo
        }

        var valor: Gasto {
            Gasto(id: chave, nome: nome, valor: centavos, categoria: categoria, dia: Dia(codigo: dia),
                  forma: FormaPagamento(rawValue: forma) ?? .pix, cartao: cartao, parcelas: parcelas,
                  primeiraFatura: primeiraFatura.map { MesAno(codigo: $0) })
        }
    }

    @Model final class RegistroCartao {
        var chave: UUID = UUID()
        var apelido: String = ""
        var diaFechamento: Int = 1
        var diaVencimento: Int = 10
        var cor: String = ""

        init(_ v: Cartao) { aplicar(v) }

        func aplicar(_ v: Cartao) {
            chave = v.id; apelido = v.apelido; diaFechamento = v.diaFechamento; diaVencimento = v.diaVencimento; cor = v.cor
        }

        var valor: Cartao {
            Cartao(id: chave, apelido: apelido, diaFechamento: diaFechamento, diaVencimento: diaVencimento, cor: cor)
        }
    }

    @Model final class RegistroFaturaPaga {
        var chave: UUID = UUID()
        var cartao: UUID = UUID()
        var mes: Int = 202_601

        init(_ v: FaturaPaga) { aplicar(v) }
        func aplicar(_ v: FaturaPaga) { chave = v.id; cartao = v.cartao; mes = v.mes.codigo }
        var valor: FaturaPaga { FaturaPaga(id: chave, cartao: cartao, mes: MesAno(codigo: mes)) }
    }

    @Model final class RegistroMeta {
        var chave: UUID = UUID()
        var nome: String = ""
        var alvo: Int = 0
        var guardado: Int = 0
        var prazo: Int = 20_260_101

        init(_ v: Meta) { aplicar(v) }

        func aplicar(_ v: Meta) {
            chave = v.id; nome = v.nome; alvo = v.alvo; guardado = v.guardado; prazo = v.prazo.codigo
        }

        var valor: Meta { Meta(id: chave, nome: nome, alvo: alvo, guardado: guardado, prazo: Dia(codigo: prazo)) }
    }

    @Model final class RegistroInvestimento {
        var chave: UUID = UUID()
        var nome: String = ""
        var centavos: Int = 0
        var dia: Int = 20_260_101

        init(_ v: Investimento) { aplicar(v) }
        func aplicar(_ v: Investimento) { chave = v.id; nome = v.nome; centavos = v.valor; dia = v.dia.codigo }
        var valor: Investimento { Investimento(id: chave, nome: nome, valor: centavos, dia: Dia(codigo: dia)) }
    }

    @Model final class RegistroTarefa {
        var chave: UUID = UUID()
        var titulo: String = ""
        var dia: Int?
        var concluida: Bool = false
        var lembreteDia: Int?
        var lembreteHora: Int = 9
        var lembreteMinuto: Int = 0

        init(_ v: Tarefa) { aplicar(v) }

        func aplicar(_ v: Tarefa) {
            chave = v.id; titulo = v.titulo; dia = v.dia?.codigo; concluida = v.concluida
            lembreteDia = v.lembrete?.dia.codigo
            lembreteHora = v.lembrete?.hora ?? 9
            lembreteMinuto = v.lembrete?.minuto ?? 0
        }

        var valor: Tarefa {
            Tarefa(id: chave, titulo: titulo, dia: dia.map { Dia(codigo: $0) }, concluida: concluida,
                   lembrete: lembreteDia.map { Lembrete(dia: Dia(codigo: $0), hora: lembreteHora, minuto: lembreteMinuto) })
        }
    }
}

typealias EsquemaAtual = EsquemaV1

extension EsquemaV1.RegistroCategoria: Registro {}
extension EsquemaV1.RegistroEntrada: Registro {}
extension EsquemaV1.RegistroContaFixa: Registro {}
extension EsquemaV1.RegistroGasto: Registro {}
extension EsquemaV1.RegistroCartao: Registro {}
extension EsquemaV1.RegistroFaturaPaga: Registro {}
extension EsquemaV1.RegistroMeta: Registro {}
extension EsquemaV1.RegistroInvestimento: Registro {}
extension EsquemaV1.RegistroTarefa: Registro {}

enum PlanoDeMigracao: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [EsquemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
