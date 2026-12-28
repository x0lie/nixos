{ self, ... }:
{
  flake.nixosModules.base =
    { pkgs, ... }:
    {
      imports = [ self.nixosModules.hosts ];

      nix.settings.experimental-features = [
        "nix-command"
        "flakes"
      ];
      nix.settings.auto-optimise-store = true;

      nixpkgs.config.allowUnfree = true;

      time.timeZone = "America/New_York";

      boot.kernelModules = [ "tcp_bbr" ];
      boot.kernel.sysctl."net.core.default_qdisc" = "fq";
      boot.kernel.sysctl."net.ipv4.tcp_congestion_control" = "bbr";

      boot.loader.efi.canTouchEfiVariables = true;
      boot.loader.timeout = 2;

      services.resolved.enable = true;

      programs.nh = {
        enable = true;
        flake = "/home/x0lie/Projects/nixos";
        clean.enable = true;
        clean.dates = "weekly";
        clean.extraArgs = "--keep 8 --keep-since 5d";
      };
      programs.mtr.enable = true;

      programs.fish.enable = true;

      users.users.x0lie = {
        isNormalUser = true;
        uid = 1000;
        extraGroups = [ "wheel" ];
        shell = pkgs.fish;
      };
    };
}
