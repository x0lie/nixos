{ config, lib, ... }:
let
  inherit (config) hosts;
  nfsgroup = 1001;

  homeDirs = [
    "Documents"
    "Pictures"
    "Music"
  ];
  nfsMountOpts = [
    "x-systemd.automount"
    "x-systemd.idle-timeout=600"
    "x-systemd.mount-timeout=10"
    "nofail"
    "_netdev"
  ];
in
{
  flake.nixosModules.nfs-server =
    let
      kube = [
        hosts.kube-vip
        hosts.kube01
        hosts.kube02
        hosts.kube03
      ];
      opts = "rw,sync,no_subtree_check";
      squash = uid: gid: "${opts},all_squash,anonuid=${toString uid},anongid=${toString gid}";
      export =
        path: options: clients:
        "${path} ${lib.concatMapStringsSep " " (client: "${client}(${options})") clients}";

      k8s = 10000;
      tape = 26; # Debian's tape group, which the postgres backups are written as.

      home = "/mnt/OlsonNAS/home/x0lie";
      appdata = "/mnt/OlsonNAS/nfs/appdata";
      pgBackups = "/mnt/OlsonNAS/nfs/backups/postgres-cluster";
      media = "/mnt/OlsonNAS/nfs/media";
      torrents = "/mnt/ssd/torrents";
    in
    {
      users.groups.k8s.gid = k8s;
      users.users.k8s = {
        isSystemUser = true;
        uid = k8s;
        group = "k8s";
      };

      services.nfs = {
        settings.nfsd.vers3 = false;
        server = {
          enable = true;
          exports = lib.concatLines [
            (export home opts [
              hosts.main
              hosts.laptop
              hosts.garage
            ])
            (export appdata (squash k8s k8s) (kube ++ [ hosts.main ]))
            (export media (squash k8s k8s) (kube ++ [ hosts.main ]))
            (export pgBackups (squash k8s tape) kube)
            (export torrents (squash k8s k8s) kube)
          ];
        };
      };
      networking.firewall.allowedTCPPorts = [ 2049 ];

      # Refuse to start unless every dataset is really mounted.
      systemd.services.nfs-server = {
        after = [ "zfs-mount.service" ];
        unitConfig.AssertPathIsMountPoint = [
          home
          appdata
          pgBackups
          media
          torrents
        ];
      };

    };

  flake.nixosModules.nfs-client = {
    users.groups.nfsgroup.gid = nfsgroup;
    users.users.x0lie.extraGroups = [ "nfsgroup" ];

    fileSystems = {
      "/mnt/nfs/media" = {
        device = "nas:/mnt/OlsonNAS/nfs/media";
        fsType = "nfs";
        options = nfsMountOpts;
      };
      "/mnt/nfs/x0lie" = {
        device = "nas:/mnt/OlsonNAS/home/x0lie";
        fsType = "nfs";
        options = nfsMountOpts;
      };
    }
    // lib.listToAttrs (
      map (
        d:
        lib.nameValuePair "/home/x0lie/${d}" {
          device = "nas:/mnt/OlsonNAS/home/x0lie/${d}";
          fsType = "nfs";
          options = nfsMountOpts;
        }
      ) homeDirs
    );
  };
}
