# Instalar no iPhone

Você precisa de: iPhone com **iOS 26 ou mais novo**, cabo USB, um PC com Windows e um Apple ID gratuito.

## 1. Preparar o PC (só na primeira vez)

Abra o PowerShell na pasta do projeto e rode:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\preparar-pc.ps1
```

Clique em **Sim** no aviso de administrador. O script instala o que falta e mostra uma conferência no final.
O item "Apple Mobile Device" precisa aparecer como **Running**.

## 2. Baixar o app

```powershell
powershell -ExecutionPolicy Bypass -File scripts\baixar-app.ps1
```

A pasta `entrega` e o Sideloadly abrem sozinhos.

## 3. Instalar

1. Conecte o iPhone pelo cabo, desbloqueie e toque em **Confiar**.
2. No Sideloadly, escolha o iPhone em **iDevice** e arraste o `AppFinancas.ipa` para o ícone da esquerda.
3. Digite seu Apple ID e clique em **Start**. A senha é digitada só no Sideloadly.
4. Se ele pedir um código, use o que aparecer no seu iPhone.
5. Espere a mensagem **Done**.

## 4. Liberar no iPhone (só na primeira vez)

1. **Ajustes > Geral > VPN e Gerenciamento de Dispositivo** > seu Apple ID > **Confiar**.
2. **Ajustes > Privacidade e Segurança > Modo de Desenvolvedor** > ative e reinicie o iPhone.
   A opção só aparece depois da primeira instalação.

## 5. Renovar a cada 7 dias

Com Apple ID gratuito, o app deixa de abrir depois de 7 dias. **Os dados continuam no iPhone.** Para renovar:

1. No app, faça um backup em **Ajustes > Exportar backup** (recomendado). Com o backup automático ativo, basta conferir a data do último.
2. Repita os passos 2 e 3 acima, com o **mesmo Apple ID**.

Três cuidados para não perder dados:

- **Não apague o app.** Instale por cima. Apagar o app apaga os dados.
- Use sempre o **mesmo Apple ID**.
- Não mude o **bundle ID** nas opções avançadas do Sideloadly.

### Deixar o Sideloadly renovar sozinho

Só funciona se a opção de renovação automática (*automatic refresh*) estiver ligada **na hora de instalar**. Para ativar:

1. Conecte o iPhone pelo cabo. No iTunes, abra o iPhone > **Resumo > Opções**, marque **Sincronizar com este iPhone por Wi-Fi** e clique em Aplicar.
2. No Sideloadly, ligue a renovação automática e instale por cima, com o mesmo Apple ID.
3. Perto do vencimento, deixe o PC ligado e o iPhone na mesma rede, com a tela acesa. O cabo também serve.

## Problemas comuns

| O que aparece | O que fazer |
|---|---|
| O iPhone não aparece no Sideloadly | Desbloqueie, toque em Confiar e troque de cabo ou porta. Rode `preparar-pc.ps1` de novo |
| "Desenvolvedor não confiável" | Passo 4, item 1 |
| Pede o Modo de Desenvolvedor | Passo 4, item 2 |
| "Maximum number of apps" | A conta gratuita aceita 3 apps instalados assim por vez. Remova outro |
| "Maximum App ID limit" | São 10 identificadores a cada 7 dias. Espere alguns dias |
| "Requires a newer version of iOS" | Atualize o iPhone para o iOS 26 |
| O app fecha ao abrir depois de uma semana | A validade acabou: passo 5 |
