{ self, ... }:
{
  flake.nixosModules.server = {
    imports = [ self.nixosModules.base ];

    boot.loader = {
      efi.canTouchEfiVariables = true;
      systemd-boot = {
        enable = true;
        editor = false;
        configurationLimit = 8;
      };
    };
  };
}
