# Dashboard e análises da V4

A tela inicial reúne blocos Flutter independentes. Em Perfil, Personalização, Editar tela inicial, é possível ordenar os blocos pelo identificador de arraste, ativá-los ou ocultá-los e salvar uma disposição em lista ou grade. Na grade, cada bloco pode ocupar a largura total ou metade. Em telas estreitas, os blocos ocupam a largura disponível. O espaçamento compacto e a restauração do padrão também ficam no editor.

A cor de destaque aceita um valor hexadecimal de seis dígitos, como `#21E68C`, ou RGB, como `rgb(33,230,140)`. Os controles deslizantes ajustam os canais individualmente. A preferência é salva no banco local.

## Trading View

Cada candle representa o saldo acumulado no intervalo escolhido. A abertura é o saldo anterior ao intervalo, o fechamento soma as movimentações realizadas e os extremos consideram a ordem dos lançamentos. O volume é a soma dos valores absolutos das entradas e saídas. Dias sem lançamentos mantêm o saldo anterior.

Selecione Dia, Semana ou Mês e toque em um candle para consultar datas, abertura, fechamento, máxima, mínima, volume e quantidade. O gráfico oferece zoom, navegação por arraste e controle deslizante. Movimentações futuras ficam fora do saldo realizado. O gráfico e os valores são ocultados quando a privacidade de valores está ativa.

## Pesquisa

Em Transações, abra Filtros para selecionar nome, tag, categoria, arquivo de origem, período e faixa de valor. O resumo considera todos os registros que correspondem aos filtros, mesmo quando a lista ainda não carregou todas as páginas. Lançamentos agendados também aparecem no histórico e no resumo dos filtros.

## Imagens

O perfil, as categorias e os lançamentos aceitam imagens da galeria ou de arquivos. Para imagens do Flaticon, Unsplash ou de outro site, informe o link HTTPS direto do arquivo. O aplicativo baixa a imagem somente quando o usuário escolhe essa opção, reduz suas dimensões e guarda uma cópia local. Verifique as condições de uso e atribuição de cada imagem na origem.

## CSV

Em Perfil, Movimentações em CSV, selecione vários arquivos ou adicione arquivos à mesma prévia. É possível importar sem cabeçalho desativando a opção correspondente. As seis colunas esperadas são `Data,Hora,Tipo de transação,Nome,Detalhe,Valor`. Com cabeçalho, a ordem das colunas pode variar. Sem cabeçalho, use a ordem indicada.

São aceitas datas AAAA-MM-DD e DD/MM/AAAA, horários HH:MM ou HH:MM:SS e valores com sinal. Um sinal positivo indica entrada e um negativo indica saída. Valores sem sinal exigem um tipo reconhecido como entrada, receita, income, saída, despesa ou expense. Arquivos com vírgula ou ponto e vírgula como separador são aceitos. Campos com separadores ou quebras de linha devem estar entre aspas.

A prévia mostra os totais dos registros selecionados e indica possíveis duplicatas. A comparação usa data, hora, tipo, nome, detalhe e valor, preservando ocorrências repetidas dentro do mesmo arquivo. A opção de incluir possíveis duplicatas permite importar novamente quando necessário. Os registros guardam o nome do arquivo de origem. Na exportação, o cabeçalho é opcional e o CSV inclui horário e valores com sinal.

O backup JSON inclui as imagens, tags, preferências e informações de origem. A importação CSV não converte moedas.
