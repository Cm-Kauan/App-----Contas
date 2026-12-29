# Guia do código: os 10 arquivos mais importantes

Leia nesta ordem. Os três primeiros são Swift puro, bem parecidos com Python.

## Um dicionário rápido

| Swift | Python |
|---|---|
| `struct Entrada { var valor: Int }` | `@dataclass class Entrada: valor: int` |
| `let` / `var` | constante / variável |
| `Int?` | `int \| None` |
| `guard let x = y else { return }` | `if y is None: return` e depois `x = y` |
| `lista.filter { $0.pago }` | `[c for c in lista if c.pago]` |
| `enum Tipo { case gasto, entrada }` | `class Tipo(Enum)` |
| `inout` | função que altera o próprio argumento |
| `try` / `do-catch` | `try` / `except` |

Uma diferença importante: uma `struct` é **copiada** ao ser atribuída. Mudar a cópia não muda a original, ao contrário das listas e objetos do Python.

## 1. `FinancasCore/.../Modelos.swift`
Os dados do app: entrada, conta fixa, gasto, cartão, meta e tarefa. São como `@dataclass`. `DadosFinanceiros` junta tudo.
Veja `Cartao.fatura(daCompraEm:)`: é a regra que decide em qual mês uma compra é cobrada.

## 2. `FinancasCore/.../Dinheiro.swift`
Formata e lê valores. Dinheiro é sempre um número inteiro de centavos, porque `0.1 + 0.2` não dá `0.3` em ponto flutuante, nem em Swift nem em Python.
`dividir` usa `/` e `%` para as parcelas somarem exatamente o total.

## 3. `FinancasCore/.../Resumo.swift`
Todas as contas do mês. `resumo(de:)` é a fórmula do disponível: filtra os itens do mês e soma, como `sum(e.valor for e in entradas)`.

## 4. `FinancasCore/.../Interpretador.swift`
Entende "gastei 50 no mercado" sem IA. Primeiro acha os valores (`Numeros.swift`), depois corta a frase em um trecho por valor e procura palavras conhecidas em conjuntos (`Set`, igual ao `set` do Python).
**Para ensinar uma palavra nova, acrescente-a em `vocabularioDeCategorias`** e crie um teste.

## 5. `App/Dados/Loja.swift`
A ponte entre as telas e o banco. Toda mudança passa por `alterar`:

```swift
loja.alterar { $0.entradas.salvar(entrada) }
```

Ela faz uma cópia dos dados, aplica a mudança, grava e só então troca a versão oficial. Se a gravação falhar, nada muda. É a ideia de `with transaction.atomic():` do Django.

## 6. `App/Dados/Esquema.swift`
As tabelas do banco (SwiftData, parecido com um ORM). **Leia o aviso no topo antes de mudar qualquer campo:** alterar um esquema já instalado sem migração pode impedir a abertura dos dados.

## 7. `App/Telas/Raiz.swift`
A tela principal: topo, seletor de mês e abas. Em SwiftUI você descreve como a tela **é** para os dados atuais; quando os dados mudam, ela se redesenha sozinha. Não existe "atualizar o texto do rótulo".

## 8. `App/Telas/Entradas/EntradasTela.swift`
Um exemplo completo de lista e formulário. Contas e Gastos seguem o mesmo molde: entendendo este, você entende os outros.
`@State` é a memória da própria tela; `@Environment` é algo recebido de fora, como a `Loja`.

## 9. `App/Telas/Voz/VozTela.swift`
O caminho da voz, passo a passo: gravar, transcrever, separar e revisar. O `enum Etapa` garante que a tela esteja em um passo de cada vez. Só `lancar()` grava no banco.

## 10. `App/Voz/ExtratorDeLancamentos.swift`
Pergunta à IA do iPhone e confere a resposta. `@Generable` obriga a IA a devolver uma estrutura pronta, como um modelo do Pydantic. Se os valores não baterem com o texto, o app usa o resultado das regras.

## Como fazer uma mudança

1. Altere o código. Se for uma conta, comece pelo teste em `FinancasCore/Tests`.
2. Rode `scripts\testar.ps1`.
3. Faça commit e push. O GitHub compila em alguns minutos.
4. Rode `scripts\baixar-app.ps1` e instale por cima.

Para trocar o nome do app, mude `NOME_DO_APP` em `project.yml`.
