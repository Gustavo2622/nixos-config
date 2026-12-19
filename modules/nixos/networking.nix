# Networking: NetworkManager, DNS-over-TLS, Tailscale, PQ-hardened OpenSSH, firewall, RTC wake
{
  config,
  lib,
  pkgs,
  hostConfig,
  ...
}: let
  crypto = config.myCrypto.ssh;
  rtcWakeScript = pkgs.writeShellScript "rtc-wake-set" ''
    now=$(date +%s)
    today_nine=$(date -d "today 09:00" +%s)
    tomorrow_nine=$(date -d "tomorrow 09:00" +%s)
    target="$today_nine"
    if [ "$now" -ge "$today_nine" ]; then
      target="$tomorrow_nine"
    fi
    ${pkgs.util-linux}/bin/rtcwake -m no -t "$target"
  '';
in {
  networking = {
    inherit (hostConfig) hostName;
    networkmanager = {
      enable = true;
      dns = "systemd-resolved";
    };
    firewall = {
      enable = true;
      allowedTCPPorts = [22 80 443];
      allowedUDPPorts = [41641]; # Tailscale WireGuard
    };
  };

  services = {
    # DNS-over-TLS (TLS 1.3) via systemd-resolved
    resolved = {
      enable = true;
      settings.Resolve = {
        DNSOverTLS = "opportunistic";
        FallbackDNS = [
          "9.9.9.9#dns.quad9.net"
          "1.1.1.1#cloudflare-dns.com"
        ];
      };
    };

    # Tailscale mesh VPN (upgrade peers to v1.106+ for native Noise IKhfs X25519+ML-KEM-768)
    tailscale.enable = true;

    # Hardened PQ-hybrid OpenSSH (no root login, no passwords, no 256-bit classical host/user keys)
    openssh = {
      enable = true;
      allowSFTP = true;
      ports = [22];

      # Floor: >=384-bit curve (P-521) or RSA-4096 (no ed25519 host key)
      hostKeys = [
        {
          path = "/etc/ssh/ssh_host_ecdsa_key";
          type = "ecdsa";
          bits = 521;
        }
        {
          path = "/etc/ssh/ssh_host_rsa_key";
          type = "rsa";
          bits = 4096;
        }
      ];

      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        KexAlgorithms = crypto.kexAlgorithms;
        Ciphers = crypto.ciphers;
        Macs = crypto.macs;
        HostKeyAlgorithms = lib.concatStringsSep "," crypto.signingAlgorithms;
        PubkeyAcceptedAlgorithms = lib.concatStringsSep "," crypto.signingAlgorithms;
      };
    };
  };

  # Daily 09:00 RTC wake alarm
  systemd.services.rtc-wake-set = {
    description = "Set RTC wake alarm for next 09:00";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = rtcWakeScript;
    };
    wantedBy = ["sleep.target" "shutdown.target"];
    before = ["sleep.target" "shutdown.target"];
  };

  systemd.timers.rtc-wake-set = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
    };
  };
}
