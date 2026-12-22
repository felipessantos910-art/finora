# Estado do projeto

## V2 · 2.0.0

A V2 está em `V2/`, com planejamento e personalização locais.

- Orçamentos por período e categoria, metas com aportes e recorrências.
- Categorias com ícones e cores editáveis, cor de destaque e seções da tela inicial configuráveis.
- Análises locais e backup JSON com compatibilidade de restauração da V1.
- Migração SQLite 1 → 2 testada com um arquivo de banco V1 de referência.

### Validação

- `flutter analyze` sem problemas.
- `flutter test --concurrency=1` com 23 testes aprovados.
- `flutter build apk --release` concluído. O APK foi conferido em `V2/build/app/outputs/flutter-apk/app-release.apk`.
- Integridade do arquivo APK verificada.
- O ADB não listou dispositivos conectados na validação da V2. O teste físico no Infinix Smart 8 permanece pendente.

### Limites conhecidos

As recorrências são processadas na abertura, na retomada e na virada do dia enquanto o aplicativo estiver aberto. Os aportes de metas não alteram o saldo. Os arquivos JSON exportados contêm dados em texto legível.

A compilação usa a configuração de assinatura de desenvolvimento do projeto Flutter. A publicação em loja não foi validada.

## V1 · 1.0.0

A V1 permanece em `V1/`, com registros, histórico, relatórios, configurações e backup JSON. A análise estática, 14 testes locais e a compilação release foram concluídos.

O Infinix X6525 foi identificado durante a V1 com Android 13, tela 720 × 1612, densidade 320 e 3.861.784 kB de memória física visível. O aparelho estava desconectado ao final da validação.
