# Guia de uso do Hearly

[← Voltar ao README](../README.md)

Assistente pessoal de conversação em inglês para macOS. Durante uma entrevista autorizada ou um treino, o Hearly mostra a última pergunta e sugere como responder em inglês a partir do contexto que você forneceu.

**Versão 0.6.1** — no macOS 26 ou posterior, o Hearly abre inativo com **Áudio do Mac** e **Apple · Local** selecionados. O microfone fica desligado. A transcrição e as sugestões nativas dispensam chave e cobrança de API. O macOS pode precisar de internet para preparar os modelos. Sistemas anteriores mantêm o medidor como padrão.

## Escolher o idioma da interface

Em **Ajustes → Geral → Idioma do app**, escolha **Português** (padrão) ou **English**. Para voltar, use **Settings → General → App language**. A escolha é salva no Mac e vale imediatamente para os textos do Hearly. Os diálogos do sistema seguem as preferências do macOS.

O idioma da interface não altera os perfis, a transcrição em inglês, o idioma das sugestões ou a tradução da pergunta para português. Em **Ajustes → Geral**, você também pode escolher o tema e ajustar o texto da resposta de 16 a 24 pt.

## Testar uma resposta sem capturar áudio

1. Escolha um perfil em **Ajustes → Perfis**. Para experimentar sem dados pessoais, selecione **Usar sem perfil**.
2. Abra **Ajustes → Apple**. Com **Pronto neste Mac** em Sugestões, clique em **Testar por texto**.
3. Use o exemplo ou escreva uma pergunta em inglês de até 500 caracteres. Escolha **Curta**, **Natural** ou **Tópicos** e clique em **Gerar**.
4. Após uma sugestão personalizada, clique em **Perguntar “And why?”** ou digite outra pergunta e gere a resposta. **Gerar outra** mantém a pergunta. **Limpar** e fechar o treino descartam a conversa.

**Sem confirmação** indica que faltou suporte no perfil para uma afirmação detectada. O Hearly oferece uma frase em inglês para esclarecer a pergunta ou evitar confirmar um dado incerto. Confira o motivo abaixo da resposta no treino ou passe o ponteiro sobre o aviso durante a captura. Para treinar sem perfil, experimente “How would you test a prototype?”.

O treino usa o modelo local e o perfil indicado na janela. O app conserva até seis perguntas em memória durante o treino. Revise todas as sugestões. As verificações cobrem apenas alguns padrões de perguntas e números, e o modelo ainda pode acrescentar detalhes.

## Usar os modelos da Apple

1. Em **Ajustes → Apple**, confira a disponibilidade do inglês dos EUA e do Apple Intelligence. O primeiro uso do transcritor também pode preparar o idioma. A captura começa depois dessa preparação.
2. Em **Ajustes → Perfis → Novo perfil**, informe um nome, a vaga, o nível de inglês e experiências reais. Clique em **Salvar e usar** ou escolha **Sem perfil** no painel.
3. Reproduza uma pergunta em inglês de uma gravação própria e clique em **Iniciar transcrição** antes de começar a fala. Abas e alertas podem entrar no áudio global. Para limitar a fonte, use **Fonte → Um aplicativo**. Em uma entrevista, confirme a autorização dos participantes para captura e assistência.
4. O texto verde é provisório. Com o Apple Intelligence pronto, o Hearly sugere uma resposta em inglês ao identificar uma pergunta concluída. Use **Gerar** para pedir uma sugestão manualmente ou a seta circular para tentar outra versão. Escolha **Natural**, **Curta** ou **Tópicos**. Role o texto ou expanda o painel para ler respostas longas. Confira os fatos antes de usá-las.
5. **Pausar** interrompe captura e geração. **Encerrar** interrompe a captura e abre a revisão se houver texto. O perfil salvo permanece no Mac.

Se o Apple Intelligence estiver em preparação, a transcrição continua. Confira **Ajustes do Sistema → Apple Intelligence e Siri** e volte a **Ajustes → Apple → Verificar modelos**. O Hearly nunca troca para a nuvem automaticamente.

## Salvar ou descartar a transcrição

Encerre pelo quadrado de parada ou pelo menu da onda. O Hearly interrompe a captura antes de exibir **Sessão encerrada**. A revisão aparece quando há texto reconhecido, inclusive ao encerrar uma sessão pausada. Simulação, treino por texto e medidor não geram arquivos.

