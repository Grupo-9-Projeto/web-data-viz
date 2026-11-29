# AGENTS.md · web-data-viz (back-end do Argos)

Guia para agentes de IA (e para pessoas) que trabalham neste repositório. Descreve o que o projeto é, como rodar, as convenções que o código já segue, os contratos com os outros repositórios e as armadilhas conhecidas. **Leia as seções 1 a 4 antes de alterar qualquer coisa** e a seção 12 antes de abrir um commit.

Idioma: o código, as mensagens de resposta da API, os commits e a documentação são em **português**. Responda e escreva no mesmo idioma.

---

## 1. O que é este projeto

API REST em **Node.js / Express (CommonJS)** do projeto **Argos**, uma plataforma de monitoramento de equipamentos de rede Cisco (switches, firewalls, roteadores) para empresas clientes. Este back-end:

- autentica usuários com **JWT** e controla o acesso por perfil (`super`, `gerente`, `analista`);
- faz o CRUD de empresas, funcionários, equipamentos (dispositivos) e componentes (CPU, RAM, disco, rede) com seus limiares de alerta;
- entrega os dados dos painéis (alertas, chamados, previsões, relatórios) combinando o **MySQL `argos_db`** com as métricas da camada `client` do **S3**.

| Item | Detalhe |
|---|---|
| Runtime | Node.js 20 (imagem Docker `node:20-alpine`) |
| Framework | Express 4 (`cors`, `express.json`, `express.urlencoded`) |
| Banco | MySQL 8 via `mysql2` |
| Auth | `jsonwebtoken` + `bcrypt` |
| AWS | `@aws-sdk/client-s3` |
| Config | `dotenv` |
| Dev | `nodemon` |
| Testes | **Não há testes automatizados** |
| Lint / formatter | **Não há** |

### Onde este repositório se encaixa

```
monitoring-scripts ──► S3 (raw → trusted → client) ──► java-jira ──► tabela alerta + chamados no Jira
                                  │                          │
                                  ▼                          ▼
site-institucional ──► web-data-viz (ESTE REPO) ◄──► MySQL argos_db
                              │
                              └──► java-spring-email (http://localhost:3333) ──► e-mail com token
```

| Repositório | Relação com este |
|---|---|
| `site-institucional` | Front-end que consome esta API. **Quebrar um contrato daqui quebra o site** (seção 7) |
| `java-jira` | Grava e atualiza a tabela `alerta` (inclusive `jira_key` e `status_jira`). Este repo só lê |
| `java-spring-email` | Chamado por este repo para criar o usuário pendente e enviar o token por e-mail |
| `monitoring-scripts` | Gera os arquivos que este repo lê no S3 |
| `database-scripts` | Fonte do DDL completo do `argos_db` |

---

## 2. Comandos

```bash
npm install            # instala as dependências
cp .env.example .env   # cria a configuração local (depois preencha)
npm start              # node app.js
npm run dev            # nodemon --exec node app.js (recarrega ao salvar)
```

- Não existem `npm test`, `npm run lint` nem build. **Não invente esses comandos** nem diga que "os testes passaram".
- Verificação mínima de sintaxe de um arquivo alterado: `node --check caminho/do/arquivo.js`.
- Verificação de que o servidor sobe: `GET http://localhost:8080/` deve responder `{"status":"online","service":"argos-backend"}`.
- Docker: `docker build -t argos-backend .` e `docker run -p 8080:8080 --env-file .env -e APP_HOST=0.0.0.0 argos-backend` (veja a seção 9).

Subir o servidor exige MySQL acessível e um `.env` válido. Se você não tem como subir o ambiente, diga isso ao usuário em vez de afirmar que a mudança foi testada.

---

## 3. Estrutura e responsabilidades

```
web-data-viz/
├── app.js                    # Express, dotenv, montagem dos routers
├── Dockerfile / .dockerignore
├── .env.example              # Modelo das variáveis (o .env real NÃO é versionado)
└── src/
    ├── database/config.js    # database.executar(instrucao, parametros)
    ├── middleware/auth.js    # authMiddlewareUser (valida o JWT)
    ├── routes/               # caminho + método + middleware
    ├── controllers/          # validação, perfil, regra e resposta HTTP
    └── models/               # SQL (uma função por consulta)
```

