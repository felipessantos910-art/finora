# Arquitetura

A aplicação Flutter usa módulos por funcionalidade e uma camada de dados compartilhada.

## Camadas

- `lib/app` configura o aplicativo, as rotas GoRouter e a navegação inferior.
- `lib/features` reúne as telas de boas-vindas, início, transações, relatórios e configurações.
- `lib/core` concentra tema, componentes e apresentação monetária.
- `lib/domain` define modelos e regras financeiras em centavos.
- `lib/data` expõe operações e consultas ao restante do aplicativo.
- `lib/database` define o esquema Drift e o código gerado.
- `lib/services` contém a importação e a exportação de dados.
- `lib/shared` conecta os fluxos reativos ao Riverpod.

## Fluxo

As telas observam providers. Os providers acessam o repositório, que executa consultas Drift. Alterações no SQLite atualizam os fluxos observados pelas telas.

Consultas de totais e categorias são agregadas no banco. O histórico carrega inicialmente até 50 registros e permite ampliar a lista.

## Navegação

O GoRouter mantém as áreas Início, Relatórios, Transações e Perfil em uma rota com navegação inferior. A ação central abre o formulário de transação.

## V2

O módulo `features/planning` reúne orçamentos, metas, recorrências, categorias e análises. `PlanningRepository` concentra as operações e consultas do planejamento. Os providers Riverpod observam essas consultas e as preferências visuais.

O aplicativo processa recorrências na abertura, na retomada e na virada do dia enquanto estiver aberto. O processamento usa transações locais e avança a próxima data da regra.

## V3

O módulo `features/intelligence` reúne as telas de análises e gráficos. `AnalyticsRepository` agrega o histórico no SQLite. `AlertRepository` calcula avisos locais e persiste preferências e leituras. O exportador de relatórios gera PDF e CSV.

## V4

O módulo de personalização mantém a disposição do dashboard em um modelo de domínio serializado nas preferências. Os blocos observam os mesmos repositórios usados pelas telas de análise. O serviço de CSV interpreta os arquivos, prepara a prévia conjunta e grava a importação em uma transação SQLite. Imagens escolhidas pelo usuário são reduzidas e armazenadas localmente.
