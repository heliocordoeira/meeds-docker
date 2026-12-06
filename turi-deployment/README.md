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

## Pendencia conhecida: SSO via Turi Access

O Meeds tem um cliente OIDC nativo (`io.meeds.oauth.openid.OpenIdProcessor`,
em `social-component-oauth-auth.jar`), configuravel via propriedades
`exo.oauth.openid.*` (clientId, clientSecret, redirectURL, scope,
wellKnownConfigurationUrl). Confirmado por decompilacao: esse cliente
**nao implementa PKCE nem envia nonce** -- e um Authorization Code Flow
classico de cliente confidencial (client_secret). O provedor OIDC da
Plataforma Turi (`oidc_provider_service.py`) hoje exige PKCE S256 de forma
incondicional para todo cliente registrado. Para este cliente funcionar,
e necessaria uma decisao arquitetural na Plataforma Turi (tornar PKCE
opcional para clientes confidenciais que ja autenticam via client_secret) --
nao e necessario nenhum addon Java/Spring novo no Meeds. O mecanismo exato
de como `exo.oauth.openid.*` e exposto como variavel de ambiente nesta
imagem Docker ainda precisa ser confirmado quando essa decisao for tomada.
