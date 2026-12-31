# exiled-exchange-2: Path of Exile 2 price-check overlay, a fork of Awakened
# PoE Trade (which only supports PoE 1). Not in nixpkgs, so this wraps the
# upstream AppImage directly: https://github.com/Kvan7/Exiled-Exchange-2
#
# Same wrapper as overlays/awakened-poe-trade.nix, for the same reasons:
#  - XWayland only: its input engine (libuiohook) is X11-only, and wrapType2
#    bypasses AppRun, which would otherwise inject --ozone-platform=x11.
#  - Core dumps off: an Electron crash would otherwise make systemd-coredump
#    write and re-read tens of GB through dm-crypt and stall the desktop.
#  - --force-device-scale-factor=1 for 4K sizing, matching APT.
#
# The version isn't pinned here: it comes from upstream's release manifest
# (latest-linux.yml, the file the app's own updater reads), which is the
# ee2-manifest flake input. `nix flake update ee2-manifest` bumps it.
manifest: final: prev: let
  pname = "exiled-exchange-2";
  # The manifest is flat `key: value` YAML. The top-level sha512 is the
  # AppImage's; the copy under `files:` is indented, so it doesn't match.
  lines = final.lib.splitString "\n" (builtins.readFile manifest);
  field = name:
    final.lib.removePrefix "${name}: " (final.lib.findFirst
      (final.lib.hasPrefix "${name}: ")
      (throw "exiled-exchange-2: no `${name}` in the release manifest")
      lines);
  version = field "version";
  src = final.fetchurl {
    url = "https://github.com/Kvan7/Exiled-Exchange-2/releases/download/v${version}/Exiled-Exchange-2-${version}.AppImage";
    hash = "sha512-${field "sha512"}";
  };
  contents = final.appimageTools.extract {inherit pname version src;};
in {
  exiled-exchange-2 = final.appimageTools.wrapType2 {
    inherit pname version src;
    extraPkgs = p: [p.libxtst p.libxt];
    nativeBuildInputs = [final.makeWrapper];
    extraInstallCommands = ''
      wrapProgram $out/bin/exiled-exchange-2 \
        --run 'ulimit -c 0' \
        --set XDG_SESSION_TYPE x11 \
        --add-flags "--ozone-platform=x11 --force-device-scale-factor=1"
      install -Dm444 ${contents}/exiled-exchange-2.desktop \
        $out/share/applications/exiled-exchange-2.desktop
      substituteInPlace $out/share/applications/exiled-exchange-2.desktop \
        --replace-fail 'Exec=AppRun --sandbox %U' 'Exec=exiled-exchange-2 %U'
      cp -r ${contents}/usr/share/icons $out/share/
      # Keeps the locked manifest alive across garbage collection. Its URL
      # always serves the latest release, so a collected copy can't be fetched
      # again once upstream moves on, and evaluation fails on a hash mismatch.
      mkdir -p $out/share/exiled-exchange-2
      ln -s ${manifest} $out/share/exiled-exchange-2/latest-linux.yml
    '';
    meta = {
      description = "Path of Exile 2 trade and price-check overlay";
      homepage = "https://github.com/Kvan7/Exiled-Exchange-2";
      license = final.lib.licenses.mit;
      platforms = ["x86_64-linux"];
      mainProgram = "exiled-exchange-2";
    };
  };
}
