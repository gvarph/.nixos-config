let
  serv1 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHSGf6aVu23GcNSbF82+NzrO0MfknMt31so4XsHFd0vn gvarph@serv1";
  desktop = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJnzQevH59i6xI9yeZvsRIIvN4zRHEHeQekPJDn5wuZ3 gvarph@desktop";
  nas1 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHwVmeHSQbpv6hMfnY3ZsXUPIbCWYtYf6oY1DLEuPC4y gvarph@nas1";
in {
  "homelab_k3s_token.age".publicKeys = [serv1 desktop nas1];
  # sha512crypt hash for the gvarph account (users.users.gvarph.hashedPasswordFile)
  "gvarph_password.age".publicKeys = [serv1 desktop nas1];
  "cloudflare_dns_api_token.age".publicKeys = [nas1];
  "pocket-id_encryption_key.age".publicKeys = [nas1];
  "oauth2-proxy_client_secret.age".publicKeys = [nas1];
  "oauth2-proxy_cookie_secret.age".publicKeys = [nas1];
  "grafana_mcp_token.age".publicKeys = [nas1];
  # Home Assistant long-lived access token for the home-assistant MCP server.
  # HA's OAuth is unusable here (see home/mcp/home-assistant.nix), so this is
  # the only way that server authenticates.
  "ha_mcp_token.age".publicKeys = [nas1];
  # Password of the View Only local UniFi account used by the unifi MCP server.
  "unifi_mcp_password.age".publicKeys = [nas1];
  # Hermes's treg MCP: TREG_API_KEY (treg.to team my-team-wvxm3f).
  "treg_env.age".publicKeys = [nas1];
  # gcp-oauth.keys.json (OAuth client id + secret) for the personal-gmail MCP.
  "personal-gmail-oauth-keys.age".publicKeys = [nas1];
  # Dedicated SSH key for the Hetzner Storage Box (restic offsite backup).
  "hetzner_storagebox_ssh_key.age".publicKeys = [nas1];
  # Restic repository password. ALSO stored outside this machine — the
  # repo must be recoverable when nas1 is dead.
  "restic_hetzner_password.age".publicKeys = [nas1];
  # Whole env file for the trek container (ENCRYPTION_KEY, OIDC client secret, ...).
  "trek_env.age".publicKeys = [nas1];
  # Whole env file for the 9router container (JWT/API key secrets, initial password).
  "9router_env.age".publicKeys = [nas1];
  # Env file for the hevy2garmin container (Hevy API key, Garmin e-mail).
  "hevy2garmin_env.age".publicKeys = [nas1];
  # Env file shared by paperless-ngx and paperless-gpt (Django secret, Gmail
  # OAuth, paperless API token, 9router API key as OPENAI_API_KEY).
  "paperless_env.age".publicKeys = [nas1];
  # SparkyFitness: full app env (OIDC client, auth secrets, DB creds) and the
  # POSTGRES_* subset its database container needs.
  "sparkyfitness_env.age".publicKeys = [nas1];
  "sparkyfitness_db_env.age".publicKeys = [nas1];
  # Jellystat: Postgres credentials and JWT secret (were plaintext in the compose file).
  "jellystat_env.age".publicKeys = [nas1];
  # Immich: app env (DB credentials, paths) and the POSTGRES_* subset for its database.
  "immich_env.age".publicKeys = [nas1];
  "immich_db_env.age".publicKeys = [nas1];
  # ble-scale-sync: HA token, Xiaomi bind key, MQTT and Garmin credentials.
  "ble-scale-sync_env.age".publicKeys = [nas1];
  # arr stack: PIA credentials for the binhex qbittorrent VPN container, and
  # lidify's Last.fm keys + Lidarr API key.
  "qbittorrent_env.age".publicKeys = [nas1];
  "lidify_env.age".publicKeys = [nas1];
  # Dawarich: app env (secret key base, OIDC client, DB password) and the
  # POSTGRES_* subset for its PostGIS container.
  "dawarich_env.age".publicKeys = [nas1];
  "dawarich_db_env.age".publicKeys = [nas1];
  # ntfy access token for Grafana's alert contact point (ntfy user "grafana").
  "ntfy_grafana_token.age".publicKeys = [nas1];
  # Grafana's database encryption key (datasource secrets, SSO settings).
  "grafana_secret_key.age".publicKeys = [nas1];
  # CrowdSec's ntfy notification plugin: NTFY_TOKEN (the grafana user's token,
  # same "alerts" topic), expanded into the plugin config by crowdsec itself.
  "crowdsec_ntfy_env.age".publicKeys = [nas1];
  # API key the nginx Lua bouncer authenticates to the LAPI with (registered
  # by crowdsec-nginx-bouncer-register.service).
  "crowdsec_nginx_bouncer_key.age".publicKeys = [nas1];
  # htpasswd for logs.gvarph.com: Home Assistant's Alloy add-on pushes its
  # journal into VictoriaLogs (Loki protocol) with these basic-auth credentials.
  "vl_push_htpasswd.age".publicKeys = [nas1];
  # metrics.gvarph.com: hosts push into VictoriaMetrics as their hostname
  # (modules/push-metrics.nix). vm_push_password_<host> is the bare password
  # for vmagent; vm_push_auth is "desktop:<password>" for steamvr-exporter;
  # vm_push_htpasswd holds one bcrypt line per host for nginx.
  "vm_push_auth.age".publicKeys = [desktop];
  "vm_push_password_desktop.age".publicKeys = [desktop];
  "vm_push_password_serv1.age".publicKeys = [serv1];
  "vm_push_htpasswd.age".publicKeys = [nas1];
  # Hermes agent: DEEPSEEK_API_KEY, DEEPINFRA_API_KEY,
  # AGENTMAIL_API_KEY + messaging tokens.
  "hermes_env.age".publicKeys = [nas1];
  # SearXNG: SEARX_SECRET_KEY (server.secret_key).
  "searx_env.age".publicKeys = [nas1];
  # Hindsight memory server: HINDSIGHT_API_LLM_API_KEY (its own DeepSeek key, for fact extraction).
  "hindsight_env.age".publicKeys = [nas1];
  # Immich API key (asset.read and other reads, no writes) for the immich-places MCP.
  "immich_mcp_api_key.age".publicKeys = [nas1];
  # Karakeep: Pocket ID OIDC client + DeepSeek API key.
  "karakeep_env.age".publicKeys = [nas1];
  # Karakeep API key for the Hermes MCP (read tools only, see modules/hermes/mcp.nix).
  "karakeep_mcp_env.age".publicKeys = [nas1];
  # changedetection.io MCP access token for Hermes (CHANGEDETECTION_MCP_TOKEN).
  "changedetection_mcp_env.age".publicKeys = [nas1];
  # crowdsec-web-ui: LAPI machine password (+ OIDC client once configured).
  "crowdsec-web-ui_env.age".publicKeys = [nas1];
  # LAN binary cache (modules/lan-cache.nix): each host's harmonia signing key.
  "lan_cache_key_desktop.age".publicKeys = [desktop];
  "lan_cache_key_serv1.age".publicKeys = [serv1];
  "lan_cache_key_nas1.age".publicKeys = [nas1];
}
