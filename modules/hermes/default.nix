{
  imports = [
    ./hermes.nix # core service: model, STT, dashboard, CLI wrappers
    ./sandbox.nix # rootless podman sandbox for terminal commands
    ./mcp.nix # every MCP server Hermes uses, plus unit ordering
    ./mcp-victoria.nix # VictoriaMetrics / VictoriaLogs MCP units
    ./fitness-mcp.nix # Garmin / Hevy MCP units
    ./unifi-mcp.nix # read-only UniFi Network MCP unit
    ./hindsight.nix # Hindsight memory provider (server in devices/nas1/hindsight.nix)
    ./immich-mcp.nix # read-only photo-location MCP over Immich
    ./voice.nix # faster-whisper STT, Piper TTS, Opus for Discord voice
    ./webhook-mcp.nix # Hermes manages its own webhook routes
    ./karakeep-mcp.nix # read-only bookmarks MCP over Karakeep
    ./searxng.nix # local metasearch (alternative web_search backend)
    ./deepseek-web.nix # web_search + web_extract backend (DeepSeek plugin)
    ./camofox.nix # browser backend
  ];
}