- **Salvar na pasta do Hearly** cria um TXT em UTF-8 com data e hora no nome. O Finder destaca o arquivo. Para voltar à pasta, use **Ajustes → Geral → Abrir pasta de transcrições…**.
- **Salvar como…** abre o seletor do macOS. Escolha o nome e a pasta. Se cancelar ou ocorrer um erro, a revisão continuará disponível.
- **Descartar** pede confirmação e apaga o texto da memória. Antes de sair com texto pendente, o app oferece a opção de revisar.

O arquivo inclui o texto reconhecido da sessão inteira na ordem da conversa. O marcador `[Parcial]` ou `[Partial]`, conforme o idioma ao encerrar, identifica falas ainda provisórias ao encerrar. Pausas e reconexões descartam parciais anteriores à interrupção. Áudio, perfil, sugestões e traduções ficam fora do TXT. O arquivo salvo permanece no destino escolhido até você apagá-lo. Prefira uma pasta privada e verifique se ela sincroniza com a nuvem.

## Ajustar o painel

Clique no ícone de retângulos ao lado de Ajustes ou vá a **Ajustes → Geral → Tamanho da janela**. A escolha vale para o modo exibido e o monitor atual. Também é possível arrastar as bordas. Se a janela mantiver uma dimensão antiga após atualizar, escolha **Padrão**.

| Tamanho | Compacto | Expandido |
| --- | --- | --- |
| Pequeno | 400 × 320 pt | 460 × 500 pt |
| Padrão | 480 × 390 pt | 580 × 560 pt |
| Grande | 620 × 490 pt | 760 × 700 pt |

## Continuar depois de uma interrupção

Se a transcrição local parar ou acumular áudio demais, o Hearly interrompe a captura. Clique em **Retomar no Mac** para continuar com a mesma fonte e as falas concluídas. A fala incompleta e o áudio pendente são descartados. Peça para repetir a pergunta se a interrupção ocorreu no meio dela. **Encerrar** permite salvar as falas disponíveis.

Quando o macOS avisa que vai entrar em repouso, o Hearly pausa a captura em andamento ou cancela a preparação inicial. Ao voltar, use **Retomar** para continuar uma sessão pausada. Se o aplicativo escolhido fechar ou a permissão for perdida, prepare a fonte novamente.

## Usar perfis diferentes e importar um currículo

- Em **Apple · Local**, o menu **Perfil** permite escolher a vaga antes de começar, inclusive após selecionar um aplicativo. A seleção permanece salva ao reabrir. Encerrar a sessão libera a troca de perfil. A simulação usa exemplos próprios.
- Em **Ajustes → Perfis**, crie um perfil ou use o lápis para editar. O perfil da versão anterior é migrado na primeira abertura. Apagar o perfil ativo deixa a seleção em **Sem perfil**.
- No editor, clique em **Importar PDF ou TXT…** ou **Colar texto**. Revise a extração, remova contatos e dados confidenciais e use **Manter seleção** para aproveitar só um trecho. O limite de experiências é de 1.500 caracteres. PDFs sem texto legível ou protegidos exigem colagem manual.
- **Usar no rascunho** acrescenta o trecho às experiências. Para trocar o texto inteiro, marque **Substituir as experiências do rascunho**. Apenas **Salvar e usar** persiste as alterações. Os perfis ficam nas preferências locais do Hearly. O aplicativo não guarda o arquivo original.

## Perguntas com pausas

Em **Apple · Local**, o Hearly espera o restante de pedidos incompletos como “Could you tell me…” e reúne trechos da mesma pergunta. Se uma sugestão já estiver na tela e chegar um complemento como “Specifically, your role on the team”, ele pode atualizar a resposta. Uma confirmação breve como “Okay” preserva a sugestão. “And why?” inicia outra pergunta.

Esse reconhecimento usa regras de inglês. Se a pergunta identificada estiver errada, expanda o painel e clique no alvo da fala que deseja usar.

## Ler uma sugestão durante a chamada

No painel compacto, role a pergunta e a resposta separadamente. Quando a resposta ultrapassar o espaço disponível, use as setas junto a **Sugestão** para avançar ou voltar um trecho. Elas também funcionam na **Simulação**.

Em **Apple · Local**, clique no cadeado ao lado da pergunta depois que a sugestão terminar. Com o cadeado verde, o Hearly mantém a pergunta e a resposta na tela enquanto continua transcrevendo e preparando novas sugestões. Para interromper a captura, use **Pausar**.

