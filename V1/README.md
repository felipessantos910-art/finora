# Finora V1

Projeto Flutter Android independente, versão 1.0.0.

## Requisitos

Use Flutter e Dart compatíveis com as versões registradas em `pubspec.yaml`. O ambiente de desenvolvimento utilizou Flutter 3.50.3 e Dart 3.14.3.

## Executar

```bash
flutter pub get
flutter run
```

O código gerado pelo Drift está incluído no projeto. Após alterar tabelas, atualize o código com

```bash
dart run build_runner build
```

## Testar e compilar

```bash
flutter analyze
flutter test
flutter build apk --release
```

O APK normalmente é gerado em `build/app/outputs/flutter-apk/app-release.apk`. Confira a saída do build para localizar o arquivo real.

## Instalar no Infinix Smart 8

Com o aparelho conectado e autorizado, confira a conexão e instale o APK

```bash
adb devices
adb install build/app/outputs/flutter-apk/app-release.apk
```

Se já houver uma instalação com dados, confira o procedimento de atualização antes de substituir o aplicativo.

## Dados e backup

O aplicativo armazena os registros no SQLite local. O usuário escolhe o destino da exportação JSON e confirma a restauração. O arquivo contém dados em texto legível.

## Testes no dispositivo

```bash
flutter test integration_test/app_test.dart -d <id-do-dispositivo>
```

O teste usa um banco temporário separado. Consulte `../docs/TESTING.md` para a cobertura.

## Estado do APK

O APK foi compilado em modo release. A configuração de assinatura permanece a de desenvolvimento fornecida pelo modelo Flutter. A publicação em loja não foi validada.

Os testes locais passaram. O teste de integração no aparelho físico permanece pendente porque o dispositivo estava desconectado na validação final.
