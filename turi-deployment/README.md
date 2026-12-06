# Personalizacao Turi para o Meeds (Turi.Social / Turi.Engage)

Esta branch (`turi-customizations`) preserva a implantacao usada no ambiente
experimental de homologacao da Turi (VPS Hostinger, dois usuarios: Helio e
Eduardo). Ela nao modifica o codigo-fonte do Meeds nem a imagem oficial --
toda a personalizacao visual e feita via API REST nativa, em runtime, e
fica armazenada no MySQL da propria instancia.

## O que esta aqui

- `compose.yml` -- deployment real (Meeds + MySQL + Elasticsearch + Matrix
  (Synapse) + Maildev), usando a imagem oficial `meedsio/meeds:7.2.0_0`.
  Turi.Social e Turi.Engage sao a MESMA instalacao; o Caddy do host
  diferencia os dois pela rota de entrada (ver `caddy/`).
- `.env.example` -- template sem segredos. Copie para `.env` e preencha.
- `scripts/reapply-branding.sh` -- script idempotente que reaplica logotipo,
  favicon, nome e paleta institucional da Turi via `/portal/upload` +
  `/portal/rest/v1/platform/branding` (mecanismos ja suportados pelo
  Meeds, sem addon). Use apos qualquer recriacao do banco de dados.
- `caddy/Caddyfile.snippet` -- blocos de proxy reverso reais usados em
  producao para `social.turi.work` e `engage.turi.work` (hash do Basic
  Auth removido -- gere o seu com `caddy hash-password`).

## Reproduzindo em uma nova VPS

1. `docker compose up -d` com um `.env` preenchido.
2. Aguardar o Meeds inicializar (`docker compose logs -f meeds`).
3. Rodar `scripts/reapply-branding.sh` com as credenciais do usuario
   administrador (ex.: `root`, recem-criado no primeiro boot).
4. Criar as contas individuais (Helio como admin, Eduardo como usuario)
   via `POST /v1/social/users` + `POST /v1/groups/memberships`
   (`membershipType: member`, grupo `/platform/administrators` para admin).
5. Aplicar os blocos de `caddy/Caddyfile.snippet` no Caddy do host,
   ajustando o dominio.

## SSO via Turi Access

O Meeds tem um cliente OIDC nativo (`io.meeds.oauth.openid.OpenIdProcessorImpl`,
em `social-component-oauth-auth.jar`), configuravel via propriedades
`exo.oauth.openid.*` (clientId, clientSecret, redirectURL, scope,
wellKnownConfigurationUrl). A imagem oficial `meedsio/meeds:7.2.0_0`
(build de 2026-07-01) nao envia PKCE nem `nonce` por padrao.

**Status: implementado, empacotado e implantado em producao** (branch
`turi-customizations` do fork `heliocordoeira/social`, commit
`0c32ccc6e`). `initialInteraction()` gera `code_verifier`/`code_challenge`
(SHA-256, RFC 7636) e os anexa a URL de autorizacao junto com `nonce` e
`state`; `obtainAccessToken()` envia o `code_verifier` na troca do codigo
por token; todos os atributos de sessao (`state`, `nonce`,
`code_verifier`) sao limpos tanto no sucesso quanto em qualquer falha
(`clearOAuthSessionAttributes()`). Sem addon novo -- alteracao isolada no
cliente ja existente. 39/39 testes do modulo `oauth-auth` passam
(`mvn test`, requer JDK 25+), incluindo 3 testes de fluxo completo
(autorizacao + troca de token via servidor HTTP real, cobrindo rejeicao
de credenciais e `state` invalido).

**Empacotamento.** `Dockerfile.turi-sso` (multi-stage): compila apenas
`component/oauth-auth` a partir do fork, pinado por commit exato
(`SOCIAL_FORK_COMMIT`), e substitui unicamente o jar dentro da imagem
oficial -- nada mais e recompilado. Imagem resultante:
`turi/meeds:7.2.0_0-pkce-sso`.

> **Atencao -- incompatibilidade de bytecode Java 21/25 (achado real, ja
> corrigido).** O modulo `oauth-auth` exige JDK 25+ so para RODAR o Maven
> (`maven-enforcer-plugin`), mas o runtime da imagem oficial e Java 21
> (Zulu 21.0.11, class file max versao 65). Sem
> `-Dmaven.compiler.release=21` no build, o compiler plugin usa o default
> do toolchain (25), gerando class files versao 69 -- o Tomcat rejeita
> com `UnsupportedClassVersionError` e **derruba o contexto `/portal`
> inteiro**, nao so o OIDC. O `Dockerfile.turi-sso` ja inclui o flag
> correto; nao remova.
>
> **Atencao -- `CATALINA_OPTS` e word-split sem aspas.** O hook oficial
> `setenv-customize.sh` (lido a cada start, nenhum arquivo da imagem
> oficial e modificado) nao pode receber valores com espaco embutido em
> `-D...=valor` (ex.: `scope=openid email profile` quebra a linha de
> comando do Java). O default do `configuration.xml` bundled ja cobre o
> `scope`; nao adicione overrides com espaco.

**Implantacao.** `docker compose up -d meeds` recria somente o servico
`meeds` -- MySQL, Elasticsearch, Matrix, volumes, usuarios e branding
preservados. Rollback: tag `turi/meeds:7.2.0_0-pre-pkce-rollback` aponta
para a imagem oficial original intacta; para reverter, troque a imagem de
volta em `compose.yml`.

**Turi Access.** Client confidencial `social` registrado em
`oidc_provider_clients` na Plataforma Turi
(`redirect_uris=https://social.turi.work/portal/openidAuth`), PKCE
obrigatorio no provedor preservado sem alteracao.
`turi_apps.social.launch_url` atualizado para
`https://social.turi.work/portal/openidAuth` (antes: `/portal/meeds`),
para que o Turi Access dispare o SSO real. `engage` nao foi alterado
(redirect do Caddy para `/portal/overview` continua intacto).

**Homologado sem usar senha real:** `GET /portal/openidAuth` redireciona
corretamente para `https://plataforma.turi.work/api/oidc/authorize` com
`code_challenge`, `code_challenge_method=S256`, `nonce` e `state`
presentes; a Plataforma Turi aceita o client e inicia o fluxo de login
normalmente (sem erro de client/redirect_uri). Falta apenas o login real
de um usuario (Helio ou Eduardo) para confirmacao final ponta a ponta --
isso so o proprio usuario pode fazer.
