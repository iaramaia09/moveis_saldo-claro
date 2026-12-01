# Saldo Claro

Aplicativo Flutter de controle de gastos pessoais (UniSENAI — Desenvolvimento de Sistemas Móveis). Quatro CRUDs com Cubit, Drift/SQLite offline-first, Supabase REST/RPC, Auth e Storage, câmera/galeria e alertas de orçamento.

## 1. Rodar no Chrome sem configurar o servidor

Abra esta pasta (a que contém `pubspec.yaml`) no VS Code. Use a versão de Flutter/Dart do projeto original (Flutter 3.47.7, Dart compatível com `sdk: ^3.13.5`). Em um terminal:

```powershell
flutter pub get
flutter run -d chrome --web-port=8080
```

O aplicativo abre em **modo local de demonstração** (`usuario_local`), sem login. Não é uma simulação do CRUD: as gravações usam o SQLite/Drift. Os arquivos `web/sqlite3.wasm` e `web/drift_worker.dart.js` foram preservados. Use a mesma porta e perfil do navegador para acessar a mesma base. O ZIP não contém perfis do Chrome, dados de teste pessoais, caches de build ou histórico Git. Não é necessário executar o build_runner porque as quatro tabelas originais e seu código gerado foram preservados. Se alterar a modelagem, use `dart run build_runner build --delete-conflicting-outputs`.

## 2. Configurar o Supabase (obrigatório para demonstrar a sincronização)

1. Acesse https://supabase.com/dashboard e crie um projeto novo.
2. Abra **SQL Editor > New query**. Copie todo `supabase/schema.sql` e execute uma vez. O script cria as quatro tabelas, RLS, índices, duas funções RPC e o bucket privado `comprovantes`. Não rode em um banco já existente sem revisar o schema.
3. Em **Connect** ou **Settings > API Keys**, obtenha a Project URL e a chave **Publishable** (ou a antiga `anon` pública). Nunca use a chave `service_role` ou a secret key no aplicativo.
4. Em **Authentication > URL Configuration**, configure Site URL e Redirect URL para `http://localhost:8080` para o teste Web. Habilite login por e-mail. Caso a confirmação de e-mail esteja ativa, confirme a mensagem antes de entrar.
5. Execute no PowerShell, em uma única linha, trocando os dois valores de exemplo:

```powershell
flutter run -d chrome --web-port=8080 --dart-define=SUPABASE_URL=https://SEU-PROJETO.supabase.co --dart-define=SUPABASE_ANON_KEY=SUA_CHAVE_PUBLICA
```

Crie uma conta e entre. O primeiro login exige internet. Cada conta possui seu próprio conjunto de dados locais e remotos. **Os dados de demonstração de `usuario_local` não migram automaticamente para uma conta real**: cadastre dados de teste novamente na conta autenticada. A nuvem no cabeçalho exibe pendências, erros, última sincronização da sessão e oferece sincronização manual.

## 3. Android (recursos nativos)

Em um computador com Android SDK configurado, instale a plataforma API 37 e ferramentas exigidas pelo Flutter e pelo plugin de notificações. O projeto configura compileSdk >=37, minSdk >=24, Java 17 e desugaring. Use `flutter doctor` e `flutter devices`. Então:

```powershell
flutter run -d ID_DO_ANDROID --dart-define=SUPABASE_URL=https://SEU-PROJETO.supabase.co --dart-define=SUPABASE_ANON_KEY=SUA_CHAVE_PUBLICA
```

Aceite a permissão de notificações no dispositivo. Na transação, escolha câmera ou galeria, anexe uma imagem JPEG, PNG ou WebP (até 5 MB). No Chrome o seletor/câmera depende do navegador; o alerta é exibido dentro do app. O teste de câmera e notificação nativa deve ser feito no Android. Os alertas disparam quando o consumo do mês atual cruza 80% ou 100%, sem depender de internet, enquanto o aplicativo está aberto; o nível é persistido para evitar duplicação e pode ser atingido novamente após reduzir os gastos. Não há agendamento em segundo plano.

## 4. Testes

```powershell
flutter analyze
flutter test
```

`test/repositories_test.dart` inclui testes de valores monetários e regras dos CRUDs usando SQLite em memória. Consulte `TESTES.md` para validação manual, inclusive dois dispositivos e segurança. A versão final foi revisada estaticamente, mas não foi compilada nem executada no ambiente de edição do ZIP, que não dispõe de Flutter/Dart, Android ou credenciais Supabase.

## Arquitetura e decisões

- `lib/core/database`: Drift e quatro entidades, UUID, tombstones e estados de sincronização. Tabelas auxiliares de cache e metadados são criadas no `beforeOpen` sem alterar o código gerado.
- `lib/repositories`: operações locais e validações; saldo e orçamento calculados, não gravados.
- `lib/cubits`: um Cubit por CRUD, estados Initial, Loading, Loaded, Empty, Error e Success.
- `lib/screens`: cinco abas e autenticação.
- `lib/core/services`: sincronização, cache de comprovantes e notificações.
- `supabase/schema.sql`: configuração remota; acesso autenticado, FKs compostas por proprietário, exclusão lógica, unicidade do orçamento ativo e políticas de Storage.
- Sincronização: envia pais antes de filhos; exclusões em ordem inversa. O servidor compara `updated_at` (empate: última escrita aceita), devolve a versão vencedora e usa `changed_at` como cursor incremental seguro contra relógios divergentes para a descoberta de mudanças. Alterações locais durante uma requisição são preservadas. Reconexão, alteração local e polling de 30 s acionam o envio. Conflitos estruturais (como orçamento duplicado em aparelhos distintos ou uma categoria excluída remotamente com novas transações locais) permanecem pendentes com erro visível, exigindo correção pelo usuário. A sincronização não é contínua com o aplicativo fechado.
- Comprovantes: bytes persistidos localmente como data URI até o upload; no servidor ficam no bucket privado, e o SQLite mantém cache do arquivo já enviado/visualizado. Comprovantes remotos inéditos precisam ser baixados uma vez. Arquivos antigos substituídos podem permanecer no bucket; a coleta de órfãos não é automatizada.
- Dados locais não criptografados pelo aplicativo; use dados fictícios em computadores compartilhados. O login separa os dados pela conta, não substitui proteção do perfil do SO.
