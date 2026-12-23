# Finora

Codado com IA, design feito por mim. Estou apenas me divertindo com IA e explorando ideias. Sou apenas um entusiasta.

Se quiser modificar o Finora, fique à vontade. Vou gostar de ver suas ideias e melhorias. Contribuições e forks são bem-vindos!

O projeto está disponível sob a [licença MIT](LICENSE).

Finora é um organizador financeiro pessoal para Android. O aplicativo funciona com registros manuais e armazenamento SQLite local.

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
