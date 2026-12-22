# Finora

Finora é um organizador financeiro pessoal para Android. O aplicativo registra movimentações manuais, calcula saldos e apresenta relatórios a partir de um banco SQLite local.

## Estrutura

- `V1/` contém o projeto Flutter independente.
- `docs/` reúne a especificação, a arquitetura e os procedimentos de teste.
- `assets/reference/` guarda a referência visual fornecida.
- `PROJECT_STATUS.md` registra o estado de validação.
- `CHANGELOG.md` e `ROADMAP.md` acompanham a evolução.

As versões seguintes serão criadas após a consolidação da anterior. Cada versão terá seu próprio projeto Flutter.

## Executar

Na pasta `V1/`, execute `flutter pub get` e `flutter run`. Consulte `V1/README.md` para os comandos de teste e compilação.

## Dados

Os registros são armazenados no banco local do aplicativo. A exportação e a importação de JSON são iniciadas pelo usuário. O arquivo exportado contém dados em texto legível.
