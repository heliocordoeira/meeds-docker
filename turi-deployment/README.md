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
wellKnownConfigurationUrl). A imagem implantada (`meedsio/meeds:7.2.0_0`,
build de 2026-07-01) nao envia `nonce` nem `code_challenge`/`code_verifier`
(confirmado por decompilacao do jar). Lendo o codigo-fonte (branch
`develop` do fork `heliocordoeira/social`), o suporte a `nonce` ja existe
upstream desde o commit `164f549e0` (2026-08-10, posterior ao build da
nossa imagem) -- mas PKCE continua ausente em qualquer versao, incluindo
a mais recente.

**PKCE ja foi implementado e testado no cliente existente** (branch
`turi-customizations` do fork `heliocordoeira/social`, commit
`2d538f605`): `initialInteraction()` gera `code_verifier`/`code_challenge`
(SHA-256, RFC 7636) e os anexa a URL de autorizacao; `obtainAccessToken()`
envia o `code_verifier` na troca do codigo por token. Sem addon novo --
alteracao isolada de ~50 linhas no cliente ja existente. 36/36 testes do
modulo `oauth-auth` passam (`mvn test`, requer JDK 25+).

**O que ainda falta para isso virar SSO funcional em producao** (tarefa
separada, nao-bloqueante, nao iniciada): o jar `social-component-oauth-auth.jar`
e uma dependencia empacotada dentro da imagem oficial -- nao e reconstruido
automaticamente a partir deste codigo-fonte. Falta: (1) decidir o mecanismo
de empacotamento (camada Docker substituindo o jar, ou build completo da
imagem a partir do fork), (2) confirmar como `exo.oauth.openid.*` e exposto
como variavel de ambiente nesta imagem, (3) registrar um client confidencial
para o Meeds em `oidc_provider_clients` na Plataforma Turi, (4) testar o
login real ponta a ponta. Por decisao explicita, o PKCE do provedor de
identidade de producao (Plataforma Turi) nao foi relaxado/tornado opcional
-- a adaptacao ficou inteiramente do lado do cliente Meeds.
