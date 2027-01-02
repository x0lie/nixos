{ inputs, self, ... }:
{
  flake.nixosConfigurations.laptop = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ../../hardware-configurations/laptop.nix
      self.nixosModules.brave
      self.nixosModules.brightness
      self.nixosModules.docker
      self.nixosModules.encryption
      self.nixosModules.home-manager
      self.nixosModules.hyprland
      self.nixosModules.nfs-client
      self.nixosModules.pc
      self.nixosModules.plasma
      self.nixosModules.ssh-client
      {
        home-manager.users.x0lie.imports = [
          self.homeModules.brave
          self.homeModules.brightness
          self.homeModules.cli
          self.homeModules.desktop
          self.homeModules.hyprland
          self.homeModules.neovim
          self.homeModules.plasma
        ];

        # Reflects original install; do not change:
        system.stateVersion = "26.05";

        networking.hostName = "laptop";
      }
    ];
  };
}