Clique em **Ver nova** para ir à sugestão mais recente ou em **Voltar ao vivo** para acompanhar a fala atual. Você também pode clicar de novo no cadeado ou usar o menu da onda. Expandir, pausar ou encerrar libera a leitura. Enquanto a leitura estiver travada, o Hearly libera o atalho de gerar outra versão (⌃⌘R por padrão).

## Traduzir a pergunta para português

No modo **Apple · Local**, abra **Ajustes → Apple → Tradução local**. Se aparecer **Baixar**, clique para preparar o inglês e o português e aceite a solicitação do macOS. O modelo de tradução funciona independentemente do Apple Intelligence.

Expanda o painel pelas setas diagonais. A tradução da pergunta concluída aparece abaixo do inglês, com a marca **PT**. Para desativá-la, use **Ajustes → Geral → Traduzir a pergunta no modo expandido**. Se o modelo de texto ainda estiver em preparação, você pode continuar lendo as perguntas nos dois idiomas após instalar esses pacotes.

Clique no alvo ao lado de uma fala para usá-la como pergunta. Se as sugestões estiverem disponíveis, o app também pede uma resposta para ela. Trocar o estilo ou gerar outra versão preserva a pergunta escolhida, mesmo após um “Okay”. A próxima pergunta reconhecida assume o foco.

## Atalhos globais

Use **Control + Command** e a letra indicada, mesmo com outro app em foco.

| Atalho | Ação | Quando usar |
| --- | --- | --- |
| ⌃⌘H | Mostrar ou recolher o painel | Sempre que o Hearly estiver aberto. Na primeira tentativa de recolher durante a captura, confirme como continuar. |
| ⌃⌘P | Pausar ou retomar | Durante captura ou simulação. Retomar a captura com o painel recolhido também o reabre. |
| ⌃⌘E | Expandir ou compactar | Durante transcrição ou simulação. |
| ⌃⌘R | Gerar sugestão | Em **Apple · Local**, com uma fala concluída e o modelo pronto. Na simulação, troca a resposta de exemplo. |

Nenhum atalho inicia uma sessão. Ao encerrar, o Hearly libera as combinações de sessão. Para experimentar sem usar o áudio do Mac, escolha **Fonte → Simulação** e clique em **Iniciar simulação**.

Em **Ajustes → Atalhos**, altere as teclas, desligue um comando ou use **Restaurar padrões**. Se uma alteração entrar em conflito, o Hearly mantém o atalho anterior. Para revisar um conflito detectado ao abrir o app ou iniciar uma sessão, clique com o botão direito na onda e escolha **Revisar atalhos em conflito…**. Troque a combinação ou libere-a no outro app e clique em **Tentar de novo**. Comandos locais de outros apps podem usar a mesma combinação sem aviso.

## Transcrição opcional pela OpenAI

1. Em **Ajustes → OpenAI**, cole sua chave pessoal da API da OpenAI e clique em **Salvar nas Chaves**. A chave fica nas Chaves do macOS. Salvar ou substituir a chave não inicia uma conexão.
2. No painel, mantenha **Áudio do Mac** ou selecione **Um aplicativo**. Selecione **Transcrição → OpenAI · Nuvem**. Esse modo oferece apenas transcrição. Use primeiro uma gravação própria. Em uma conversa, confirme a autorização para captura e envio ao provedor.
3. Clique em **Enviar e transcrever**. O som da fonte selecionada, inclusive outras abas audíveis, pode ser enviado. A fala parcial aparece em verde e o texto consolidado assume a cor normal. O microfone permanece desligado.
4. **Pausar** fecha a conexão e descarta a fala incompleta. **Retomar** abre uma conexão nova. Em caso de queda, use **Reconectar à OpenAI**. Ao encerrar, o Hearly volta ao modo padrão e permite salvar a transcrição.