Cada recurso tem **três arquivos** com o mesmo nome-base: `routes/<recurso>.js`, `controllers/<recurso>Controller.js`, `models/<recurso>Model.js`.

| Prefixo | Rotas | Controller | Model | Assunto |
|---|---|---|---|---|
| `/usuarios` | `usuarios.js` | `usuarioController` | `usuarioModel` | Login, cadastro, conta, convite de gerente |
| `/empresa` | `empresas.js` | `empresasController` | `empresaModel` | Empresas clientes |
| `/funcionarios` | `funcionarios.js` | `funcionarioController` | `funcionarioModel` | Analistas e vínculos com empresas |
| `/dispositivos` | `dispositivos.js` | `dispositivosController` | `dispositivosModel` | Equipamentos |
| `/componentes` | `componentes.js` | `componentesController` | `componentesModel` | Componentes e limiares |
| `/lucas` | `lucasIndividual.js` | `lucasController` | `lucasModel` | Painel de um equipamento (banco + S3) |
| `/joao` | `joaoIndividual.js` | `joaoController` | `joaoModel` | Home e equipamentos do analista |
| `/previsoes` e `/maria` | `mariaIndividual.js` | `mariaController` | `mariaModel` | Previsões e anomalias (mesmo router nos dois prefixos) |
| `/pedro` | `pedroIndividual.js` | `pedroController` | `pedroModel` | Histórico de chamados (violações de SLA) |
| `/thabata` | `thabataIndividual.js` | `thabataController` | `thabataModel` | Resumo da home do gerente |
| `/relatorioAlerta` | `eduardoIndividual.js` | `eduardoController` | `eduardoModel` | Relatório de um alerta (captura do S3) |

Os módulos `*Individual` vêm das entregas individuais da equipe e têm o nome de quem os escreveu. Os nomes **não descrevem o conteúdo**, mas o site já depende deles. **Não renomeie** (seção 7).

Regras de camada:

- **Routes** só declaram caminho, método HTTP, middleware e chamam o controller. Nada de regra de negócio.
- **Controllers** validam a entrada, conferem perfil e posse dos dados, chamam os models e montam a resposta HTTP.
- **Models** só falam com o banco. **Nunca** acessam `req`/`res` nem decidem status HTTP.
- SQL só em models. Não escreva SQL dentro de controllers.

---

## 4. Convenções do código (siga o que já existe)

### Estilo

- **CommonJS**: `var x = require("...")` e `module.exports = { ... }`. Não introduza `import/export`, TypeScript nem ES modules.
- Os arquivos misturam `var`, `let` e `const`. Em código novo prefira `const`/`let`, mas **não reescreva** código existente só para trocar `var`.
- Indentação: 4 espaços nos controllers e rotas; os models têm trechos de 2. Siga a indentação do arquivo em que está editando.
- Fim de linha: LF.
- Nomes de funções em **camelCase em português** (`listarComponentes`, `desativarDispositivo`). Campos do corpo da requisição e colunas do banco em **snake_case** (`empresa_id`, `limiar_critico`, `nome_identificador`); há exceções legadas em camelCase (`idDispositivo`, `emailServer`). **Mantenha o nome que o front já envia.**
- Rotas em **snake_case no verbo + recurso**: `/componentes/criar_componente`, `/funcionarios/listar_empresas_funcionario`.
- Strings de mensagens e comentários em português.

### Padrão de uma rota

```js
router.post("/criar_componente", function(req, res, next){
    authToken.authMiddlewareUser(req, res , next)
}, function(req, res){
    componentesController.criarComponente(req, res);
})

module.exports = router;
```

Rotas protegidas passam por `authToken.authMiddlewareUser`. Só as de login, cadastro e health check são públicas. Ao criar uma rota, siga o formato do arquivo em que está mexendo.

### Padrão de um controller

Ordem que todos os controllers seguem. **Mantenha a ordem** e não pule etapas:

1. ler `req.user` (payload do JWT) e os campos de `req.body` / `req.params` / `req.query`;
2. **validar campos** (faltou campo → `400`);
3. **conferir o perfil** (`req.user.role`; perfil errado → `403`);
4. **conferir a posse dos dados**: a empresa pertence ao gerente? o dispositivo pertence à empresa? (`empresaModel.verificarEmpresa`, `dispositivoModel.verificarDispositivo`);
5. chamar o model dentro de `try/catch`;
6. responder `200` com os dados, ou `500` no `catch` (com `console.log(erro)`).

