{
  config,
  lib,
  ...
}: let
  port = 3010; # 3000 is taken
  # Crawled pages must not reach the LAN; Karakeep's own SSRF check only covers the first URL.
  privateNets = ["10.0.0.0/8" "172.16.0.0/12" "192.168.0.0/16" "100.64.0.0/10" "169.254.0.0/16" "fc00::/7" "fe80::/10"];
  noLan = {
    IPAddressDeny = privateNets;
    # Loopback for meilisearch and the browser; the router for DNS.
    IPAddressAllow = ["localhost" "10.0.1.1"];
  };
  # State lives on rpool/flash/karakeep, mounted at /var/lib/karakeep by hand.
  guard = {
    after = ["zfs-mount.service"];
    # Skip rather than write a fresh state into rpool/root if the dataset is missing.
    unitConfig.ConditionPathIsMountPoint = "/var/lib/karakeep";
  };
in {
  # nixpkgs' karakeep pins this pnpm for its build only; drop once it moves on.
  nixpkgs.config.permittedInsecurePackages = ["pnpm-11.27.0"];
  warnings = lib.optional (!lib.any (p: (p.name or "") == "pnpm-11.27.0") config.services.karakeep.package.nativeBuildInputs)
    "nas1: karakeep no longer builds with pnpm-11.27.0; drop it from permittedInsecurePackages in devices/nas1/karakeep.nix.";
  # OAUTH_CLIENT_ID, OAUTH_CLIENT_SECRET (Pocket ID) and OPENAI_API_KEY (DeepSeek).
  age.secrets.karakeep_env = {
    file = ../../secrets/karakeep_env.age;
    owner = "karakeep";
  };

  # Bookmark manager; nginx fronts karakeep.gvarph.com. Native OIDC, not
  # oauth2-proxy: the browser extension and mobile app authenticate with API keys.
  services.karakeep = {
    enable = true;
    environmentFile = config.age.secrets.karakeep_env.path;
    extraEnvironment = {
      PORT = toString port;
      NEXTAUTH_URL = "https://karakeep.gvarph.com";
      DISABLE_NEW_RELEASE_CHECK = "true";

      OAUTH_WELLKNOWN_URL = "https://id.gvarph.com/.well-known/openid-configuration";
      OAUTH_PROVIDER_NAME = "Pocket ID";
      DISABLE_PASSWORD_AUTH = "true";
      OAUTH_AUTO_REDIRECT = "true";

      # Tagging and summaries straight to DeepSeek (Hermes's key) for now.
      OPENAI_BASE_URL = "https://api.deepseek.com/v1";
      INFERENCE_TEXT_MODEL = "deepseek-flash";
      INFERENCE_IMAGE_MODEL = "deepseek-flash";
      # DeepSeek has JSON mode but no json_schema structured output.
      INFERENCE_OUTPUT_SCHEMA = "json";
    };
  };

  systemd.services = {
    karakeep-init = guard;
    karakeep-web = guard;
    karakeep-workers = guard // {serviceConfig = noLan;};
    karakeep-browser.serviceConfig = noLan;
  };
}
