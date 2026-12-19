# Cleene: Lean 4 / Ubuntu 24.04 SSH dev container on Podman (zero Docker daemon).
# State lives at /var/lib/cleene (persisted in @persist-critical, migrated from Docker lc-home).
# Build locally after Phase 4 restore: `sudo podman build -t localhost/cleene ~/work/repos/Cleene`
# then start with: `sudo systemctl start podman-cleene` (or flip autoStart = true once built).
_: {
  virtualisation.oci-containers.containers.cleene = {
    image = "localhost/cleene:latest";
    autoStart = false;
    ports = ["127.0.0.1:2222:22"];
    volumes = [
      "/var/lib/cleene:/home/dev"
    ];
  };
}