O [gpt-live-transcribe](https://developers.openai.com/api/docs/models/gpt-live-transcribe) tem preço de referência de US$ 0,017 por minuto de áudio enviado em 17/12/2026. A [política de dados da OpenAI](https://developers.openai.com/api/docs/guides/your-data/) prevê até 30 dias de retenção padrão para registros de monitoramento de abuso. O Hearly não grava áudio em disco. A integração foi testada com áudio sintético e servidor simulado. Falta validar uma sessão real.

## Testar apenas a captura local

Selecione **Transcrição → Só medidor** para verificar o sinal sem usar os modelos.

### Áudio do Mac · padrão

1. Reproduza uma gravação própria. Abra o Hearly e clique em **Iniciar captura**. Não é necessário selecionar uma janela. Na primeira utilização, o macOS pode solicitar permissão para o áudio do sistema.
2. Observe o nível médio e o pico no medidor. Quanto mais próximo de 0 dBFS, mais alto o sinal. Um pico isolado próximo ao limite não comprova distorção.
3. Alterne o áudio entre dois aplicativos. Ambos devem aparecer no medidor. Abas, notificações e outros sons do sistema também podem entrar. Silencie as fontes que não deseja incluir.
4. Teste **Pausar**, **Retomar** e **Encerrar captura** no painel ou pelo clique direito na onda. A pausa interrompe a captura até a retomada manual.

Se o acesso for recusado, revise **Ajustes do Sistema → Privacidade e Segurança → Gravação de Tela e Áudio do Sistema**. O modo padrão usa o áudio do sistema sem solicitar a seleção de uma tela ou aplicativo.

### Um aplicativo · opcional

Em **Fonte → Um aplicativo**, selecione o app pelo macOS, confira o nome, confirme a autorização e clique em **Iniciar captura**. A seleção vale para o aplicativo inteiro, inclusive abas do mesmo navegador. Este modo usa o seletor do sistema e exige macOS 15.2 ou posterior. O sistema pode indicar compartilhamento de tela. O Hearly só consome a saída de áudio.

Pause o som do aplicativo escolhido e toque outro som em outro app. O medidor deve ficar sem sinal. Fechar o app selecionado deve interromper a captura. O Hearly não troca automaticamente para a captura global diante de erros. Para mudar de modo, encerre a sessão e use **Fonte**.

## Executar no Mac

Abra [Hearly.xcodeproj](../Hearly.xcodeproj) no Xcode, escolha o esquema **Hearly** e o destino **My Mac** e pressione ⌘R. O projeto usa Swift 6, requer o SDK do macOS 26 ou superior para compilar e tem como alvo macOS 15 ou superior. Também é possível compilar e testar pelo Terminal na raiz do projeto com o Xcode completo selecionado.

```sh
xcodebuild -project Hearly.xcodeproj -scheme Hearly -configuration Debug -destination 'platform=macOS' -derivedDataPath .build build test
open .build/Build/Products/Debug/Hearly.app
```

## Experimentar a simulação

1. Em **Fonte → Simulação**, escolha **Frontend** ou **Trabalho em equipe** e clique em **Iniciar simulação**.
2. Use a seta junto ao tempo para avançar. No cartão de sugestão, troque o estilo ou peça outra versão pela seta circular.
3. Expanda pelas setas diagonais para ler a tradução e consultar as perguntas em **Conversa**. Abra os ajustes pelo símbolo dos controles deslizantes.
4. Arraste pelo título. Use a onda na barra superior para recolher ou reabrir o painel. O clique secundário oferece pausa, retomada, encerramento e saída.
5. Se desativar a onda, abra o aplicativo novamente pelo Finder. Não há ícone permanente no Dock.

O código em `Core/` é compartilhado pelos alvos de app e de testes. `Hearly/` contém o ciclo de janelas e as telas. Consulte o [registro de validação](05-validacao.md) para os limites dos testes realizados.

## Protótipo de referência

Abra [docs/prototipo/index.html](prototipo/index.html) no navegador. No Terminal, a partir da raiz do projeto, use `open docs/prototipo/index.html`. Não há dependências para instalar.

1. Clique na onda do Hearly na barra superior simulada para recolher e reabrir o painel. Clique com o botão direito na onda para ver ações rápidas. Arraste o cabeçalho para experimentar outra posição.
2. Expanda pelas setas diagonais. Compare a leitura da pergunta, da tradução e da resposta. Troque **Natural** por **Curta** ou **Tópicos**.
3. Abra **Ajustes**, altere o tema e o tamanho do texto. Pause, retome ou encerre. Na tela de início, escolha outro perfil e simule uma nova sessão.

O cenário de fundo serve para avaliar a janela sobre uma mesa de trabalho. Somente os controles do Hearly são interativos. Recarregar a página restaura o exemplo inicial.
