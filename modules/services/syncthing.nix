# Syncthing cross-device file sync
{hostConfig, ...}: let
  user = hostConfig.username;
in {
  services.syncthing = {
    enable = true;
    inherit user;
    group = "users";
    dataDir = "/home/${user}";
    configDir = "/home/${user}/.config/syncthing";
    openDefaultPorts = true; # TCP 22000 + UDP 21027
  };
}
