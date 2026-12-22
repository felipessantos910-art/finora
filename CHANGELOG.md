# Histórico de alterações

## 2.0.0

### Funcionalidades

- Orçamentos com períodos personalizáveis e limites por categoria, progresso e valor restante.
- Metas com data opcional, aportes e histórico.
- Recorrências semanais, mensais e anuais com pausa, reativação e criação de lançamentos ao abrir o aplicativo.
- Categorias editáveis com ícones e cores, além de análises locais de despesas.
- Cor de destaque e seções da tela inicial personalizáveis.

### Interface e dados

- Novas telas de planejamento integradas à navegação existente.
- Esquema SQLite 2 com migração de configurações e conversão dos orçamentos mensais existentes.
- Backup JSON 2 inclui os novos dados e aceita restauração de arquivos JSON 1.

### Compatibilidade e limitações

- A V2 mantém o identificador Android da V1 para atualização do aplicativo. A migração acontece na primeira abertura.
- Recorrências são processadas enquanto o aplicativo está aberto e na retomada. Não há serviço em segundo plano.
- Aportes acompanham metas e não criam transações no saldo.
- Os arquivos JSON exportados contêm dados em texto legível.

## 1.0.0

- Primeira versão funcional com perfil local, início, transações, histórico e relatórios.
- Temas, ocultação de valores e backup JSON.
- Esquema SQLite 1 e interface Android com navegação inferior.
- Análise estática e 14 testes locais aprovados. APK release compilado.