```js
async function listarComponentes(req, res) {
    let inforUsuario = req.user
    let id_dispositivo = req.body.idDispositivo;
    let empresa_id = req.body.empresa_id;

    if (!id_dispositivo || !empresa_id) {
        res.status(400).json({ "Resposta": "Tá faltando campo" })
        return false;
    }

    if (inforUsuario.role != "gerente") {
        res.status(403).json({ "res": "Não permitido" })
        return false;
    }

    try {
        // 4. posse: empresa do gerente → dispositivo da empresa
        // 5. model
        const resposta = await componenteModel.listarComponentes(id_dispositivo)
        res.status(200).json(resposta)
        return true;
    } catch (erro) {
        res.status(500).json({ "res": "Deu erro" })
        console.log(erro);
        return false;
    }
}
```

### Padrão de um model

Uma função por consulta, SQL em template string, **sempre com parâmetros `?`**, retornando a promise de `database.executar`:

```js
function criarComponente(dispositivo_id, tipo_id, nome_identificador, capacidade, limiar_atencao, limiar_alto, limiar_critico){
    let instrucao = `INSERT INTO componente (dispositivo_id, tipo_id, nome_identificador, capacidade, limiar_atencao, limiar_alto, limiar_critico) VALUES(?, ?, ?, ?, ?, ?, ?)`;

    return database.executar(instrucao, [dispositivo_id, tipo_id, nome_identificador, capacidade, limiar_atencao, limiar_alto, limiar_critico])
}
```

- Um parâmetro só pode ser passado direto (`executar(instrucao, id)`); vários vão em array.
- Exporte a função em `module.exports` no fim do arquivo.

### Formato das respostas e códigos HTTP

O formato das respostas **não é uniforme** no código atual: aparecem `{ "res": "..." }`, `{ "Resposta": "..." }`, `{ "resposta": "..." }` e strings puras. Isso é dívida técnica, mas o front já lê cada rota do jeito que ela responde. Portanto:

- **Não padronize o formato de uma rota existente** sem ajustar o `site-institucional` junto.
- Em **rota nova**, prefira `{ "res": "mensagem" }` para erros e o dado cru (objeto ou array) para sucesso.
- Códigos usados: `200` sucesso, `400` entrada inválida ou sem posse, `401` token ausente/inválido/expirado, `403` perfil sem permissão, `500` erro interno, `502` serviço de e-mail fora do ar.
- **`401` significa "volte ao login" para o site.** Nunca use `401` para outra coisa (senha errada em edição, por exemplo). Use `400` ou `403`.

---

## 5. Autenticação e autorização

- Login: `POST /usuarios/autenticar` → confere `bcrypt.compare` e `ativo = 1` → devolve JWT.
- Payload do JWT (não mude os nomes, o front e os controllers leem estes campos):

  | Campo | Origem |
  |---|---|
  | `id` | `usuario.id_usuario` |
  | `role` | `usuario.cargo` (`super`, `gerente` ou `analista`) |
  | `gestor` | `usuario.gestor_id` |
  | `empresa` | empresa associada |
  | `nome` | `usuario.nome` |

- O middleware coloca o payload em `req.user`. Sem token ou token inválido → `401`.
- **Perfis:**
  - `super`: usuário de `id = 1`. Único que convida gerentes (`/usuarios/cadastrar_gerente` checa `id != 1`).
  - `gerente`: faz os cadastros e vê previsões e histórico de chamados. Só mexe nas **suas** empresas.
  - `analista`: criado por um gerente, vinculado a empresas pela tabela `usuario_empresa`. Só enxerga o que está vinculado.
- A checagem de perfil é feita **dentro de cada controller** (`req.user.role`). Não há middleware único de perfil. Ao criar um endpoint restrito, **adicione a checagem**; esquecer significa deixar a rota aberta a qualquer usuário logado.
- Ver o perfil **não basta**: um gerente precisa ser dono da empresa (`verificarEmpresa`) e o dispositivo precisa pertencer à empresa (`verificarDispositivo`). Sem isso, um gerente consegue mexer em dados de outro. Reproduza essa cadeia de posse em endpoints que recebem `empresa_id`, `idDispositivo` ou ids de componente.
- Cuidado: as comparações de posse usam `ids.includes(empresa_id)`, que é **estrita** em tipo. O id vindo do corpo como string não bate com o número do banco. Converta (`Number(...)`) antes de comparar, quando o endpoint aceitar ambos.

