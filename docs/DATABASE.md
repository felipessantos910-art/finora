# Banco de dados

A V1 usa SQLite com Drift. O arquivo é criado no diretório de documentos do aplicativo e recebe categorias padrão e uma linha de configurações na primeira abertura.

## Tabelas

| Tabela | Conteúdo |
| --- | --- |
| categories | Nome, tipo, ícone, cor, indicador de padrão e criação |
| money_transactions | Título, valor inteiro em centavos, tipo, categoria, descrição, data, criação, atualização, recorrência e notas |
| budgets | Categoria, limite mensal em centavos, mês, ano e datas |
| financial_goals | Nome, valores em centavos, data prevista, descrição e datas |
| recurring_transactions | Título, valor, tipo, categoria, frequência, datas e estado |
| settings_rows | Perfil, moeda, aparência, valores ocultos, onboarding e saldo inicial |

As referências entre tabelas são verificadas pelo SQLite. Índices atendem às consultas por data e categoria.

## Versão do esquema

O esquema inicial da V1 é 1. A V2 usa o esquema 2 e inclui a migração explícita. Uma atualização desconhecida interrompe a abertura e preserva o arquivo existente.

## Backup

O formato JSON usa uma versão própria e inclui todas as tabelas. A restauração valida o formato, os identificadores, as referências e os valores antes de substituir os registros em uma transação. O usuário confirma a substituição.

O arquivo exportado contém dados em texto legível.

## Esquema 2

As tabelas `budget_plans` e `budget_limits` armazenam períodos e limites por categoria. `goal_contributions` guarda o histórico de aportes. A tabela `settings_rows` recebe a cor de destaque e as preferências da tela inicial.

A migração 1 → 2 preserva as tabelas anteriores e converte cada orçamento mensal em um plano com um limite. A versão do JSON também passa a 2. Backups da versão 1 são aceitos e seus orçamentos são convertidos na restauração.

## Esquema 3

As tabelas `alert_settings` e `alert_receipts` armazenam preferências e leituras dos alertas. A migração 1 → 3 ou 2 → 3 preserva os registros anteriores. O backup JSON 3 inclui essas tabelas e aceita versões 1 e 2.

## Esquema 4

O esquema 4 acrescenta imagens às categorias e aos lançamentos, tags e dados de origem aos lançamentos, além de imagem de perfil, cor personalizada e organização do dashboard às configurações. Um índice auxilia a identificação de importações repetidas. As migrações a partir dos esquemas 1, 2 e 3 preservam os registros existentes. O backup JSON 4 aceita restauração das versões 1, 2 e 3.
