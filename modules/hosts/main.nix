{ inputs, self, ... }:
{
  flake.nixosConfigurations.main = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ../../hardware-configurations/main.nix
      self.nixosModules.brave
      self.nixosModules.docker
      self.nixosModules.gaming
      self.nixosModules.home-manager
      self.nixosModules.hyprland
      self.nixosModules.nfs-client
      self.nixosModules.pc
      self.nixosModules.plasma
      self.nixosModules.ssh-client
      self.nixosModules.ssh-server
      {
        home-manager.users.x0lie = {
          imports = [
            self.homeModules.brave
            self.homeModules.cli
            self.homeModules.desktop
            self.homeModules.gaming
            self.homeModules.hyprland
            self.homeModules.neovim
            self.homeModules.plasma
          ];
          programs.fish.shellAliases.windows = "sudo efibootmgr -n 0000 && sudo reboot";
        };

        # Reflects original install; do not change:
        system.stateVersion = "26.05";

        networking.hostName = "main";

        boot.loader.limine.extraEntries = ''
          /Windows
              protocol: efi
              path: guid(8f4ac44a-07fa-4b73-8e1f-649307fe4d1a):/EFI/Microsoft/Boot/bootmgfw.efi
        '';

        # 2x4TB raid0 btrfs
        fileSystems."/mnt/hdd" = {
          device = "/dev/disk/by-label/hdd";
          fsType = "btrfs";
          options = [
            "compress=zstd"
            "noatime"
            "nofail"
          ];
        };
      }
    ];
  };
}
