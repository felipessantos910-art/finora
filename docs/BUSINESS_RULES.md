# Regras financeiras

## Valores

Valores monetários são inteiros em centavos. A apresentação usa a moeda selecionada e a localização pt_BR. Alterar a moeda muda a unidade exibida, sem conversão.

## Saldo e períodos

O saldo disponível soma o saldo inicial às entradas realizadas e subtrai as saídas realizadas até hoje. O saldo inicial não é registrado como receita.

Transações com data posterior a hoje são identificadas como agendadas e ficam fora dos totais realizados. Os intervalos de consulta usam início inclusivo e fim exclusivo.

## Comparações

A variação usa a diferença entre o resultado atual e o anterior, dividida pelo valor absoluto do resultado anterior. Quando a base anterior é zero, a interface informa que não há base para comparação.

A média de despesas é calculada pelo total dividido pela quantidade de despesas, com arredondamento ao centavo mais próximo.

## Validação

Uma transação exige valor positivo, título e categoria compatível com seu tipo. O título pode ser preenchido automaticamente com o nome da categoria. A exclusão de uma transação requer confirmação.

## Planejamento da V2

Os orçamentos somam despesas realizadas de cada categoria dentro do intervalo selecionado. O fim do intervalo é exclusivo. Despesas futuras não entram no valor consumido.

Os aportes alteram o valor acumulado da meta e mantêm um histórico próprio. Eles não criam lançamentos no saldo.

Recorrências semanais, mensais e anuais usam a data inicial como referência. Em meses curtos, a data é ajustada ao último dia disponível. O processamento avança a próxima execução e respeita a data final.

## Análises da V3

Candles usam o saldo de abertura, os extremos e o fechamento dos lançamentos realizados. O mapa soma o valor absoluto de entradas e saídas por dia. Projeções são estimativas identificadas e usam meses completos. As regras detalhadas estão em [Dashboard e análises](DASHBOARD_V3.md).

## Comparações da V4

No mês atual, receitas, despesas e resultado são comparados com os mesmos dias do mês anterior, limitados ao último dia daquele mês. Meses concluídos são comparados integralmente. O saldo acumulado usa o fechamento do mês anterior como referência.
