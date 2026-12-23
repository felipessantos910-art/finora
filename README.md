# Finora

O Finora é um organizador financeiro pessoal para Android. Ele ajuda a registrar receitas e despesas, acompanhar saldos e entender os gastos por meio de relatórios, gráficos e planejamento.

Codado com IA, design feito por mim. Estou apenas me divertindo com IA e explorando ideias. Sou apenas um entusiasta.

Se quiser modificar o Finora, fique à vontade. Vou gostar de ver suas ideias e melhorias. Contribuições e forks são bem-vindos!

## O que o aplicativo faz

- Registra entradas e saídas manualmente e organiza os dados em carteiras e categorias.
- Mostra saldos, gráficos, comparações e relatórios de cada carteira.
- Oferece orçamentos, metas, recorrências e análises locais.
- Importa e exporta movimentações em CSV e permite backup e restauração em JSON.
- Permite personalizar a tela inicial, a cor de destaque e os ícones das carteiras.

Os dados financeiros ficam no dispositivo. O app não conecta contas bancárias, realiza pagamentos ou transfere dinheiro. Carteiras de moedas diferentes são apresentadas separadamente, sem cotação automática.

## Capturas do aplicativo

As imagens foram extraídas de uma gravação do app. Dados pessoais e financeiros visíveis foram ocultados.

| Boas-vindas | Painel | Nova transação |
| --- | --- | --- |
| <a href="docs/screenshots/01-boas-vindas.png"><img src="docs/screenshots/01-boas-vindas.png" alt="Tela de boas-vindas do Finora" width="210"></a> | <a href="docs/screenshots/03-painel.png"><img src="docs/screenshots/03-painel.png" alt="Painel com valores ocultados" width="210"></a> | <a href="docs/screenshots/04-transacao.png"><img src="docs/screenshots/04-transacao.png" alt="Formulário de nova transação" width="210"></a> |

[Ver todas as capturas](docs/screenshots/README.md)

## Imperfeições e cuidados

O código foi desenvolvido com auxílio de IA e ainda pode conter erros de cálculo, importação ou interface. Alguns rótulos do resumo podem ficar próximos em telas menores. Confira os resultados antes de usá-los para decisões financeiras e mantenha uma cópia dos seus dados.

O backup JSON contém dados legíveis. A instalação e o desempenho no Infinix Smart 8 ainda precisam de validação física. O APK publicado usa assinatura de desenvolvimento.

[Baixar a release V5.0.0](https://github.com/felipessantos910-art/finora/releases/tag/v5.0.0)

O projeto está disponível sob a [licença MIT](LICENSE). Veja também as [instruções para contribuir](CONTRIBUTING.md).

## Versões

- [V1](V1/README.md) contém a primeira versão funcional, 1.0.0.
- [V2](V2/README.md) acrescenta planejamento e personalização, 2.0.0.
- [V3](V3/README.md) acrescenta o dashboard e a central de inteligência, 3.0.0.
- [V4](V4/README.md) acrescenta importação conjunta, personalização e melhorias nos gráficos, 4.0.0.
- [V5](V5/README.md) acrescenta carteiras independentes, moedas e importação incremental, 5.0.0.
- [Roteiro](ROADMAP.md) reúne os próximos passos.

Cada versão é um projeto Flutter independente. A V1 permanece disponível para execução e compilação.

## Documentação

- [Especificação](docs/PRODUCT_SPEC.md)
- [Arquitetura](docs/ARCHITECTURE.md)
- [Banco de dados](docs/DATABASE.md)
- [Design system](docs/DESIGN_SYSTEM.md)
- [Regras financeiras](docs/BUSINESS_RULES.md)
- [Testes](docs/TESTING.md)
- [Estado do projeto](PROJECT_STATUS.md)
- [Histórico de alterações](CHANGELOG.md)

## Executar a V5

Na pasta `V5/`, execute `flutter pub get` e `flutter run`. A [documentação da V5](docs/V5_IMPLEMENTATION.md) descreve a migração e os recursos.

## Executar a V4

Na pasta `V4/`, execute `flutter pub get` e `flutter run`. Os comandos de testes e compilação estão no README da versão.

## Dados

Os registros ficam no dispositivo. A exportação e a importação JSON são iniciadas pelo usuário. O arquivo exportado contém dados em texto legível.

A composição e as regras da V3 estão em [Dashboard e análises](docs/DASHBOARD_V3.md).

As funcionalidades da V4 estão descritas em [Dashboard e análises da V4](docs/DASHBOARD_V4.md).