### Convite e cadastro (token)

1. O `super` (ou o gerente, para analista) chama o endpoint de convite.
2. Este repo checa se o e-mail já existe (`autenticar`) e faz `POST http://localhost:3333/usuarios/criar-usuario` no `java-spring-email` com `{ email, cargo, gestor_id }`.
3. Esse serviço grava o usuário pendente com `token` e envia o e-mail.
4. A pessoa chama `POST /usuarios/cadastrar` com nome, e-mail, senha e token. O model faz `UPDATE usuario SET nome, senha_hash, ativo = true WHERE token = ? AND email = ?`, e depois o token é inutilizado.
5. Plano B do convite de **gerente**: se o serviço de e-mail estiver fora, este repo cria o pendente (`criarUsuarioPendente`, `nome = 'pendente'`, `ativo = 0`) e devolve o token na resposta. No convite de **analista**, a resposta é `502`.

Regras de senha validadas no cadastro: mínimo de 8 caracteres, com maiúscula, número e caractere especial. Senhas são sempre guardadas com **bcrypt** (`senha_hash`). Nunca grave senha em texto puro.

---

## 6. Banco de dados

- MySQL 8, banco `argos_db`. Acesso **somente** por `database.executar` (`src/database/config.js`). Não crie outra forma de conexão.
- **Sempre use parâmetros `?`.** É proibido concatenar valores do usuário no SQL (injeção de SQL).
- **Sem migrações automáticas.** O schema vem de `src/database/script_tabelas.sql` (com `_`) e a carga inicial de `src/database/script_inserts_prod.sql`, nessa ordem; o DDL completo também vive em `database-scripts`. Qualquer mudança de schema precisa ser feita nos dois lugares e avisada ao usuário. Não altere o schema por conta própria.
- **O `script_tabelas.sql` usa `DROP TABLE`:** reexecutá-lo apaga os dados existentes. Ele cria `plano_sla`, `Contrato_SLA.fkPlano`, `nivel_sla`, `limite_resposta`, as colunas de `alerta` usadas pelo `java-jira` e `violacao_sla`.
- `Contrato_SLA.fkPlano` tem `DEFAULT 1` (plano base da carga inicial) porque o cadastro de empresa envia `nivel_sla` e `limite_resposta`, mas não envia plano.
- Tabelas principais: `empresa_fornecedora`, `empresa_cliente`, `usuario` (com `cargo`, `gestor_id`, `token`, `ativo`), `usuario_empresa`, `categoria`, `modelo`, `dispositivo` (`endereco_mac` único), `tipo_componente`, `componente` (`capacidade`, `limiar_atencao`, `limiar_alto`, `limiar_critico`), `plano_sla`, `Contrato_SLA` (`nivel_sla`, `limite_resposta`, `fkPlano`), `alerta`, `indisponibilidade`, `violacao_sla`.
- A tabela `usuario` é **compartilhada com o `java-spring-email`**, que insere o usuário pendente. Mudar colunas dela afeta os dois.
- **Preferência por exclusão lógica:** usuário/funcionário, dispositivo e componente são **desativados** (`ativo = 0`), não apagados. A exclusão física existe em `deletar_empresa` (apaga `Contrato_SLA`, `usuario_empresa` e `empresa_cliente`, nessa ordem) e na remoção de vínculo em `usuario_empresa`. Antes de apagar algo novo, pergunte se deve ser lógico ou físico.
- Nomes de tabela: a tabela de alertas é `alerta` (minúsculo) no schema atual; `Contrato_SLA` continua com maiúsculas, e `Alerta` só aparece em código antigo. Em MySQL no Linux o nome diferencia maiúsculas. **Copie a grafia exata do `script_tabelas.sql`.**

---

## 7. Contratos com outros repositórios (não quebre)

### Com o `site-institucional`

