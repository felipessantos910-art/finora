# Dashboard e análises da V3

A referência visual fornecida está em [dashboard_neon_v3.png](../assets/reference/dashboard_neon_v3.png). Os recortes fornecidos em `elementos/dashboard_financeiro_neon_elementos/` foram usados como orientação de composição. A interface do aplicativo usa widgets, ícones e gráficos desenhados em Flutter. A imagem de referência não é carregada nas telas.

## Organização

O início apresenta o mês selecionado, saldo ao fim do período, receitas, despesas, comparação e resultado. O saldo atual considera os registros realizados até hoje. As ferramentas aparecem em cartões responsivos. Ao rolar, há resumos de candles, mapa de calor, categorias, tendências e transações.

A navegação inferior oferece Início, Transações, Adicionar, Análises e Perfil. A central de análises abre os módulos completos.

## Candles

Cada intervalo usa o saldo inicial somado aos registros anteriores como abertura. Os lançamentos do intervalo determinam fechamento, máxima e mínima. Como as transações têm uma data, a ordem dentro do dia usa a criação e o identificador. O volume soma receitas e despesas em centavos.

O gráfico oferece intervalos diários, semanais e mensais, seleção de candle, média móvel de cinco intervalos, zoom, navegação e comparação. Datas futuras ficam fora da série realizada.

## Mapa de calor e categorias

A intensidade do mapa corresponde à soma de receitas e despesas do dia, ajustada ao maior valor do período filtrado. A seleção abre o total, as categorias e os registros do dia. Filtros de tipo, categoria e data afetam os resultados.

A distribuição por categoria usa despesas realizadas. Cada categoria abre sua evolução mensal e as movimentações do período.

## Tendências e relatórios

As linhas mensais mostram receitas e despesas reais. A estimativa de resultado do mês seguinte ao período usa a média dos até três meses completos selecionados e aparece identificada como estimativa.

Os relatórios oferecem períodos semanais, mensais, anuais e personalizados, filtros e comparação. PDF e CSV são gravados mediante escolha do usuário.

## Alertas e planejamento

Os alertas são exibidos no aplicativo e podem ser ativados por tipo. Eles incluem limites ultrapassados, aumento de despesas de pelo menos 50% em 30 dias, despesas previstas nos próximos sete dias, metas alcançadas e despesas de pelo menos o dobro da média anterior da categoria. A regra de desvio exige três registros anteriores e valor mínimo de 1.000 centavos.

Os avisos são recalculados enquanto o aplicativo está aberto e na retomada. A V3 não agenda notificações do sistema em segundo plano. Os compromissos futuros exibem receitas e despesas registradas para 7, 30 ou 90 dias.
