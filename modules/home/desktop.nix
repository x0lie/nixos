{ inputs, ... }:
{
  flake.homeModules.desktop =
    {
      config,
      pkgs,
      configDir,
      ...
    }:

    {
      imports = [ inputs.nixcord.homeModules.nixcord ];

      home.packages = with pkgs; [
        adw-gtk3
        awscli2
        claude-code
        efibootmgr
        fluxcd
        freecad
        go-task
        grimblast
        hyprpicker
        kitty
        kubecolor
        kubectl
        nemo
        nerd-fonts.jetbrains-mono
        openbao
        pinta
        plezy
        qtengine
        sops
        spotify
        talhelper
        talosctl
        terraform
        vesktop
        virt-manager
        vlc
        wireguard-tools
        wpsoffice
      ];

      programs.fish = {
        shellAliases = {
          k = "kubecolor";
          t = "talosctl";
          dbpt = "cd ~/Projects/pia-tun && docker buildx build --load -t x0lie/pia-tun:local . && cd ../testing && docker compose up -d --remove-orphans && docker logs pia-tun -f";
        };
      };

      programs.go.enable = true;

      programs.nixcord = {
        enable = true;
        discord.enable = false;
        discord.phoenix = {
          enable = true;
          patch.enable = true;
        };
      };

      home.pointerCursor = {
        enable = true;
        package = pkgs.catppuccin-cursors.latteDark;
        name = "catppuccin-latte-dark-cursors";
        size = 24;
        gtk.enable = true;
        x11.enable = true;
        hyprcursor.enable = true;
      };

      dconf.settings."org/virt-manager/virt-manager/connections" = {
        uris = [ "qemu+ssh://x0lie@nas/system" ];
        autoconnect = [ "qemu+ssh://x0lie@nas/system" ];
      };

      home.file.".config/kitty".source =
        config.lib.file.mkOutOfStoreSymlink "${configDir}/dotfiles/kitty";

      xdg.configFile."wireplumber/wireplumber.conf.d/51-prefer-minifuse-mic.conf".text = ''
        monitor.alsa.rules = [
          {
            matches = [
              { node.name = "~alsa_input.usb-ARTURIA_MiniFuse.*Mic.*" }
            ]
            actions = {
              update-props = {
                priority.session = 3000
              }
            }
          }
        ]
      '';
    };
}
