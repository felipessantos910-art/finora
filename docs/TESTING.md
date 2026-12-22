# Testes

## Comandos

Na pasta `V1/`, execute

```bash
flutter pub get
flutter analyze
flutter test --concurrency=1
flutter build apk --release
```

Para executar a integração em um dispositivo conectado,

```bash
adb devices
flutter test integration_test/app_test.dart -d <id-do-dispositivo>
```

O teste de integração usa um banco temporário separado.

## Validação realizada

- Análise estática sem problemas.
- 14 testes aprovados.
- Build APK release concluído.
- Integridade do arquivo APK conferida.

## Cobertura

- Testes unitários verificam cálculos, períodos e valores monetários.
- Testes SQLite verificam cadastro, edição, exclusão, pesquisa, filtros, agregações, referências, persistência e backup.
- Teste de widgets exercita navegação e lançamento em tela lógica de 360 × 806.
- O teste de integração no dispositivo está disponível, com fluxo local e reabertura de banco temporário.

## Dispositivo de referência

O Infinix X6525 foi identificado inicialmente pelo ADB com Android 13, resolução de 720 × 1612, densidade física de 320 e 3.861.784 kB de memória física visível. O aparelho estava desconectado durante a validação final. A integração física permanece pendente.

## V2

Na pasta `V2/`, execute os mesmos comandos de análise, testes e build. Os testes adicionais cobrem migração de arquivo V1, backup entre versões, limites por categoria, aportes, recorrências, personalização e navegação.

## V3

Na pasta `V3/`, execute `flutter analyze`, `flutter test --concurrency=1` e `flutter build apk --release`. Há testes de agregação de candles, filtros, alertas, exportação, migração e navegação.

## V4

Na pasta `V4/`, execute os comandos de análise, testes e build release. Os testes adicionais cobrem CSV conjunto e duplicatas, precisão em centavos, ordem intradiária, filtros por nome e tag, preferências e migração do esquema 3. O teste opcional com arquivo real aceita o caminho na variável `FINORA_CSV_SAMPLE` e usa apenas um banco em memória.