- O site chama estas rotas (entre outras): `/usuarios/autenticar`, `/usuarios/cadastrar`, `/usuarios/cadastrar_gerente`, `/usuarios/informacoes_usuario`, `/empresa/listar_empresas`, `/dispositivos/criar_dispositivo`, `/funcionarios/*`, `/previsoes/chamados`, `/lucas/equipamento/:id`.
- **Não renomeie, mova nem mude o método** de uma rota existente sem alterar o site no mesmo trabalho.
- **Não mude os nomes dos campos** do corpo nem da resposta de uma rota existente pelo mesmo motivo.
- O site trata `401` como "token expirado" e volta ao login (`apiFetch` em `src/js/api.js`). Veja a seção 4.
- O token vai no cabeçalho `Authorization: Bearer <token>`.
- O site pode ser servido por este back-end: `app.js` serve `public/` e `../site-institucional/src` como estáticos. Não remova essas linhas sem combinar.
- A tela de previsões cai para dados simulados quando `/previsoes/chamados` falha. Respostas de erro coerentes importam.

### Com o `java-spring-email`

- Chamada fixa para `http://localhost:3333/usuarios/criar-usuario` (em `usuarioController` e `funcionarioController`) com `{ "email", "cargo", "gestor_id" }`. O nome é **`gestor_id`**, com sublinhado.
- Se alterar o payload, o serviço Java precisa mudar junto.

### Com o `java-jira`

- Ele escreve na tabela `alerta` (`nivel_alerta` = `critico`, `alto` ou `atencao`; `status_jira` = `A fazer`, `Em andamento` etc.). Este repo apenas lê. **Não escreva** nessas colunas e não mude a semântica dos valores.

### Com o ETL (`monitoring-scripts`)

- Os painéis leem `s3://<S3_BUCKET>/client/dispositivos/capturas/<mac>/<AAAA>/<MM>/<DD>/`. Mudar esse layout exige mudar o ETL.

---

## 8. S3

