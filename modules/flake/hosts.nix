{ config, lib, ... }:
let
  hosts = config.hosts;
in
{
  options.hosts = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
  };

  config.hosts = {
    router = "192.168.1.1";
    nas = "192.168.1.2";
    kube-vip = "192.168.1.10";
    kube01 = "192.168.1.11";
    kube02 = "192.168.1.12";
    kube03 = "192.168.1.13";
    main = "192.168.1.100";
    laptop = "192.168.1.101";
    garage = "192.168.1.102";
  };

  # Resolves host names into addresses; creates ip = [ name ] for each host
  config.flake.nixosModules.hosts = {
    networking.hosts = lib.mapAttrs' (name: address: lib.nameValuePair address [ name ]) hosts;
  };
}
