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

O esquema inicial é 1. Alterações futuras exigirão uma migração explícita. Uma atualização desconhecida interrompe a abertura e preserva o arquivo existente.

## Backup

O formato JSON usa uma versão própria e inclui todas as tabelas. A restauração valida o formato, os identificadores, as referências e os valores antes de substituir os registros em uma transação. O usuário confirma a substituição.

O arquivo exportado contém dados em texto legível.
