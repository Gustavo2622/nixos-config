# Rootless, daemonless Podman + Distrobox (replaces Docker completely)
{pkgs, ...}: {
  virtualisation = {
    podman = {
      enable = true;
      dockerCompat = true;
      defaultNetwork.settings.dns_enabled = true;
      autoPrune = {
        enable = true;
        dates = "weekly";
      };
    };

    oci-containers.backend = "podman";
  };

  environment.systemPackages = with pkgs; [
    distrobox
    podman-compose
  ];
}
