{ ... }:
{
  flake.nixosModules.zfs =
    { config, ... }:
    {
      boot = {
        supportedFilesystems = [ "zfs" ];
        zfs = {
          devNodes = "/dev/disk/by-partuuid";
          forceImportRoot = false;
        };
      };

      services.zfs = {
        autoScrub = {
          enable = true;
          interval = "monthly";
        };
        trim.interval = "daily";
      };

      # Signals when zvols are ready so consumers (VMs) can wait for them. ZFS ships
      # this service, but it always says ready unless it has this in its PATH.
      systemd.services.zfs-volume-wait.path = [ config.boot.zfs.package ];
    };
}
