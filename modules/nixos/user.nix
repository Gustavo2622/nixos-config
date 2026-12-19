# User account (`gustavo`), strict XDG & toolchain hygiene env vars, and Home Manager wiring
{
  inputs,
  pkgs,
  hostConfig,
  ...
}: let
  user = hostConfig.username;
in {
  programs.zsh.enable = true;

  users.mutableUsers = true;
  users.users.${user} = {
    isNormalUser = true;
    description = hostConfig.gitName;
    shell = pkgs.zsh;
    extraGroups = [
      "wheel"
      "networkmanager"
      "libvirtd"
      "video"
      "render"
      "input"
      "lp"
      "scanner"
    ];
  };

  # System-enforced XDG & toolchain hygiene so tools never pollute $HOME
  environment.sessionVariables = {
    XDG_CONFIG_HOME = "$HOME/.config";
    XDG_DATA_HOME = "$HOME/.local/share";
    XDG_STATE_HOME = "$HOME/.local/state";
    XDG_CACHE_HOME = "$HOME/.cache";
    CARGO_HOME = "$HOME/.local/share/cargo";
    RUSTUP_HOME = "$HOME/.local/share/rustup";
    GNUPGHOME = "$HOME/.local/share/gnupg";
    ELAN_HOME = "$HOME/.local/share/elan";
    NPM_CONFIG_USERCONFIG = "$HOME/.config/npm/npmrc";
    PYTHON_HISTORY = "$HOME/.local/state/python_history";
    HISTFILE = "$HOME/.local/state/zsh/history";
    ZDOTDIR = "$HOME/.config/zsh";
    # Keep Anki cleanly inside ~/data/anki
    ANKI_BASE = "$HOME/data/anki";
    EDITOR = "nvim";
    VISUAL = "nvim";
    TERMINAL = "ghostty";
    BROWSER = "firefox";
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "bck";
    extraSpecialArgs = {
      inherit inputs hostConfig;
    };
    users.${user} = import ../home;
  };
}
