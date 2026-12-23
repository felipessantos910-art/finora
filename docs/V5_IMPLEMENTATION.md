# Finora V5

## Escopo e interface

A V5 é um projeto Flutter independente, derivado da V4. A identidade escura e verde permanece. A tela de boas-vindas usa o símbolo vetorial e linhas discretas. A configuração inicial organiza perfil, moeda e carteiras. O início apresenta a carteira ativa junto ao saldo e ao gráfico. As configurações mantêm os recursos anteriores e incluem o resumo da carteira e acesso ao gerenciamento.

Os elementos da interface são desenhados em Flutter. Imagens escolhidas pelo usuário servem à identificação visual.

## Arquitetura

A apresentação utiliza Riverpod e GoRouter. A seleção persistida determina o identificador usado pelos repositórios financeiros, de planejamento, de alertas e de análises. Os repositórios filtram as consultas pelo identificador da carteira. O banco Drift e SQLite mantém os relacionamentos e os registros locais.

Cada carteira tem categorias próprias, moeda, saldo inicial e identificação visual. A carteira padrão é selecionada ao abrir o aplicativo. A troca atualiza os provedores dependentes. A visão geral soma saldos somente dentro da mesma moeda.

## Valores e moedas

O modelo `Money` utiliza inteiros de precisão arbitrária. Cada moeda declara código, símbolo, nome, tipo e casas decimais. BRL, USD, EUR, CNY e GBP usam duas casas, JPY usa zero, BTC usa oito e ETH usa dezoito. Os valores exatos são gravados como texto decimal de unidades mínimas no SQLite. Funções de agregação locais preservam a precisão nas consultas.

O campo inteiro legado continua presente para compatibilidade com o esquema anterior. Quando o valor não cabe nesse campo, a representação exata continua no campo de texto. Não há conversão cambial automática. A alteração de moeda é permitida apenas em carteiras sem saldo e sem registros.

## Banco e migração

O esquema SQLite é 5. A migração cria a carteira principal com a moeda e o saldo inicial das configurações anteriores. As categorias, movimentações, orçamentos, metas e recorrências existentes recebem o identificador dessa carteira. Os dados antigos permanecem no banco. A migração também acrescenta as representações exatas de valores, as preferências de carteira e as tabelas de importação.

A exclusão de uma carteira exige que ela esteja sem saldo e sem registros. A carteira final não pode ser excluída. Os dados de outras carteiras são preservados.

## Imagens

Carteiras aceitam ícones vetoriais, imagens da galeria e links HTTPS diretos. O aplicativo valida a imagem, reduz seu tamanho e guarda uma cópia local. Links indisponíveis e imagens inválidas mostram uma mensagem. O ícone vetorial é usado como alternativa quando não há imagem.

## Importação CSV

O leitor processa bytes em fluxo, reconhece UTF-8 e tenta Latin-1 quando a decodificação falha. Campos entre aspas e quebras de linha são aceitos. Lotes de 300 registros são gravados em tabelas temporárias no SQLite. A prévia e a identificação de duplicatas são calculadas no banco e consideram a carteira de destino. A confirmação grava as movimentações em lotes com pontos de retomada.

Não existe limite fixo de tamanho de arquivo imposto pelo importador. Espaço livre, limites do SQLite e do sistema de arquivos, tempo de processamento e o tamanho de um registro individual continuam relevantes. Uma leitura interrompida precisa ser iniciada novamente para aquele arquivo. Uma importação de lotes já preparados pode ser retomada.

## Backup e limites

O backup JSON 5 inclui carteiras e os registros associados. A restauração aceita versões anteriores e valida os relacionamentos antes de substituir dados. O usuário confirma a substituição. O JSON contém dados legíveis e a exportação e validação atuais carregam o backup em memória.

As recorrências são processadas quando o aplicativo está aberto ou é retomado. Imagens remotas precisam de conexão apenas no momento da escolha. O APK local usa a assinatura de desenvolvimento do projeto. O desempenho e a instalação no aparelho físico dependem de validação no dispositivo.

## Arquivos

Os módulos principais estão em `V5/lib/data/`, `V5/lib/database/`, `V5/lib/domain/`, `V5/lib/features/wallets/` e `V5/lib/services/`. O fluxo inicial, o dashboard, as configurações, os gráficos e as telas financeiras foram adaptados para a carteira ativa. A lista detalhada de diferenças entre V4 e V5 está em [V5_FILES.md](V5_FILES.md).

## Validação realizada

- `flutter analyze` concluiu sem problemas.
- `flutter test --concurrency=1` aprovou 44 testes. A suíte cobre regras financeiras, persistência em arquivo, migrações, carteiras, relatórios, planejamento, imagens, navegação e importação CSV de 100.001 linhas.
- `flutter build apk --release` gerou o APK em `V5/build/app/outputs/flutter-apk/app-release.apk`. O arquivo foi descompactado para verificação e contém binários ARM64, ARMv7 e x86-64.
- SHA-256 do APK gerado `b3b78ece94c48d20f558cd3c79c592b290a94cea28793b01f151ba2161b65e66`.
- O ADB não listou aparelhos conectados. A instalação e o desempenho no Infinix Smart 8 ainda precisam de validação física.
