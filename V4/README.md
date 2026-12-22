# Finora V4

Aplicativo Flutter Android independente, versão 4.0.0. A V4 preserva as ferramentas das versões anteriores e acrescenta personalização da tela inicial, imagens locais, filtros com totais e importação conjunta de CSVs.

## Executar

```bash
flutter pub get
flutter run
```

## Validar e compilar

```bash
flutter analyze
flutter test --concurrency=1
flutter build apk --release
```

O APK fica em `build/app/outputs/flutter-apk/app-release.apk`. O código gerado do Drift está incluído. Após alterar tabelas, execute `dart run build_runner build`.

## Atualizar

A V4 mantém o identificador Android das versões anteriores. Na primeira abertura, o banco dos esquemas 1 a 3 é migrado para o esquema 4. Faça um backup JSON antes de atualizar. A instalação sobre uma versão existente exige assinatura compatível.

```bash
adb devices
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

O build local usa a assinatura de desenvolvimento configurada no projeto. O backup JSON contém dados financeiros em texto legível.

## Uso

Em Perfil, Personalização, escolha a cor por HEX ou RGB e edite a ordem, a visibilidade e a largura dos blocos da tela inicial. Fotos de perfil são editadas no perfil local. Categorias e transações também aceitam imagens da galeria, de arquivos ou de links diretos escolhidos pelo usuário.

Em Perfil, Movimentações em CSV, selecione um ou mais arquivos, confira a prévia e confirme a importação. O cabeçalho é opcional na importação e na exportação. Em Transações, os filtros por nome, tag, categoria e arquivo mostram os totais correspondentes.

Consulte [Dashboard e análises da V4](../docs/DASHBOARD_V4.md) para as regras de gráficos e CSV.

## Integração no aparelho

```bash
flutter test integration_test/app_test.dart -d <id-do-dispositivo>
```

O teste de integração usa um banco temporário separado.
