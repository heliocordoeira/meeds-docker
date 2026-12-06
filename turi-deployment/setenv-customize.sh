#!/bin/sh
#
# Turi: habilita o cliente OIDC nativo do Meeds (io.meeds.oauth.openid.OpenIdProcessorImpl,
# com patch de PKCE S256 -- ver social-component-oauth-auth.jar) para SSO via Turi Access.
#
# Mecanismo oficial de customizacao do Meeds (ver setenv.sh / setenv-customize.sample.sh):
# este arquivo, se presente em /opt/meeds/bin/, e sempre lido na inicializacao, sem
# modificar nenhum arquivo da imagem oficial. Roda em todo start (nao apenas no primeiro
# boot), lendo as variaveis de ambiente abaixo do compose.yml a cada vez.
#
# gatein.oauth.openid.enabled  -> habilita o filtro HTTP (/openidAuth) e a entrada do
#                                 provedor OpenId no OAuthProviderTypeRegistry (visibilidade
#                                 da opcao de login).
# exo.oauth.openid.enabled     -> habilita o carregamento antecipado do well-known document
#                                 no start() do OpenIdProcessorImpl (otimizacao; o documento
#                                 tambem seria carregado de forma tardia no 1o login mesmo
#                                 se esta flag ficasse false, mas mantemos consistente).
#
# Nenhum valor e fixado aqui -- tudo vem de variaveis de ambiente definidas no compose.yml.

if [ "${MEEDS_OAUTH_OPENID_ENABLED:-false}" = "true" ]; then
  CATALINA_OPTS="${CATALINA_OPTS} -Dgatein.oauth.openid.enabled=true"
  CATALINA_OPTS="${CATALINA_OPTS} -Dexo.oauth.openid.enabled=true"
  CATALINA_OPTS="${CATALINA_OPTS} -Dexo.oauth.openid.clientId=${MEEDS_OAUTH_OPENID_CLIENT_ID}"
  CATALINA_OPTS="${CATALINA_OPTS} -Dexo.oauth.openid.clientSecret=${MEEDS_OAUTH_OPENID_CLIENT_SECRET}"
  CATALINA_OPTS="${CATALINA_OPTS} -Dexo.oauth.openid.redirectURL=${MEEDS_OAUTH_OPENID_REDIRECT_URL}"
  # scope intentionally not overridden: CATALINA_OPTS is word-split on spaces when
  # exec'd, so a multi-word value like "openid email profile" breaks the java command
  # line (confirmed: "Could not find or load main class email"). configuration.xml's
  # own default (${exo.oauth.openid.scope:openid email profile}) already covers this.
  CATALINA_OPTS="${CATALINA_OPTS} -Dexo.oauth.openid.accessType=${MEEDS_OAUTH_OPENID_ACCESS_TYPE:-offline}"
  CATALINA_OPTS="${CATALINA_OPTS} -Dexo.oauth.openid.wellKnownConfigurationUrl=${MEEDS_OAUTH_OPENID_WELL_KNOWN_URL}"
  CATALINA_OPTS="${CATALINA_OPTS} -Dexo.oauth.openid.propagate.logout=${MEEDS_OAUTH_OPENID_PROPAGATE_LOGOUT:-false}"
fi
