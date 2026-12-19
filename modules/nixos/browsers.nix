# De-bloated Firefox (primary: Multi-Account Containers + uBlock Origin + Zotero Connector + DoH)
# + Policy-stripped Brave (secondary Chromium: Rewards, Wallet, Leo AI, News, VPN all disabled).
{pkgs, ...}: {
  programs.firefox = {
    enable = true;
    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DisablePocket = true;
      DisableFirefoxAccounts = false;
      DisableFormHistory = false;
      DontCheckDefaultBrowser = true;
      NoDefaultBookmarks = true;
      OfferToSaveLogins = false; # Vaultwarden handles all logins
      PasswordManagerEnabled = false;
      DNSOverHTTPS = {
        Enabled = true;
        ProviderURL = "https://dns.quad9.net/dns-query";
        Locked = false;
      };
      EnableTrackingProtection = {
        Value = true;
        Cryptomining = true;
        Fingerprinting = true;
      };
      FirefoxHome = {
        Search = true;
        TopSites = false;
        SponsoredTopSites = false;
        Highlights = false;
        Pocket = false;
        SponsoredPocket = false;
        Snippets = false;
      };
      GenerativeAI = {
        Enabled = false;
        Chatbot = false;
        LinkPreviews = false;
        TabGroups = false;
      };
      ExtensionSettings = {
        # uBlock Origin
        "uBlock0@raymondhill.net" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
          installation_mode = "force_installed";
        };
        # Multi-Account Containers (for Work / Business / Personal isolation)
        "@testpilot-containers" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/multi-account-containers/latest.xpi";
          installation_mode = "force_installed";
        };
        # Bitwarden / Vaultwarden extension
        "{446900e4-71c2-419f-a6a7-df9c091e268b}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/bitwarden-password-manager/latest.xpi";
          installation_mode = "force_installed";
        };
        # Zotero Connector
        "zotero@chnm.gmu.edu" = {
          install_url = "https://www.zotero.org/download/connector/dl?browser=firefox";
          installation_mode = "normal_installed";
        };
      };
    };
  };

  # Policy-stripped Brave (secondary Blink browser, zero crypto/AI/rewards bloat)
  environment.etc."brave/policies/managed/debloat.json".text = builtins.toJSON {
    BraveRewardsDisabled = true;
    BraveWalletDisabled = true;
    BraveVPNDisabled = 1;
    BraveAIChatEnabled = false;
    BraveNewsDisabled = true;
    BraveStatsPingEnabled = false;
    BraveP3AEnabled = false;
    PasswordManagerEnabled = false;
    AutofillCreditCardEnabled = false;
    DnsOverHttpsMode = "automatic";
  };

  environment.systemPackages = [pkgs.brave];
}
