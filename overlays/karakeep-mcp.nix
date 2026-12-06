# Karakeep MCP server for Hermes (modules/hermes/karakeep-mcp.nix); not in nixpkgs.
# Published npm package, pinned to the server's version; lockfile generated here.
final: prev: {
  karakeep-mcp = prev.buildNpmPackage {
    pname = "karakeep-mcp";
    version = "0.35.0";
    src = ./karakeep-mcp;
    npmDepsHash = "sha256-2nDEGgVIw/c5BzYRjyAuROvpU6jgVcjrrFWC3tIkiKM=";
    dontNpmBuild = true;
    installPhase = ''
      mkdir -p $out/lib $out/bin
      cp -r node_modules $out/lib/
      makeWrapper ${prev.nodejs}/bin/node $out/bin/karakeep-mcp \
        --add-flags $out/lib/node_modules/@karakeep/mcp/dist/index.js
    '';
    meta.mainProgram = "karakeep-mcp";
  };
}
