# Frame Control: desktop companion app for the Valve Steam Frame headset.
# Not in nixpkgs; wraps the upstream x86_64 AppImage release.
# To bump: change `version`, take the AppImage line from the release's
# SHA256SUMS, and convert it with `nix hash convert --to sri --hash-algo sha256`.
final: prev: let
  pname = "frame-control";
  version = "0.4.83";
  src = prev.fetchurl {
    url = "https://github.com/saphid/frame-control/releases/download/v${version}/Frame-Control-linux-x86_64.AppImage";
    hash = "sha256-9923lAT5kCVoRe+oGguqNkYWuYDShgf+0CotMtnWSr0=";
  };
  contents = final.appimageTools.extract {
    inherit pname version src;
    # The app copies its helper scripts to the headset with the modes they
    # have here. Store files are read-only, so the headset couldn't replace or
    # delete its copies and installs failed with "rm: cannot remove
    # '.devkit-utils.frame-control/...': Permission denied". Not upstream yet;
    # drop the patch once a release has the fix.
    postExtract = ''
      patch -d $out/resources -p1 < ${./frame-control-read-only-install.patch}
    '';
  };
in {
  frame-control = final.appimageTools.wrapAppImage {
    inherit pname version contents;
    passthru.appImageContents = contents;
    # Electron app with its own bundled Python; it talks to the headset over
    # SSH, so make sure the clients are inside the FHS env.
    extraPkgs = p: [p.openssh p.rsync];
    # Inside the sandbox root is unmapped, so Home Manager's ~/.ssh/config (a
    # root-owned store file) looks like nobody's and ssh rejects it: "Bad owner
    # or permissions". The app also rewrites that file, replacing the symlink.
    # So it gets a ~/.ssh of its own, seeded once from the real one.
    extraPreBwrapCmds = ''
      fc_ssh="''${XDG_DATA_HOME:-$HOME/.local/share}/frame-control-ssh"
      if [ ! -e "$fc_ssh/config" ]; then
        mkdir -p -m 700 "$HOME/.ssh" "$fc_ssh"
        for f in id_ed25519_frame{,.pub} id_rsa_frame_devkit{,.pub} known_hosts frame-control-hosts; do
          if [ -e "$HOME/.ssh/$f" ]; then cp -rL "$HOME/.ssh/$f" "$fc_ssh/"; fi
        done
        # The block "Set Up Connection" writes; without keys, leave it to that.
        if [ -e "$fc_ssh/id_ed25519_frame" ]; then
          (umask 077; cat > "$fc_ssh/config") <<'EOF'
      # >>> steam-frame (frame) >>>
      Host frame
        HostName frame.local
        User steamos
        IdentityFile ~/.ssh/id_ed25519_frame
        IdentityFile ~/.ssh/id_rsa_frame_devkit
        IdentitiesOnly yes
        ServerAliveInterval 30
      Host *
      # <<< steam-frame (frame) <<<
      EOF
        fi
      fi
    '';
    extraBwrapArgs = [''--bind "$fc_ssh" "$HOME/.ssh"''];
    extraInstallCommands = ''
      install -Dm444 ${contents}/frame-control.desktop \
        $out/share/applications/frame-control.desktop
      substituteInPlace $out/share/applications/frame-control.desktop \
        --replace-fail 'Exec=AppRun' 'Exec=frame-control'
      cp -r ${contents}/usr/share/icons $out/share/
    '';
    meta = {
      description = "Companion app for the Valve Steam Frame headset";
      homepage = "https://github.com/saphid/frame-control";
      license = prev.lib.licenses.mit;
      platforms = ["x86_64-linux"];
      mainProgram = "frame-control";
      sourceProvenance = [prev.lib.sourceTypes.binaryNativeCode];
    };
  };
}
