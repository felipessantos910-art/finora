# Estado do projeto

## V1 · 1.0.0

A implementação principal está disponível em `V1/`. O APK Android foi compilado em modo release.

- Interface com onboarding, início, transações, relatórios e configurações.
- SQLite com Drift, cálculos em centavos e atualização reativa.
- Cadastro, edição, exclusão, busca e filtros de transações.
- Backup JSON com validação estrutural e confirmação de restauração.
- Temas escuro, claro e do sistema, além da ocultação de valores.

## Validação

- `flutter analyze` sem problemas.
- `flutter test --concurrency=1` com 14 testes aprovados.
- `flutter build apk --release` concluído.
- Arquivo APK conferido e teste de integridade do arquivo compactado concluído.

O ADB identificou inicialmente um Infinix X6525 com Android 13, tela 720 × 1612, densidade 320 e 3.861.784 kB de memória física visível. O aparelho estava desconectado ao final. A instalação e o teste de integração no aparelho ainda não foram realizados.

## Artefato

O APK está em `V1/build/app/outputs/flutter-apk/app-release.apk`.

## Limitações

A V1 não inclui autenticação biométrica nem backup protegido por senha. O JSON exportado contém dados em texto legível. O comportamento de backup automático do sistema Android não foi validado no aparelho.

O build release usa a configuração de assinatura de desenvolvimento do modelo Flutter. A publicação em loja não foi validada.

## Próximas versões

V2 e V3 permanecem no roteiro. A estrutura da V2 será criada após a consolidação das pendências da V1.
