# ![Hearly — Entrevistas em inglês no macOS](docs/assets/hearly.svg)

<p align="center">
  <strong>Acompanhe a pergunta em inglês. Responda com exemplos da sua experiência.</strong>
</p>

<p align="center">
  <a href="#primeiros-passos">Primeiros passos</a> ·
  <a href="docs/guia.md">Guia de uso</a> ·
  <a href="docs/05-validacao.md">Testes</a> ·
  <a href="ROADMAP.md">Roadmap</a>
</p>

O **Hearly** vive na barra de menus do Mac. Durante uma entrevista autorizada, ele transcreve o que você ouve e sugere uma resposta em inglês com base no perfil que você preparou para a vaga. Antes da chamada, você pode praticar por texto.

<table>
  <tr>
    <th width="50%">Durante a conversa</th>
    <th width="50%">Antes da entrevista</th>
  </tr>
  <tr>
    <td valign="top"><img src="docs/assets/painel.png" width="100%" alt="Painel compacto escuro com uma pergunta sobre o último projeto e uma sugestão em inglês"></td>
    <td valign="top"><img src="docs/assets/treino.png" width="100%" alt="Treino no tema claro com resposta curta e opção de perguntar And why?"></td>
  </tr>
  <tr>
    <td>Trave a leitura no cadeado enquanto termina de responder. Clique em <strong>Ver nova</strong> quando quiser avançar.</td>
    <td>Digite uma pergunta, ensaie a resposta e experimente <strong>And why?</strong> para praticar a justificativa.</td>
  </tr>
</table>

<sub>Prévias da interface nativa com dados fictícios · v0.6.1 · Swift 6 · SwiftUI</sub>

## Português ou inglês

Escolha **Ajustes → Geral → Idioma do app** ou **Settings → General → App language**. O painel e os menus mudam na hora. A entrevista continua em inglês. O novo tema escuro usa cartões em grafite, texto de alto contraste e botões verdes.

| Português | English |
| --- | --- |
| ![Preparar sessão em português](docs/assets/inicio.png) | ![Session setup in English](docs/assets/home-en.png) |

## Transcrição e janela

**Salve a transcrição ao encerrar.** Revise o texto e escolha a pasta do Hearly ou outro destino no Mac. O TXT inclui a sessão inteira, mesmo quando o painel mostra só os 60 trechos mais recentes. Você também pode descartar a conversa.

<p align="center"><img src="docs/assets/transcricao.png" width="480" alt="Revisão da transcrição com opções de salvar na pasta do Hearly, escolher outro local ou descartar"></p>

**Ajuste a janela.** Use o ícone de retângulos no cabeçalho ou **Ajustes → Geral → Tamanho da janela**. Escolha Pequeno, Padrão ou Grande. Para um tamanho personalizado, arraste as bordas. O painel compacto agora abre em 480 × 390 pt e o expandido em 580 × 560 pt, salvo se você já tiver um tamanho preferido.

## Uma pergunta, três formas de responder

Imagine que o entrevistador pergunte *“How did you improve the checkout?”*. Com o mesmo exemplo no perfil, você pode escolher quanto texto quer ler.

| Estilo | Exemplo ilustrativo |
| --- | --- |
| **Curta** | I simplified the shipping form. |
| **Natural** | I simplified the shipping form and tested the new flow with our support team. |
| **Tópicos** | Shipping form · Simpler flow · Tests with support |

- **Um perfil por vaga.** Importe um currículo em PDF ou TXT e revise quais experiências entram no contexto.
- **Perguntas com pausas.** O Hearly reúne trechos de uma pergunta e pode atualizar a sugestão quando o entrevistador acrescenta detalhes.
- **Tradução sob demanda.** Expanda o painel para ler a pergunta em português ou escolher outra fala da conversa.

## Primeiros passos

### Instalar pelo DMG em Macs com Apple Silicon

Abra [Gerar DMG no GitHub Actions](https://github.com/jardelgoncalves/hearly-ai/actions/workflows/dmg.yml), selecione uma execução concluída e baixe **Hearly-macOS-arm64** em **Artifacts**. Extraia o ZIP, abra o DMG e arraste o Hearly para **Applications**.

O pacote de teste usa assinatura local, sem Developer ID ou notarização da Apple. O macOS pode bloquear a abertura. Nesse caso, use a compilação pelo Xcode abaixo.

<details>
<summary><strong>Gerar um novo instalador</strong></summary>

Use **Run workflow** na página da automação ou envie uma tag correspondente à versão do projeto, como `v0.6.1`. O GitHub mantém o pacote e o arquivo SHA-256 por 14 dias. Para gerar ambos no Mac, execute `bash Tools/package-dmg.sh` na raiz do projeto. Os arquivos ficam em `.build/dist/`.

</details>

### Compilar pelo Xcode

Abra o [projeto](Hearly.xcodeproj) no Xcode com o SDK do macOS 26 ou superior. Selecione **Hearly → My Mac** e pressione **⌘R**. O app abre com a captura desligada.

| Para experimentar | Requisitos |
| --- | --- |
| Simulação e medidor de áudio | macOS 15 ou posterior |
| Transcrição nativa | macOS 26 ou posterior e modelo de inglês dos EUA |
| Sugestões locais e treino por texto | Apple Intelligence disponível no Mac |
| Tradução local | Pacotes de inglês e português instalados |

**Experimente sem áudio** em **Fonte → Simulação → Iniciar simulação**. Para gerar uma resposta personalizada, configure **Ajustes → Perfis** e abra **Ajustes → Apple → Testar por texto**.

<details>
<summary><strong>Compilar e testar pelo Terminal</strong></summary>

Na raiz do repositório, com o Xcode completo selecionado, execute

```sh
xcodebuild -project Hearly.xcodeproj -scheme Hearly -configuration Debug -destination 'platform=macOS' -derivedDataPath .build build test
open .build/Build/Products/Debug/Hearly.app
```

</details>

## Atalhos globais

| Atalho padrão | Ação |
| --- | --- |
| ⌃⌘H | Mostrar ou recolher o painel |
| ⌃⌘P | Pausar ou retomar |
| ⌃⌘E | Expandir ou compactar |
| ⌃⌘R | Gerar outra sugestão |

Personalize as teclas em **Ajustes → Atalhos**. Nenhum atalho inicia uma captura.

## Privacidade e limites

> [!IMPORTANT]
> Use a captura com autorização. **Áudio do Mac** inclui outras abas e alertas. O microfone fica desligado. Para limitar a fonte, escolha **Um aplicativo**.

O modo padrão em Macs compatíveis é **Apple · Local**. A transcrição e as sugestões rodam no Mac, sem chave de API. O macOS pode baixar os modelos. Os perfis são locais. A transcrição fica em memória até você salvar ou descartar. O TXT contém texto simples e pode ser lido por quem tiver acesso à pasta. A [transcrição opcional pela OpenAI](docs/guia.md#transcrição-opcional-pela-openai) envia áudio ao serviço e pode gerar cobranças.

Revise as sugestões antes de usá-las. O modelo pode acrescentar detalhes ao seu relato. Os [testes com voz sintetizada](docs/05-validacao.md) ainda precisam ser complementados por entrevistas reais autorizadas.

## Explore o projeto

[Guia de uso](docs/guia.md) · [Produto](docs/01-produto.md) · [Interface](docs/02-interface.md) · [Protótipo](docs/prototipo/index.html) · [Arquitetura](docs/03-arquitetura.md) · [Sugestões](docs/04-sugestoes.md) · [Validação](docs/05-validacao.md) · [Roadmap](ROADMAP.md)
