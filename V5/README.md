# Finora V5

Aplicativo Android de finanças pessoais, desenvolvido em Flutter e Dart. A V5 mantém os módulos da V4 e acrescenta carteiras independentes, moedas com precisão própria e importação CSV incremental.

## Executar

Instale o Flutter e o Android SDK. Na pasta `V5/` execute

```bash
flutter pub get
flutter run
```

## Validar e gerar o APK

```bash
flutter analyze
flutter test --concurrency=1
flutter build apk --release
```

O APK é gerado em `build/app/outputs/flutter-apk/app-release.apk`. A suíte inclui uma importação de 100.001 linhas e pode levar vários minutos.

## Instalar no Android

Com o aparelho conectado e autorizado no ADB, execute

```bash
adb devices
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

A atualização exige o mesmo identificador e a mesma assinatura do aplicativo instalado. O build local utiliza a assinatura de desenvolvimento configurada no projeto. Faça um backup pelo aplicativo antes de atualizar. Se as assinaturas forem diferentes, o Android recusará a atualização. Preserve os dados existentes ao resolver a diferença de assinatura.

## Recursos

- Carteiras com nome, moeda, saldo inicial, ícone vetorial ou imagem escolhida na galeria ou por link.
- Seleção de carteira e carteira padrão. Movimentações, categorias, planejamento, relatórios e análises seguem a carteira ativa.
- BRL, USD, EUR, CNY, GBP, JPY, BTC e ETH. Os valores são armazenados em unidades inteiras do ativo.
- Visão geral de carteiras com saldos agrupados por moeda, sem conversão cambial automática.
- Dashboard personalizável, histórico, filtros, gráficos, alertas locais, orçamentos, metas e recorrências.
- Importação conjunta de CSV por fluxo, com prévia, detecção de duplicatas e retomada dos lotes já preparados.
- Backup JSON versionado com carteiras e restauração de versões anteriores.

## Dados e compatibilidade

O banco SQLite permanece no dispositivo. A primeira abertura migra os dados das versões anteriores para a carteira principal. Carteiras com saldo ou registros não podem ser excluídas, e sua moeda não pode ser alterada. Os valores de lançamentos antigos permanecem na moeda original.

A importação de imagens por link requer conexão durante o download. O backup JSON é exportado em texto legível e sua geração utiliza memória proporcional ao tamanho dos dados. O aplicativo não consulta cotações cambiais.

Veja [a implementação da V5](../docs/V5_IMPLEMENTATION.md) para arquitetura, migração, limites e validação.
