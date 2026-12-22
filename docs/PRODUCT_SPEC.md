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
