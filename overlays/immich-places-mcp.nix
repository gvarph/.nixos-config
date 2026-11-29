# immich-places-mcp: read-only MCP answering "when was I near X" from Immich
# photo locations (see immich-places-mcp/server.py).
final: prev: let
  python = final.python3.withPackages (ps: [ps.mcp ps.httpx]);
in {
  immich-places-mcp = final.writeShellApplication {
    name = "immich-places-mcp";
    text = ''exec ${python}/bin/python3 -I ${./immich-places-mcp/server.py} "$@"'';
  };
}
