# Interface do macOS

[Índice](../README.md) · [Prévia interativa](prototipo/index.html) · [Ciclo da sessão](01-produto.md)

## Um painel ao lado da chamada

A área de maior contraste pertence à frase que será dita. A pergunta dá contexto logo acima. O estado da sessão permanece visível no rodapé. A mesa, o relógio do sistema e a barra simulada na prévia pertencem ao cenário de demonstração. No app, o macOS fornece a barra, a sombra da janela e os menus.

### Acesso pela barra de menus

- Usar uma onda de cinco traços arredondados, com o segundo e o quarto mais altos. Desenhar a marca em uma área de 18 × 18 pt, como imagem monocromática de modelo. Dentro do painel, a mesma marca usa o verde primário.
- Clique principal alterna o painel. Clique secundário oferece **Mostrar/Ocultar Hearly**, **Iniciar…**, **Pausar/Retomar**, **Encerrar sessão**, **Ajustes…** e **Sair do Hearly**. Mostrar somente ações aplicáveis. Iniciar abre a conferência da sessão.
- Em repouso, usar a onda simples. Durante a captura, adicionar ponto sólido. Em pausa, duas barras. Em caso de bloqueio, exclamação. O texto de ajuda e o nome acessível incluem o estado, por exemplo “Hearly, ouvindo áudio do sistema”.
- Não reservar espaço fixo no Dock por padrão. Abrir novamente pelo Finder ou Spotlight deve recuperar o painel, inclusive em telas com a barra cheia. Oferecer em Ajustes a opção de exibir o ícone da barra, ativa por padrão, com instrução de reabertura.
- Primeira abertura sob o ícone, com 10 pt de folga e margem lateral mínima de 12 pt. Permitir arrastar pelo cabeçalho. Após mover, restaurar posição por monitor e tamanho por modo. Se um monitor desaparecer, trazer a janela inteira de volta à área útil disponível.

### Tamanhos propostos

Medidas em pontos lógicos, sem contar a sombra. Nenhuma tela deve iniciar maximizada.

| Superfície | Dimensão inicial | Conteúdo |
| --- | --- | --- |
| Início | 480 × 390 | Perfil, fonte, privacidade e início da sessão. |
| Compacto, padrão | 480 × 390 | Pergunta, resposta, estilo e controles. Ocupa cerca de 14% da área de uma tela de 1440 × 900 pt. |
| Expandido | 580 × 560 | Acrescenta tradução opcional da pergunta, perfil e acesso à conversa recente. |
| Ajustes | 480 × 544 | Janela auxiliar única com abas Geral, Perfis, Apple, OpenAI e Atalhos. |

Permitir redimensionar a sessão de 360 × 280 até 900 × 860, limitando sempre à área útil do monitor. Preservar o canto superior mais próximo da borda ao expandir. Manter cabeçalho e rodapé fixos. Se o conteúdo exceder a altura, rolar o miolo, com indicador de que há mais texto. Nunca reduzir automaticamente a fonte nem truncar a resposta. Conservar a posição de quem está lendo quando chegar novo texto.