- Bucket em `S3_BUCKET` (obrigatório), região em `AWS_REGION` (padrão `us-east-1`).
- **Credenciais da AWS nunca ficam no código**; o SDK usa a cadeia padrão (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` ou `~/.aws/credentials`). No AWS Academy elas expiram quando o laboratório termina.
- O cliente S3 é criado dentro de `lucasController`, `mariaController` e `eduardoController`. Se precisar do S3 em outro lugar, **reaproveite o padrão** ou, melhor, proponha um módulo único em vez de criar um quarto cliente.
- Listagens do S3 são limitadas a 1000 objetos por chamada. Use paginação (`ListObjectsV2Command` com `ContinuationToken`) quando o volume puder passar disso.
- `mariaController` guarda em memória o resumo de anomalias por MAC por 10 minutos. Esse cache é por processo e some ao reiniciar.
- Leitura de S3 é lenta. Leia só o necessário (prefixo do dia, últimos N dias) e não leia dentro de laços sem limite.

---

## 9. Configuração e ambiente

Variáveis (`.env`, modelo em `.env.example`):

| Variável | Uso |
|---|---|
| `AMBIENTE_PROCESSO` | `producao` ou `desenvolvimento`. Sem um desses valores, **nenhuma consulta ao banco roda** |
| `DB_HOST`, `DB_DATABASE`, `DB_USER`, `DB_PASSWORD`, `DB_PORT` | MySQL |
| `APP_PORT`, `APP_HOST` | Onde o servidor escuta |
| `S3_BUCKET`, `AWS_REGION` | S3 |
| `JWT_SECRET`, `JWT_EXPIRES` | Assinatura e validade do token |
| `ANOMALIAS_DIAS` | Opcional: dias de histórico na análise de anomalias (padrão 7) |

Regras:

- **Nunca leia, imprima, copie nem faça commit de `.env` ou `.env.dev`.** Eles têm segredos reais. Para saber quais variáveis existem, use o `.env.example`.
- Se criar uma variável nova, **adicione ao `.env.example`** (sem valor real) e documente no README.
- **O ambiente é escolhido editando as linhas 1 e 2 do `app.js`** (`producao` lê `.env`; `desenvolvimento` lê `.env.dev`). **Não commite essa troca**: deixe o `app.js` em `producao` no commit, a menos que o usuário peça outra coisa.
- Valores com caracteres especiais ficam entre aspas no `.env`. O `--env-file` do Docker **não remove as aspas**; no arquivo usado com Docker, escreva sem aspas.
- Em Docker é preciso `APP_HOST=0.0.0.0`. Com `localhost` o servidor escuta só dentro do container e a porta publicada não responde.
- `DB_HOST=localhost` dentro de um container aponta para o próprio container.
- O `.dockerignore` exclui `.env` da imagem, então as variáveis entram por `--env-file` ou `-e`.

---

## 10. Segurança

**Regras para qualquer mudança:**

1. SQL com parâmetros `?`, sempre.
2. Nunca registrar (`console.log`) senha, hash, token JWT, token de convite ou conteúdo de `.env`.
3. Nunca colocar segredo no código, nos testes, nos exemplos nem nos commits.
4. Todo endpoint novo que não seja de login/cadastro passa por `authMiddlewareUser` **e** confere perfil **e** posse dos dados.
5. Não enfraquecer o que já existe: não relaxar CORS, não remover checagem de perfil, não aumentar a validade do token sem pedido explícito.

**Problemas conhecidos hoje** (não os piore; corrija se o usuário pedir):

- `autenticar` imprime no console a senha recebida e o resultado do `bcrypt.compare`.
- `database.executar` imprime **todo** resultado de consulta no console (`console.log(resultados)`), expondo dados.
- `POST /usuarios/cadastrar_super` é **público** e só se protege pela checagem de que o super admin (`admin@cisco.com`) ainda não existe.
- `cors()` está liberado para qualquer origem.
- O endereço do serviço de e-mail está fixo em `localhost:3333` nos controllers.
- Há `console.log` de dados em vários controllers (respostas de listagem etc.).

Se encontrar um segredo real num arquivo versionado, **avise o usuário** para trocá-lo e não o repita na resposta.

---

## 11. Armadilhas conhecidas

- **Sem pool de conexões:** `executar` abre e fecha uma conexão por consulta. Evite laços com muitas consultas; agrupe com `JOIN` ou `IN`.
- **`database.executar` rejeita se `AMBIENTE_PROCESSO` não for válido** (erro `AMBIENTE NÃO CONFIGURADO EM .env`). Ao depurar "banco não responde", confira isso primeiro.
- **Rotas duplicadas:** `mariaRouter` está montado em `/maria` e em `/previsoes`. O site usa `/previsoes`.
- **Declaração repetida** de `var mariaRouter` no `app.js`. Funciona por causa do `var`; não "conserte" trocando por `const`, senão quebra.
- **Mensagens e logs inconsistentes** (`"Tá faltando campo"`, `"Deu erro, chefe"`): são o padrão atual, mas não use gírias em mensagens novas que o usuário final possa ver.
- **Respostas `400` com array vazio:** `listarComponentes` responde `400` com `[]` quando não há componentes. É um comportamento estranho, mas confira como o site trata essa rota antes de mudar para `200`.
- **`path` listado como dependência** no `package.json` é o módulo nativo do Node. Não precisa instalar.
- **Grafia de `alerta`:** o script cria em minúsculas. Escrever `Alerta` no SQL dá `ER_NO_SUCH_TABLE` em MySQL Linux (seção 6).

---

## 12. Como trabalhar aqui

### Adicionar um endpoint a um recurso existente

1. **Model:** adicione a função de consulta (SQL com `?`) em `src/models/<recurso>Model.js` e exporte.
2. **Controller:** adicione a função em `src/controllers/<recurso>Controller.js`, seguindo a ordem da seção 4 (campos → perfil → posse → model → resposta). Exporte.
3. **Rota:** registre em `src/routes/<recurso>.js` com `authToken.authMiddlewareUser`.
4. Verifique com `node --check` nos três arquivos e, se possível, com `curl` (seção 13).
5. Se o endpoint será usado pelo site, **descreva o contrato** (método, caminho, corpo, resposta) na resposta ao usuário, para quem for ajustar o front.
6. Atualize o README (tabela de rotas) se a rota for pública para o front.

### Criar um recurso novo

1. Crie `routes/<recurso>.js`, `controllers/<recurso>Controller.js` e `models/<recurso>Model.js`.
2. No `app.js`, declare o router (`var <recurso>Router = require("./src/routes/<recurso>")`) e monte com `app.use("/<prefixo>", <recurso>Router)`.
3. Use nome de arquivo que **descreva o conteúdo**; não repita o padrão `*Individual` com nome de pessoa.

### Antes de dizer que terminou

- [ ] O SQL usa `?` em todos os valores variáveis?
- [ ] A rota passa pelo `authMiddlewareUser`, confere perfil **e** posse?
- [ ] Nenhum nome de campo, rota ou método existente mudou sem ajuste no site?
- [ ] Nenhum segredo, senha ou token foi escrito em código, log ou exemplo?
- [ ] `node --check` passou nos arquivos alterados?
- [ ] O `app.js` continua em `producao` e nenhum `.env` entrou no diff?
- [ ] Variável nova? Está no `.env.example`?
- [ ] Mudou schema? O usuário foi avisado de que o DDL precisa ser aplicado no banco e no `database-scripts`?

### Git

- Commits no padrão **Conventional Commits, em português**: `feat: ...`, `fix: ...`, `docs: ...`, `refactor: ...`. Exemplos reais do histórico: `fix: código de erro alterado para 401 que o front usa para voltar ao login`, `feat: adição de .env.example`.
- Uma mudança lógica por commit; mensagem diz o **porquê** quando não é óbvio.
- Branches: `feature/<assunto>` e `fix/<assunto>`; a principal é `main`.
- Nunca faça commit de `.env`, `.env.dev`, `node_modules/` nem credenciais.
- Não faça `push --force`, `reset --hard` nem reescreva histórico sem o usuário pedir.

---

## 13. Verificação manual (sem testes automatizados)

Com o servidor rodando em `http://localhost:8080`:

```bash
# Health check
curl http://localhost:8080/

# Login (devolve { "resposta": "...", "token": "<JWT>" })
curl -X POST http://localhost:8080/usuarios/autenticar \
  -H "Content-Type: application/json" \
  -d '{ "emailServer": "<email>", "passwordHashServer": "<senha>" }'

# Rota protegida
curl http://localhost:8080/empresa/listar_empresas \
  -H "Authorization: Bearer <JWT>"

# Rota protegida com corpo
curl -X POST http://localhost:8080/componentes/listar_componentes \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer <JWT>" \
  -d '{ "idDispositivo": 1, "empresa_id": 1 }'
```

Cheque também os casos de erro da sua mudança: sem token (`401`), perfil errado (`403`), campo faltando (`400`) e recurso de **outra empresa** (`400`, sem vazar dados).

Use dados e credenciais de teste. **Nunca** teste com a conta ou os dados reais de produção.

---

## 14. Limites de autonomia

**Faça sem perguntar:** corrigir bugs localizados, adicionar endpoints seguindo os padrões acima, melhorar mensagens de erro em rotas novas, atualizar README e este arquivo.

**Pergunte antes de:**

- alterar schema do banco, o `script_tabelas.sql` ou o `script_inserts_prod.sql`;
- renomear/mover rotas ou mudar nomes de campos de rotas existentes (afeta o site);
- mudar o payload do JWT, a validade do token ou o fluxo de login/convite;
- mexer em CORS, no `cadastrar_super` ou em qualquer regra de perfil/posse;
- adicionar dependência nova ao `package.json` ou trocar uma existente;
- introduzir pool de conexões, ORM, TypeScript, framework de testes ou qualquer mudança estrutural grande;
- apagar dados (exclusão física) ou alterar o `Dockerfile`;
- alterar as linhas 1 e 2 do `app.js` (ambiente).

**Nunca faça:** ler ou imprimir `.env`, registrar senha/token em log, concatenar valores no SQL, fingir que rodou testes que não existem, nem tocar nos repositórios irmãos sem o usuário pedir (apenas descreva o que precisa mudar lá).

---

## 15. Referências

- `README.md`: visão geral, tabela completa de rotas, configuração e Docker.
- `.env.example`: variáveis de ambiente.
- `src/database/script_tabelas.sql`: DDL do `argos_db` (seção 6).
- `src/database/script_inserts_prod.sql`: carga inicial de produção (rode depois do DDL).
- Repositórios irmãos: `site-institucional`, `java-jira`, `java-spring-email`, `monitoring-scripts`, `database-scripts` (Grupo-9-Projeto no GitHub).
