{ config, ... }:
let
  inherit (config) hosts;
in
{
  flake.nixosModules.openbao =
    { ... }:
    let
      dataset = "/mnt/OlsonNAS/openbao";
    in
    {
      services.openbao = {
        enable = true;
        settings = {
          ui = true;
          api_addr = "http://${hosts.nas}:8200";
          listener.default = {
            type = "tcp";
            address = "0.0.0.0:8200";
            tls_disable = true;
          };
          storage.raft = {
            path = "${dataset}/raft";
            node_id = "nas";
          };
          # Required by raft, but unused with a single node.
          cluster_addr = "http://127.0.0.1:8201";
        };
      };

      # DynamicUser picks this up by name, so the dataset's files keep a fixed owner.
      users.users.openbao = {
        isSystemUser = true;
        group = "openbao";
      };
      users.groups.openbao = { };

      # Refuse to start if the dataset isn't mounted.
      systemd.services.openbao = {
        after = [ "zfs-mount.service" ];
        unitConfig.AssertPathIsMountPoint = dataset;
        # The module only allows writing under /var/lib by default.
        serviceConfig.ReadWritePaths = [ dataset ];
      };

      environment.variables.BAO_ADDR = "http://127.0.0.1:8200";
      networking.firewall.allowedTCPPorts = [ 8200 ];
    };
}
