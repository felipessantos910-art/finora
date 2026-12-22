# Finora V3

Projeto Flutter Android independente, versão 3.0.0. A V1 e a V2 permanecem em seus próprios diretórios.

## Executar

```bash
flutter pub get
flutter run
```

## Testar e compilar

```bash
flutter analyze
flutter test --concurrency=1
flutter build apk --release
```

O APK gerado fica em `build/app/outputs/flutter-apk/app-release.apk`.

O código Drift gerado está incluído. Após alterar as tabelas, execute `dart run build_runner build`.

## Atualizar

A V3 utiliza o identificador Android da V2 e migra bancos dos esquemas 1 e 2 para o esquema 3 na primeira abertura. Exporte um backup antes da atualização. A importação aceita arquivos JSON das versões 1, 2 e 3.

```bash
adb devices
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

A instalação sobre uma versão existente exige uma assinatura compatível.

## Ferramentas

No início, escolha o mês e role para ver os resumos. Em Análises estão Trading View, mapa de calor, categorias, tendências e relatórios. Planejamento reúne metas, orçamentos, recorrências e compromissos futuros. Os alertas e suas preferências ficam disponíveis pelo ícone de sino.

Os alertas são locais e aparecem dentro do aplicativo. PDF e CSV são exportados mediante escolha do usuário. O backup JSON contém dados em texto legível.

## Integração

```bash
flutter test integration_test/app_test.dart -d <id-do-dispositivo>
```

O teste usa um banco temporário separado. Consulte `../docs/DASHBOARD_V3.md` para as regras dos gráficos e dos alertas.
