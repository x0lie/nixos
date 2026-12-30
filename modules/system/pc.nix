{ self, ... }:
{
  flake.nixosModules.pc =
    { config, pkgs, ... }:
    {
      imports = [ self.nixosModules.base ];

      boot = {
        kernelPackages = pkgs.linuxPackages_7_4;

        kernelModules = [ "ntsync" ];
        kernelParams = [ "preempt=full" ];
        kernel.sysctl."vm.swappiness" = 100;

        loader.limine = {
          enable = true;
          maxGenerations = 8;
          efiInstallAsRemovable = true;

          style = {
            # Catppuccin Mocha
            wallpapers = [ ../../assets/limine-wallpaper.png ];
            wallpaperStyle = "stretched";
            backdrop = "1E1E2E"; # base
            interface = {
              branding = config.networking.hostName;
              brandingColor = "CBA6F7"; # mauve
              helpColor = "A6E3A1"; # green
              helpColorBright = "94E2D5"; # teal
            };
            graphicalTerminal = {
              foreground = "CDD6F4"; # text
              brightForeground = "CDD6F4"; # text
              palette = "45475A;F38BA8;A6E3A1;F9E2AF;89B4FA;F5C2E7;94E2D5;BAC2DE";
              brightPalette = "585B70;F38BA8;A6E3A1;F9E2AF;89B4FA;F5C2E7;94E2D5;A6ADC8";
            };
          };
        };
      };

      swapDevices = [
        {
          device = "/swapfile";
          size = 8192;
          priority = 10;
        }
      ];

      zramSwap = {
        enable = true;
        memoryPercent = 50;
        priority = 100;
      };

      hardware = {
        graphics.enable = true;
        bluetooth.enable = true;
      };

      networking = {
        firewall.checkReversePath = "loose";
        networkmanager.enable = true;
      };

      users.users.x0lie.extraGroups = [
        "networkmanager"
        "input"
      ];

      services = {
        accounts-daemon.enable = true;
        avahi = {
          enable = true;
          nssmdns4 = true;
          openFirewall = true;
        };
        oo7.enable = true;
        pipewire = {
          enable = true;
          pulse.enable = true;
        };
        power-profiles-daemon.enable = true;
        printing.enable = true;
        smartd.notifications.systembus-notify.enable = true;
        upower.enable = true;
      };

      # smartd checks drives at boot, when nobody is logged in to see its popup.
      systemd.user.services.smartd-login-check = {
        description = "Show drive problems found before login";
        wantedBy = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        path = [ pkgs.libnotify ];
        serviceConfig = {
          Type = "oneshot";
          Restart = "on-failure";
          RestartSec = 5;
        };
        script = ''
          problems=$(journalctl --boot --unit smartd --priority crit --output cat --lines 5)
          [ -z "$problems" ] || notify-send --urgency critical "Drive problem" "$problems"
        '';
      };

      security.polkit = {
        enable = true;
        enablePkexecWrapper = true;
      };
    };
}
