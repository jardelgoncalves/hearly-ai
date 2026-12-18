# Produto e fluxos

[Índice](../README.md) · [Interface](02-interface.md) · [Plano](../ROADMAP.md)

## Objetivo do primeiro uso

Durante uma conversa em inglês, identificar a pergunta e encontrar em poucos segundos uma forma de respondê-la com palavras familiares. A pessoa decide o que dizer. O Hearly não envia mensagens, fala na chamada ou responde por ela.

A interface é em português brasileiro. Perguntas e sugestões permanecem em inglês, com tradução opcional da pergunta. O primeiro cenário de validação é um treino com gravação própria. Em uma entrevista, confirme previamente se os participantes permitem a captura, o processamento e o uso de assistência.

## Escolha de fonte

O padrão ao abrir o Hearly é **Áudio do Mac**. A pessoa decide quais programas e abas manter com som. Iniciar confirma a autorização indicada no painel e abre a captura global. A captura de um único aplicativo é uma opção para quem deseja limitar a fonte. Cancelar o seletor ou perder o aplicativo escolhido nunca deve iniciar a captura global. A simulação continua disponível em Fonte.

Em sistemas compatíveis a escolha inicial é **Apple · Local**. A transcrição em inglês funciona independentemente da disponibilidade do Apple Intelligence. O app permite escolher **Só medidor** ou **OpenAI · Nuvem**. Nunca recorrer à nuvem sem escolha e confirmação explícitas.

## Percurso principal

1. **Abrir.** A primeira execução apresenta um painel pequeno junto ao ícone da barra de menus. Não pedir permissões, abrir em tela cheia ou capturar áudio na inicialização.
2. **Preparar.** Em Ajustes, cadastrar um perfil, descrever a vaga, colar experiências relevantes, escolher nível de inglês e configurar a credencial. Oferecer um perfil de demonstração claramente identificado, isolado dos dados reais.
3. **Conferir.** Na tela inicial, revisar perfil, fonte, estado do microfone e destino dos dados. Mostrar o provedor e quais dados serão enviados. Se faltar algo, oferecer a ação específica para configurar. Exigir confirmação de uso autorizado antes de iniciar cada sessão real.
4. **Iniciar.** Pedir somente as permissões necessárias à fonte escolhida. Exibir “Conectando…” até a fonte e a transcrição estarem prontas. Se a fonte escolhida desaparecer, interromper e pedir nova seleção. Nunca mudar silenciosamente para todo o sistema.
5. **Acompanhar.** Mostrar a fala parcial e depois a pergunta consolidada. Exibir a sugestão à medida que chega. Manter o texto legível enquanto a pessoa fala. No modo expandido, oferecer tradução e turnos recentes.
6. **Ajustar.** Trocar a forma da resposta ou gerar outra versão sem apagar a pergunta. O painel não abre, muda de tamanho ou ganha foco ao receber conteúdo.
7. **Concluir.** Encerrar interrompe as fontes, cancela as solicitações e descarta a conversa da memória. Voltar à tela inicial com o perfil selecionado. Sair do Hearly também realiza essa limpeza.

## O que muda com cada comando

| Ação | Painel e barra | Captura, rede e conteúdo |
| --- | --- | --- |
| Recolher | Oculta o painel. A onda continua com o marcador da sessão. | Mantém a sessão. Na primeira vez com áudio ativo, explicar que a captura continua e oferecer **Pausar e recolher**. |
| Reabrir | Recupera a mesma janela, posição e modo. | Não cria outra conexão nem reinicia o relógio. |
| Pausar | Mostra “Em pausa” e congela o relógio. | Para as fontes, cancela envios e geração. Preserva somente os turnos já aceitos em memória. |
| Retomar | Passa por “Conectando…” e volta a “Ouvindo”. | Reinicia a partir do áudio atual. Não reenvia áudio anterior. |
| Encerrar | Volta ao início, com o indicador inativo. | Libera a sessão e limpa dados transitórios. Não exige confirmação para parar. |
| Sair do Hearly | Remove painel e ícone. | Executa o encerramento mesmo com o painel oculto. |

Ao pausar, descartar a fala incompleta. A ação manual para gerar novamente fica disponível ao retomar. A pausa não desfaz dados já enviados.

## Escopo por entrega

**Primeira versão utilizável.** Barra de menus e painel compacto/expandido, uma fonte de áudio do sistema, transcrição em inglês, perfil local editável por texto, credencial pessoal, modos Curta, Natural e Tópicos, geração automática e manual, pausa e encerramento. Microfone desligado e sem histórico persistente.

**Versão 0.5.1.** Tradução no painel expandido, perfis múltiplos e importação de PDF e TXT com revisão.

**Versão 0.5.2.** Atalhos globais configuráveis para mostrar ou recolher o painel, pausar ou retomar, alternar o tamanho e pedir uma sugestão. O início da captura continua explícito pelo painel.

**Versão 0.5.3.** Retomada manual depois de uma falha recuperável da transcrição local. Preservar a fonte e as falas concluídas. Pausar a captura quando o Mac anunciar o repouso.

**Versão 0.5.4.** Treino por texto com o modelo local e o perfil selecionado. Identificação de perguntas interrompidas, reformulações e pedidos de explicação.

**Evolução prevista.** Microfone opcional em canal separado, estilos Técnica, Detalhada e STAR, simplificação e histórico local opcional com exclusão e exportação. A prévia antecipa algumas dessas interações.

**Fora do primeiro ciclo.** Cadastro de conta, integração com calendários, publicação na loja, assinaturas, sincronização em nuvem e versões para outras plataformas. Não há requisito de compatibilidade universal com aplicativos de reunião ou de ocultação em compartilhamentos de tela.

## Reações a problemas

| Condição | Mensagem e recuperação |
| --- | --- |
| Falta contexto | “Adicione uma experiência para personalizar a resposta.” Oferecer **Editar perfil** ou uma pergunta de esclarecimento. |
| Sem permissão | “O Hearly precisa acessar o áudio selecionado.” Oferecer **Abrir Ajustes do Sistema** e **Tentar novamente**. |
| Sem sinal | “Sem áudio nesta fonte.” Mostrar o medidor e **Verificar fonte**. Silêncio não encerra a sessão. |
| Rede indisponível | Suspender a captura se a transcrição cair. Mostrar **Reconectar** e **Encerrar**. Não acumular áudio para envio posterior. |
| Geração indisponível | Preservar a transcrição se ainda funcionar. Mostrar **Tentar novamente** junto à pergunta afetada. |
| Chave recusada ou limite atingido | Parar novas tentativas automáticas. Mostrar **Revisar conexão** sem expor a chave. |
