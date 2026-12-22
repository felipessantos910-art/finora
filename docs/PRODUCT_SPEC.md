# Especificação do produto

## Objetivo

Finora organiza receitas e despesas pessoais informadas manualmente. A V1 é destinada a Android e usa dados locais.

## Escopo da V1

- Boas-vindas e perfil local com nome, moeda e saldo inicial.
- Início com saldo disponível, comparação mensal, totais, gráfico e transações recentes.
- Criação, edição, detalhes e exclusão de transações.
- Histórico com busca, filtros de tipo, período, categoria e valor, além de ordenação.
- Relatórios de resumo, despesas por categoria e evolução mensal.
- Aparência escura, clara ou do sistema e preferência de ocultação de valores.
- Exportação e restauração de backup JSON com confirmação.
- Exclusão dos dados locais com duas confirmações.

## Limites

Não há integração bancária, pagamentos, transferências, conta online ou serviços financeiros externos. A V1 não oferece autenticação biométrica nem backup protegido por senha. O JSON exportado é legível.

Orçamentos, metas e recorrências têm tabelas previstas para evolução e fazem parte do formato de backup. Suas telas e operações próprias pertencem ao planejamento da V2.

## Escopo da V2

A V2 adiciona orçamentos por período e categoria, metas com histórico de aportes, recorrências, categorias personalizadas, análises locais e opções visuais para a tela inicial. A V1 continua disponível em seu próprio diretório.

## Referência de ferramentas

A seleção de ferramentas da V2 foi inspirada no [Cashew](https://github.com/jameskokoska/Cashew) e em sua [interface web](https://budget-track.web.app/). As telas e a implementação da V2 foram desenvolvidas no próprio projeto. A versão mantém o funcionamento local do Finora.

## Escopo da V3

A V3 organiza a interface em um dashboard responsivo e uma central de análises. Os gráficos, relatórios e alertas usam os registros locais. Consulte [Dashboard e análises](DASHBOARD_V3.md) para as regras.
