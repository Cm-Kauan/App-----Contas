"""Desenha o ícone do app (rosca aberta com um broto). Uso: python scripts/gerar-icone.py"""
from pathlib import Path

from PIL import Image, ImageDraw

LADO, ESCALA = 1024, 4
DESTINO = Path(__file__).parent.parent / "App/Recursos/Assets.xcassets/AppIcon.appiconset"


def desenhar(fundo_alto, fundo_baixo, anel, trilho, folha):
    n = LADO * ESCALA
    img = Image.new("RGB", (n, n))
    d = ImageDraw.Draw(img)
    for y in range(n):
        t = y / n
        d.line([(0, y), (n, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(fundo_alto, fundo_baixo)))
    c, r, w = n // 2, int(n * 0.33), int(n * 0.085)
    caixa = [c - r, c - r, c + r, c + r]
    d.arc(caixa, 0, 360, fill=trilho, width=w)
    d.arc(caixa, -90, 170, fill=anel, width=w)

    # Broto: duas folhas (interseção de dois círculos) e um caule.
    def folha_em(cx, cy, tamanho, angulo):
        m1, m2 = Image.new("L", (n, n)), Image.new("L", (n, n))
        k = tamanho * 0.62
        ImageDraw.Draw(m1).ellipse([cx - tamanho - k, cy - tamanho, cx + tamanho - k, cy + tamanho], fill=255)
        ImageDraw.Draw(m2).ellipse([cx - tamanho + k, cy - tamanho, cx + tamanho + k, cy + tamanho], fill=255)
        vazio = Image.new("L", (n, n))
        mascara = Image.composite(m1, vazio, m2).rotate(angulo, center=(cx, cy), resample=Image.BICUBIC)
        img.paste(folha, (0, 0), mascara)

    folha_em(int(c + n * 0.075), int(c - n * 0.055), int(n * 0.125), -48)
    folha_em(int(c - n * 0.066), int(c + n * 0.012), int(n * 0.095), 52)
    d.line([(c, c + int(n * 0.17)), (c, c + int(n * 0.02))], fill=folha, width=int(n * 0.028))
    return img.resize((LADO, LADO), Image.LANCZOS)


if __name__ == "__main__":
    desenhar((36, 112, 138), (18, 62, 80), (245, 247, 243), (62, 124, 145), (124, 224, 163)).save(DESTINO / "claro.png")
    desenhar((22, 38, 46), (10, 18, 22), (124, 196, 219), (38, 58, 68), (99, 212, 148)).save(DESTINO / "escuro.png")
