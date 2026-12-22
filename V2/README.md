# Finora V2

Projeto Flutter Android independente, versão 2.0.0.

## Executar

```bash
flutter pub get
flutter run
```

A versão usa SQLite com Drift, Riverpod e GoRouter. O código gerado pelo Drift está incluído. Após alterar tabelas, execute

```bash
dart run build_runner build
```

## Validar e compilar

```bash
flutter analyze
flutter test --concurrency=1
flutter build apk --release
```

O APK fica em `build/app/outputs/flutter-apk/app-release.apk` quando a compilação termina com sucesso.

## Atualizar a partir da V1

A V2 utiliza o mesmo identificador Android e número de compilação maior. Na primeira abertura, o banco existente é migrado do esquema 1 para o 2. Exporte um backup antes da atualização. O aplicativo aceita backups JSON das versões 1 e 2.

Em Planejamento, acesse orçamentos, metas, recorrências e análises locais. Categorias e opções visuais ficam em Perfil, Configurações. As recorrências vencidas são processadas ao abrir ou retomar o aplicativo.

## Instalar no Infinix Smart 8

Com o dispositivo conectado e autorizado, confira a conexão e instale

```bash
adb devices
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

A atualização exige uma instalação compatível com a assinatura do APK existente. Caso a instalação seja recusada, preserve os dados e confira a instalação antes de desinstalar.

## Integração no dispositivo

```bash
flutter test integration_test/app_test.dart -d <id-do-dispositivo>
```

O teste usa um banco temporário separado.

## Dados e limites

O banco permanece no dispositivo. O backup JSON é legível e sua exportação e restauração são iniciadas pelo usuário. Os aportes de metas são acompanhamentos independentes do saldo. A geração de recorrências ocorre com o aplicativo aberto.

A compilação release usa a configuração de assinatura de desenvolvimento do projeto Flutter. A publicação em loja ainda não foi validada.
