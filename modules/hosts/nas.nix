{
  config,
  inputs,
  self,
  ...
}:
let
  inherit (config) hosts;
in
{
  flake.nixosConfigurations.nas = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ../../hardware-configurations/nas.nix
      self.nixosModules.alerts
      self.nixosModules.home-manager
      self.nixosModules.nfs-server
      self.nixosModules.openbao
      self.nixosModules.server
      self.nixosModules.sops
      self.nixosModules.ssh-server
      self.nixosModules.vms
      self.nixosModules.zfs
      {
        home-manager.users.x0lie.imports = [
          self.homeModules.cli
          self.homeModules.neovim
        ];

        # Reflects original install; do not change:
        system.stateVersion = "27.05";

        boot = {
          zfs.extraPools = [
            "OlsonNAS"
            "ssd"
          ];
          # To isolate devices from host:
          initrd.kernelModules = [ "vfio_pci" ];
          kernelParams = [
            # Arc A380 and its Audio Controller:
            "vfio-pci.ids=8086:56a5,8086:4f92"
            "zfs.zfs_arc_max=${toString (64 * 1024 * 1024 * 1024)}"
          ];
        };

        networking = {
          hostName = "nas";
          hostId = "4e415331"; # Ties the ZFS pools to this machine.
          useDHCP = false;
          defaultGateway = hosts.router;
          nameservers = [ hosts.router ];
          bridges.br0.interfaces = [ "enp8s0" ];
          interfaces.br0.ipv4.addresses = [
            {
              address = hosts.nas;
              prefixLength = 24;
            }
          ];
        };

        vms = {
          kube01 = {
            uuid = "897ca65b-723e-423c-9a2c-1ac516c1c957";
            cores = 4;
            memory = 16 * 1024;
            autostart = true;
            mac = "00:a0:98:30:e7:14";
            disks = [
              {
                path = "/dev/zvol/ssd/zvols/kube01";
                serial = "z2rdWZMt";
                blockSize = 4096;
              }
              {
                path = "/dev/zvol/ssd/zvols/kube01-apps";
                serial = "KH8qbVyM";
                blockSize = 4096;
              }
            ];
            pciDevices = [
              "0000:03:00.0"
              "0000:04:00.0"
            ];
          };

          kube02 = {
            uuid = "73dd6674-5069-48f3-9e42-914364e002db";
            cores = 4;
            memory = 16 * 1024;
            autostart = true;
            mac = "00:a0:98:25:0e:9a";
            disks = [
              {
                path = "/dev/zvol/ssd/zvols/kube02";
                serial = "M5fQXpra";
                blockSize = 4096;
              }
            ];
          };

          kube03 = {
            uuid = "f23882bc-66d2-440a-b5e4-efac6598ef35";
            cores = 4;
            memory = 16 * 1024;
            autostart = true;
            mac = "00:a0:98:15:74:9a";
            disks = [
              {
                path = "/dev/zvol/ssd/zvols/kube03";
                serial = "wofkONfb";
                blockSize = 4096;
              }
              {
                path = "/dev/zvol/ssd/zvols/kube03-apps";
                serial = "JccmGZCe";
                blockSize = 4096;
              }
            ];
          };
        };
      }
    ];
  };
}
