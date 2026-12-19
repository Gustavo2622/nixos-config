# Centralized cryptographic policy & agility constants.
# Upgrading algorithms, KEX groups, TLS curves, or key types across all hosts
# happens in this single file (documented in CRYPTO.md).
{lib, ...}: {
  options.myCrypto = {
    ssh = {
      kexAlgorithms = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "mlkem768x25519-sha256"
          "sntrup761x25519-sha512@openssh.com"
          "sntrup761x25519-sha512"
        ];
        description = "Post-quantum hybrid SSH key exchange algorithms (OpenSSH 10.3+).";
      };

      ciphers = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "aes256-gcm@openssh.com"
          "chacha20-poly1305@openssh.com"
        ];
        description = "256-bit AEAD SSH ciphers.";
      };

      macs = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "hmac-sha2-512-etm@openssh.com"
          "hmac-sha2-256-etm@openssh.com"
        ];
        description = "Encrypt-then-MAC SSH integrity algorithms.";
      };

      # No 256-bit classical signing curves (no ed25519, no nistp256) on our own hosts.
      # Target: migrate to ML-DSA (draft-ietf-sshm-ml-dsa) by March 2027.
      signingAlgorithms = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "ecdsa-sha2-nistp521"
          "ecdsa-sha2-nistp384"
          "rsa-sha2-512"
        ];
        description = "Allowed SSH host/user public-key signing algorithms (floor: >=384-bit curve or RSA-4096).";
      };
    };

    tls = {
      # Caddy ACME leaf certificate key type (floor: P-384 or RSA-4096; no P-256).
      acmeKeyType = lib.mkOption {
        type = lib.types.str;
        default = "p384";
      };

      # Ordered TLS 1.3 key-exchange curves (Go 1.26 / Caddy).
      # Note: verify exact curve names supported by the built Caddy binary via `caddy validate`.
      curves = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "x25519mlkem768"
          "secp384r1"
        ];
      };
    };
  };
}
