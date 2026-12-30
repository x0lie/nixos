{ self, ... }:
{
  flake.nixosModules.base =
    { pkgs, ... }:
    {
      imports = [
        self.nixosModules.hosts
        self.nixosModules.monitoring
      ];

      nix.settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        auto-optimise-store = true;
      };

      nixpkgs.config.allowUnfree = true;

      time.timeZone = "America/New_York";

      boot = {
        kernelModules = [ "tcp_bbr" ];
        kernel.sysctl = {
          "net.core.default_qdisc" = "fq";
          "net.ipv4.tcp_congestion_control" = "bbr";
        };
        loader = {
          efi.canTouchEfiVariables = true;
          timeout = 2;
        };
      };

      services.resolved.enable = true;

      programs = {
        mtr.enable = true;
        fish.enable = true;
        nh = {
          enable = true;
          flake = "/home/x0lie/Projects/nixos";
          clean = {
            enable = true;
            dates = "weekly";
            extraArgs = "--keep 8 --keep-since 5d";
          };
        };
      };

      users.users.x0lie = {
        uid = 1000;
        isNormalUser = true;
        extraGroups = [ "wheel" ];
        shell = pkgs.fish;
      };
    };
}
