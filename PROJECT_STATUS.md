# Estado do projeto

## V5 · 5.0.0

A V5 está em `V5/` e preserva as versões anteriores. A interface inicial, o dashboard e as configurações incorporam a carteira ativa. Carteiras, moedas, relatórios e planejamento usam persistência local. A importação CSV processa arquivos em blocos.

### Validação

- Análise estática sem problemas.
- `flutter test --concurrency=1` aprovou 44 testes, incluindo troca visual de carteira, migração de uma base V4, imagens e importação de 100.001 linhas.
- O APK release foi compilado em `V5/build/app/outputs/flutter-apk/app-release.apk`. A integridade do arquivo e os binários ARM64, ARMv7 e x86-64 foram conferidos.

### Limites conhecidos

O ADB não listou dispositivos conectados. O teste físico no Infinix Smart 8 permanece pendente. O backup JSON utiliza memória proporcional ao tamanho do arquivo e contém dados legíveis. A assinatura local é a de desenvolvimento. A visão geral separa os saldos por moeda sem cotação automática.

## V4 · 4.0.0

A V4 está em `V4/` e mantém as versões anteriores independentes.

- Trading View com seleção de candles, datas, valores, volume e navegação.
- Importação conjunta e exportação CSV com cabeçalho opcional, prévia e identificação de possíveis duplicatas.
- Pesquisa com filtros por nome, tag, categoria e arquivo, acompanhada de totais.
- Imagens locais para perfil, categorias e transações. Links diretos podem ser usados para baixar imagens escolhidas.
- Editor da tela inicial com ordem, visibilidade, largura e layout. Cor de destaque por HEX ou RGB.
- Esquema SQLite 4 e backup JSON compatível com as versões anteriores.

### Validação

- `flutter analyze` concluído sem problemas.
- `flutter test --concurrency=1` concluiu 35 testes, incluindo o CSV de referência com 8.928 registros. A importação e os totais foram conferidos em banco temporário.
- `flutter build apk --release` concluído após limpeza. O APK está em `V4/build/app/outputs/flutter-apk/app-release.apk`.
- A integridade do APK e o código compilado para ARM64, ARMv7 e x86-64 foram conferidos.

### Limites conhecidos

Imagens de sites exigem conexão para o download inicial. Os backups JSON contêm dados em texto legível. A assinatura do build local é a de desenvolvimento. O ADB não listou dispositivos conectados durante a validação, portanto o teste físico no Infinix Smart 8 permanece pendente.

## V3 · 3.0.0

A V3 está em `V3/` e preserva as versões anteriores.

- Dashboard responsivo com navegação mensal, indicadores, resumos e atalhos.
- Candles financeiros, mapa de calor, distribuição por categoria e tendências mensais.
- Relatórios com filtros, comparação e exportação PDF e CSV.
- Compromissos futuros e alertas configuráveis no aplicativo.
- Esquema SQLite 3 com migração dos esquemas 1 e 2 e backup JSON compatível.

### Validação

- Análise estática sem problemas.
- 28 testes aprovados com `flutter test --concurrency=1`.
- `flutter build apk --release` concluído. O APK foi conferido em `V3/build/app/outputs/flutter-apk/app-release.apk`.
- A integridade do APK e a presença do código compilado foram verificadas.

### Limites conhecidos

Os alertas são avaliados com o aplicativo aberto ou retomado. O backup JSON contém dados em texto legível. O teste físico da V3 no Infinix Smart 8 permanece pendente. O build usa a assinatura de desenvolvimento do projeto Flutter.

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
