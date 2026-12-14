{ inputs, ... }:
{
  flake.homeModules.cli =
    {
      config,
      pkgs,
      configDir,
      ...
    }:

    {
      imports = [ inputs.nix-index-database.homeModules.default ];
      home.packages = with pkgs; [
        dnsutils
        fastfetch
        gh
        git
        jq
        p7zip
        python3
        tcpdump
        tree
        wget
      ];

      programs.fish = {
        enable = true;
        interactiveShellInit = ''
          set -g fish_greeting
          fastfetch
        '';
        shellAliases = {
          ls = "ls -al --color";
          d = "docker";
          dcud = "docker compose up -d";
          dcd = "docker compose down";
        };
      };

      programs.direnv.enable = true;

      programs.starship = {
        enable = true;
        enableFishIntegration = true;
      };

      programs.nix-index = {
        enable = true;
        enableFishIntegration = true;
      };
      programs.nix-index-database.comma.enable = true;

      home.file."Projects/.editorconfig".source =
        config.lib.file.mkOutOfStoreSymlink "${configDir}/dotfiles/editorconfig";

      xdg.configFile."starship.toml".source =
        config.lib.file.mkOutOfStoreSymlink "${configDir}/dotfiles/starship/starship.toml";
    };
}
