{username, ...}: {
  home-manager.users.${username}.imports = [
    ./wayland
    ./packages
  ];
}
