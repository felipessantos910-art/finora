# Histórico de alterações

## 5.0.0

- Redesenho da entrada, configuração inicial, carteira no início e configurações.
- Carteiras independentes com moedas fiduciárias e criptoativos, ícones e imagens locais.
- Relatórios, análises e planejamento por carteira, com visão geral agrupada por moeda.
- Importação CSV incremental com prévia e retomada de lotes preparados.
- Esquema SQLite e backup JSON 5 com migração dos dados anteriores.
- As versões V1 a V4 permanecem independentes.

## 4.0.0

- Trading View com seleção de período, valores OHLC, volume e navegação no gráfico.
- Importação conjunta e exportação CSV com cabeçalho opcional e identificação de possíveis duplicatas.
- Pesquisa por nome, tag, categoria e arquivo com resumo dos resultados.
- Fotos de perfil, imagens de categorias e lançamentos, cor HEX ou RGB e editor do dashboard.
- Comparação mensal com dias equivalentes no mês em andamento.
- Esquema SQLite e backup JSON 4 com migração dos dados anteriores.
- Nenhuma funcionalidade foi removida. As versões anteriores permanecem independentes.

## 3.0.0

- Dashboard responsivo com navegação mensal, indicadores e atalhos.
- Trading View com candles, volume, média móvel, zoom e comparação.
- Mapa de calor filtrável com detalhes por dia.
- Distribuição por categoria, evolução mensal e tendências de receitas e despesas.
- Relatórios personalizados com exportação PDF e CSV.
- Compromissos futuros e alertas locais configuráveis.
- Esquema SQLite 3 e migração dos esquemas 1 e 2. Backup JSON 3 com importação de versões anteriores.
- Nova ordem de navegação e componentes gráficos nativos Flutter.
- Nenhuma versão anterior foi alterada. Os alertas aparecem dentro do aplicativo.


## 2.0.0

### Funcionalidades

- Orçamentos com períodos personalizáveis e limites por categoria, progresso e valor restante.
- Metas com data opcional, aportes e histórico.
- Recorrências semanais, mensais e anuais com pausa, reativação e criação de lançamentos ao abrir o aplicativo.
- Categorias editáveis com ícones e cores, além de análises locais de despesas.
- Cor de destaque e seções da tela inicial personalizáveis.

### Interface e dados

- Novas telas de planejamento integradas à navegação existente.
- Esquema SQLite 2 com migração de configurações e conversão dos orçamentos mensais existentes.
- Backup JSON 2 inclui os novos dados e aceita restauração de arquivos JSON 1.

### Compatibilidade e limitações

- A V2 mantém o identificador Android da V1 para atualização do aplicativo. A migração acontece na primeira abertura.
- Recorrências são processadas enquanto o aplicativo está aberto e na retomada. Não há serviço em segundo plano.
- Aportes acompanham metas e não criam transações no saldo.
- Os arquivos JSON exportados contêm dados em texto legível.

## 1.0.0

- Primeira versão funcional com perfil local, início, transações, histórico e relatórios.
- Temas, ocultação de valores e backup JSON.
- Esquema SQLite 1 e interface Android com navegação inferior.
- Análise estática e 14 testes locais aprovados. APK release compilado.
