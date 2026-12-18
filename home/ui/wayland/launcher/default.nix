{lib, ...}: {
  # One switch for the app launcher. Each backend brings its own package,
  # theme, and Hyprland binds/autostart (as an extra Lua file), so flipping
  # this is the whole switch-back:
  #   - look: apps, files, inline calculator, and its own clipboard history.
  #   - rofi: drun + rofi-calc, and cliphist with the thumbnail clipboard picker.
  options.launcher = lib.mkOption {
    type = lib.types.enum ["look" "rofi"];
    default = "look";
    description = "Which app launcher (and clipboard history) the desktop uses.";
  };

  imports = [
    ./look.nix
    ./rofi.nix
  ];
}
