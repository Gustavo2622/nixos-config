# Minimal Home Manager config:
# - Installs curated daily-driver apps (zero overlap with systemPackages, zero global project toolchains)
# - Nix manages Neovim binary + plugin packages; ~/.config/nvim is hot-editable plain Lua
# - All dotfiles are live-editable out-of-store symlinks into ${hostConfig.configDir}/dotfiles/
{
  config,
  pkgs,
  hostConfig,
  ...
}: let
  dots = "${hostConfig.configDir}/dotfiles";
  link = rel: config.lib.file.mkOutOfStoreSymlink "${dots}/${rel}";

  # Reproducible Neovim binary + plugins from Nix, with 100% hot-editable Lua in dotfiles/nvim/
  # (Using wrapNeovim directly avoids Home Manager generating a conflicting ~/.config/nvim/init.lua)
  neovimPkg = pkgs.wrapNeovim pkgs.neovim-unwrapped {
    viAlias = true;
    vimAlias = true;
    extraMakeWrapperArgs = "--prefix PATH : ${pkgs.lib.makeBinPath (with pkgs; [
      nil
      lua-language-server
      alejandra
      stylua
    ])}";
    configure.packages.nixPlugins.start = with pkgs.vimPlugins; [
      tokyonight-nvim
      mini-nvim
      blink-cmp
      flash-nvim
      conform-nvim
      undotree
      gitsigns-nvim
      diffview-nvim
      vimtex
      direnv-vim
      nvim-treesitter.withAllGrammars
    ];
  };
in {
  home = {
    inherit (hostConfig) username;
    homeDirectory = "/home/${hostConfig.username}";
    stateVersion = "26.05";

    # Curated daily-driver tools (checked against modules/nixos/* to avoid dual-installs)
    packages = with pkgs; [
      neovimPkg
      # Terminal, shell & CLI
      ghostty
      zellij
      starship
      atuin
      zoxide
      eza
      fzf
      bat
      btop
      yazi
      lazygit
      delta
      difftastic
      mergiraf

      # Productivity, research, media & comms
      obsidian
      anki-bin
      zotero
      musescore
      zathura
      mpv
      zulip
      bitwarden-desktop
      antigravity-ide

      # Multi-provider local email aggregator (Proton Bridge + Gmail + Work + Academic IMAP)
      protonmail-bridge
      isync
      notmuch
      aerc
      thunderbird
      w3m
      libsecret

      # Wacom Cintiq 16 test-drive apps (prune unused ones later)
      rnote
      xournalpp
      krita
      mypaint
      inkscape
      ipe
      pkgsRocm.blender
      gimp
    ];
  };

  # Project compartmentalization: per-repo flake.nix + .envrc (zero global project toolchains)
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # Clean GTK dark theme without Stylix overhead
  gtk = {
    enable = true;
    theme = {
      name = "Adwaita-dark";
      package = pkgs.gnome-themes-extra;
    };
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    gtk3.extraConfig.gtk-application-prefer-dark-theme = true;
    gtk4.extraConfig.gtk-application-prefer-dark-theme = true;
  };

  # XDG user directories aligned with the 6-folder layout (zero Desktop/Public/Templates clutter)
  xdg = {
    enable = true;
    userDirs = {
      enable = true;
      createDirectories = false;
      desktop = "$HOME/tmp";
      download = "$HOME/tmp";
      documents = "$HOME/personal";
      music = "$HOME/personal/music";
      pictures = "$HOME/personal/media/pictures";
      videos = "$HOME/personal/media/videos";
      publicShare = "$HOME/tmp";
      templates = "$HOME/tmp";
    };

    # Hot-editable, git-tracked dotfiles (edits take effect immediately without nixos-rebuild!)
    configFile = {
      "hypr".source = link "hypr";
      "niri".source = link "niri";
      "waybar".source = link "waybar";
      "fuzzel".source = link "fuzzel";
      "ghostty".source = link "ghostty";
      "zellij".source = link "zellij";
      "yazi".source = link "yazi";
      "nvim".source = link "nvim";
      "git/config".source = link "git/config";
      "lazygit/config.yml".source = link "lazygit/config.yml";
      "atuin/config.toml".source = link "atuin/config.toml";
      "starship.toml".source = link "starship/starship.toml";
      "zsh/.zshrc".source = link "zsh/.zshrc";
      "wacom-output".source = link "wacom-output";
      "isyncrc".source = link "mail/isyncrc";
      "notmuch/default/config".source = link "mail/notmuch-config";
      "aerc/aerc.conf".source = link "mail/aerc.conf";
    };
  };

  # Point Zsh to XDG ZDOTDIR so zero .zshrc/.zcompdump files pollute $HOME
  home.sessionVariables.ZDOTDIR = "$HOME/.config/zsh";
}
