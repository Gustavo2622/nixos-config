# sops-nix: declarative secrets decrypted at activation from /var/lib/sops-nix/key.txt
{pkgs, ...}: {
  sops = {
    defaultSopsFile = ../../secrets/server.yaml;
    age.keyFile = "/var/lib/sops-nix/key.txt";

    secrets.caddy_desec_env = {
      owner = "caddy";
      group = "caddy";
      mode = "0400";
      restartUnits = ["caddy.service"];
    };
  };

  environment.systemPackages = with pkgs; [sops age ssh-to-age];
}
