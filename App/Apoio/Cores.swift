import SwiftUI
import UIKit

/// Paleta do app. Cada cor tem uma versão para o modo claro e outra para o escuro.
enum Cor {
    static let fundo = dupla(0xF3F5F1, 0x0F1315)
    static let cartao = dupla(0xFFFFFF, 0x1B2124)
    static let destaque = dupla(0x1D5C73, 0x7CC4DB)
    static let sobreDestaque = dupla(0xFFFFFF, 0x0B2530)
    static let entrada = dupla(0x1B7345, 0x63D494)
    static let saida = dupla(0xB53434, 0xFF8F86)
    static let alerta = dupla(0x8F5600, 0xF5B84B)

    // Cores dos gráficos, conferidas para daltonismo e contraste nos modos claro e escuro.
    static let graficoAzul = dupla(0x1F66B0, 0x4A8FDB)
    static let graficoLaranja = dupla(0xD9772B, 0xD9772B)
    static let graficoRoxo = dupla(0x8A4FB5, 0xA06BD0)
    static let graficoOuro = dupla(0xA88400, 0xB08C00)
    static let graficoNeutro = dupla(0xDDE3E0, 0x39434A)
    static let linhaEntrada = dupla(0x0F6B3A, 0x2FB574)
    static let linhaSaida = dupla(0xEC6A62, 0xC74A46)

    /// Cores das categorias e dos cartões, pelo nome gravado no banco.
    static let nomes = ["laranja", "azul", "roxo", "rosa", "turquesa", "indigo", "verde", "amarelo", "cinza"]

    static func porNome(_ nome: String) -> Color {
        switch nome {
        case "laranja": return dupla(0xB8560F, 0xF6A15E)
        case "azul": return dupla(0x1F66B0, 0x77B5F5)
        case "roxo": return dupla(0x75479C, 0xC79BEC)
        case "rosa": return dupla(0xB03A6B, 0xF490B8)
        case "turquesa": return dupla(0x0F7672, 0x5ED1CB)
        case "indigo": return dupla(0x4A4FB0, 0xA3A8F7)
        case "verde": return dupla(0x4B7318, 0xA6D268)
        case "amarelo": return dupla(0x856500, 0xE9CB4E)
        default: return dupla(0x5D666B, 0xAAB4B9)
        }
    }

    private static func dupla(_ claro: UInt32, _ escuro: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: escuro) : UIColor(hex: claro) })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
