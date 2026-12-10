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
# To update: bump version, then take the AppImage's sha256 from the release
# assets (`digest` in the GitHub API) and convert it with
# `nix hash convert --hash-algo sha256 --to sri <hex>`.
final: prev: let
  pname = "exiled-exchange-2";
  version = "0.16.3";
  src = final.fetchurl {
    url = "https://github.com/Kvan7/Exiled-Exchange-2/releases/download/v${version}/Exiled-Exchange-2-${version}.AppImage";
    hash = "sha256-aAHFELdlL7cccpzAW9ROHF1hZDAnQGTLLtDonS0CT2Q=";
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