O menu de tamanho do cabeçalho e os ajustes gerais oferecem [três tamanhos por modo](guia.md#ajustar-o-painel). Ao encerrar com texto, a revisão contém uma área rolável e mantém as três ações visíveis.

## Leitura compacta

Na sessão Apple com sugestão, o cabeçalho mostra a fonte e o processamento local ao lado da marca. A pergunta ocupa duas linhas com rolagem própria. O cartão abaixo reserva a área de maior contraste para a resposta em inglês. O rodapé mantém o estado, a duração, a pausa e o encerramento no mesmo lugar.

- Quando a resposta excede a altura disponível, aparecem as setas **Trecho anterior** e **Próximo trecho**. Cada avanço preserva uma linha de contexto quando há espaço. A opção Reduzir Movimento desativa a animação. A simulação usa os mesmos controles de leitura.
- Na sessão Apple ao vivo, o cadeado fica disponível ao terminar a geração. Travar conserva a pergunta e a sugestão em memória e mantém a transcrição ativa. O cadeado verde e o botão **Voltar ao vivo** indicam esse estado. **Ver nova** aparece quando há outra sugestão disponível.
- A trava substitui os controles de estilo e geração pelo retorno à leitura ao vivo. Expandir, pausar, interromper a captura ou encerrar a sessão desfaz a trava.

## Medidor de captura local

Em **Preparar sessão**, o padrão é **Áudio do Mac**, com microfone desligado. No modo **Só medidor**, o botão verde **Iniciar captura** confirma a autorização e inicia a medição sem seletor. Em Fonte, oferecer também **Um aplicativo** com confirmação após o seletor nativo, e **Simulação** com perfil de treino. A janela compacta apresenta nível médio, pico recente, frequência e canais recebidos. As barras vão de −60 até 0 dBFS, com tons de advertência perto do limite. Com Reduzir Movimento, substituí-las por estado textual. Manter pausa e encerramento visíveis. Enquanto a captura está em uso, a onda aparece na barra mesmo se a preferência geral estiver desligada.

Se uma sessão Apple sofrer sobrecarga ou interrupção do transcritor, o painel reabre com o aviso **Transcrição interrompida**. **Retomar no Mac** continua com a mesma fonte. **Encerrar** oferece revisão da transcrição disponível. Durante a interrupção, os atalhos de sessão ficam livres.

## Treino por texto

Em **Ajustes → Apple**, o botão **Testar por texto** aparece quando o modelo está pronto. A janela de 450 × 404 pt identifica o perfil, informa que o treino dispensa áudio e traz uma pergunta editável. Escolha o estilo e clique em **Gerar**. A resposta pode ser selecionada e rolada. **Limpar** cancela a geração e descarta o contexto. Fechar pelo botão ou com Esc também limpa o treino.

**Sem confirmação** aparece em âmbar quando há indícios de que a experiência ou o número não constam do perfil. O treino explica o motivo no rodapé e o painel ao vivo oferece uma dica sobre o aviso. No painel compacto com sugestão, a pergunta em foco permanece visível após confirmações breves. Com a leitura destravada, o texto parcial da nova fala tem prioridade temporária. Para consultar outros trechos, expandir o painel.

## Perfis locais

O menu **Perfil** aparece na preparação em **Apple · Local** e na confirmação por aplicativo. A tela **Ajustes → Perfis** marca o perfil ativo em verde e inclui criação, edição, exclusão com confirmação e uso sem perfil. O formulário de 460 × 414 pt alterna entre o rascunho e a revisão de texto. Cancelar a revisão preserva o rascunho. Durante captura e pausa, a edição e a seleção ficam bloqueadas.

## Transcrição em inglês

O menu **Transcrição** começa em **Apple · Local** no macOS 26 ou posterior. A ação é **Iniciar transcrição**. O painel mostra as falas e uma sugestão local em inglês, com seleção de estilo, nova versão e expansão. Se o modelo de texto estiver indisponível, o aviso abre a aba Apple sem interromper o áudio.

No modo Apple expandido, o alvo verde identifica a fala selecionada. Clicar no alvo de outra fala concluída permite usá-la como pergunta. **PT** identifica a tradução abaixo do original. Se faltarem idiomas, o link abre **Ajustes → Apple**, onde **Baixar** chama a confirmação do macOS. A fala parcial nunca inicia a tradução.

Ao escolher **OpenAI · Nuvem**, o painel mostra a OpenAI como destino, informa a cobrança e muda a ação para **Enviar e transcrever**. No modo por aplicativo, mudar a opção invalida a confirmação anterior. Em **Ajustes → OpenAI**, usar um campo protegido e permitir salvar, substituir ou remover a chave.

Durante a transmissão, exibir fonte, idioma e provedor no topo e manter tempo, pausa e parada no rodapé. A fala parcial em verde é substituída pela conclusão no mesmo lugar. Na perda de rede, mostrar uma ação de reconexão. Se faltar a credencial, abrir a aba correspondente por **Revisar conexão**.

## Composição da sessão

1. **Cabeçalho** — marca, Hearly, alternância de tamanho, ajustes e recolher. A região livre permite arrastar. Quando fixado acima de outras janelas, clicar na chamada não fecha o painel. O padrão proposto é fixado, com opção de desligar.
2. **Pergunta** — ícone de fala e origem “Entrevistador”. Texto em inglês. Parcial em tom secundário. No expandido, tradução menor logo abaixo quando disponível. Para áudio misto, usar “Áudio do sistema”.
3. **Sugestão** — superfície tonal única, sem cartões aninhados. Estrela e rótulo “Sugestão”, seletor de estilo à direita, resposta em fonte maior e ação de nova versão. Em espera, “Aguardando uma pergunta…”. Evitar piscadas e simulação letra a letra.
4. **Rodapé** — onda, estado por extenso e duração em dígitos tabulares. Pausar/Retomar e Encerrar permanecem acessíveis. Encerrar usa o quadrado de parada, com nome e dica explícitos.
5. **Conversa** — no expandido, consultar os últimos turnos sem sair da sessão. Voltar à sugestão em um clique. A consulta não altera o contexto nem grava histórico.

Durante uma sessão, mudanças de perfil, fonte ou provedor exigem encerrá-la primeiro. Aparência, estilo e atalhos podem mudar imediatamente.

## Atalhos globais

Em **Ajustes → Atalhos**, cada linha tem um interruptor, um seletor de modificadores e outro de letra ou dígito. **Restaurar padrões** reativa os quatro comandos. O menu da onda e as dicas dos botões exibem as combinações ativas. Consulte a [lista de atalhos](../README.md#atalhos-globais).

Ao tentar substituir um atalho por uma combinação indisponível, a janela explica o motivo e preserva a combinação anterior. Em caso de conflito ao ativar um comando, a linha exibe **Tentar de novo**. A lista rola se houver vários avisos. As ações continuam disponíveis pelos controles do painel.

## Idioma da interface

Ajustes gerais oferecem **Português** e **English**. A preferência é independente do tema, do perfil e do reconhecimento de fala. O texto do botão local é **Iniciar transcrição** ou **Start transcription**. No modo de nuvem, o botão continua indicando o envio de áudio.

## Paleta semântica

Usar cores sRGB opacas como referência. Padrão inicial escuro, com opções Claro e Sistema. O verde é a cor primária da marca, dos botões Iniciar e Retomar, das seleções e da indicação de sessão ativa. Reservar coral para parada ou falha.

| Uso | Escuro | Claro |
| --- | --- | --- |
| Painel | `#08090A` | `#F6F6F7` |
| Controles neutros | `#1D1E20` | `#DFDFE1` |
| Fundo da sugestão | `#151617` | `#FFFFFF` |
| Texto principal | `#F7F7F7` | `#1C1C1D` |
| Texto secundário | `#B8B9BD` | `#545457` |
| Verde primário e foco | `#60E49B` | `#086937` |
| Texto sobre ação preenchida | `#092B17` | `#FFFFFF` |
| Em pausa | `#F8CB81` | `#835000` |
| Encerrar ou erro | `#FF9B9F` | `#AC243E` |
| Divisor decorativo | `#2B2C2F` | `#D5D5D7` |

### Fundo do painel

Usar cinza neutro sobre o material de janela do macOS com desfoque atrás do painel. A camada cinza tem 94,6% de opacidade no tema escuro e 82% no claro sobre o material nativo. A transparência afeta somente o fundo. Controles, texto e cartão da sugestão permanecem opacos. Usar cinza sólido com Reduzir Transparência ou Aumentar Contraste. Na prévia web, aproximar o efeito com 90% de opacidade sobre o fundo desfocado.

### Tipografia e acabamento

- Fonte de sistema do macOS. A preparação usa título de 24 pt, linhas de 15 pt e ação de 44 pt de altura. Em janelas menores, usa título de 20 pt, linhas de 13 pt e ação de 38 pt. Marca 16 pt semibold, origem e estado 12 pt medium, pergunta 15/20 pt regular, sugestão 18/25 pt medium, tradução e botões 13/18 pt. Permitir ajustar a sugestão entre 16 e 24 pt.
- Grade de 4 pt, margens de 16 pt, intervalo de 8 a 12 pt, raio externo de 20 pt, sugestão de 14 pt e controles de 8 pt. Alvos de pelo menos 28 × 28 pt. Preferir símbolos do sistema com dicas a texto repetitivo.
- Transições de 120 a 180 ms somente por ação da pessoa. O medidor responde ao nível real. Em silêncio, fica imóvel. Com Reduzir Movimento, usar leitura estática de estado. Sem gradientes atrás da fala.
- Manter contraste mínimo de 4,5 para 1 no texto normal e 3 para 1 em símbolos funcionais. Usar fundo opaco em Reduzir Transparência. Com Aumentar Contraste, reforçar contornos necessários e validar nos dois temas.
- Ordem de navegação de cima para baixo, com foco visível. VoiceOver anuncia origem e pergunta consolidada, depois a sugestão completa uma vez, sem ler cada fragmento. Usar idioma en-US para falas e o idioma selecionado para controles. A edição explícita em Ajustes aceita foco. A chegada de uma fala nunca o desloca.

## Limites da prévia

O HTML demonstra a hierarquia, os dois tamanhos, os temas e os controles de sessão com conteúdo fictício. O menu de clique secundário simula as ações da sessão e os ajustes. A saída do processo, o controle de Spaces, a persistência, o foco entre apps, as permissões e a captura serão testados no aplicativo nativo. A prévia já abre em sessão para facilitar a comparação. O aplicativo real começa inativo.
