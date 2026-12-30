{ config, lib, ... }:
let
  inherit (config) hosts;
  prometheusNodes = [
    hosts.kube01
    hosts.kube02
    hosts.kube03
  ];
in
{
  # Only collects; alerts handled elsewhere.
  flake.nixosModules.monitoring =
    { config, pkgs, ... }:
    let
      inherit (config.services.prometheus.exporters.node) port;
    in
    {
      services.prometheus.exporters.node = {
        enable = true;
        enabledCollectors = [ "systemd" ];
      };

      # The exporter has no login, so only allow the nodes Prometheus runs on.
      networking.firewall.extraCommands = ''
        iptables -A nixos-fw -p tcp -s ${lib.concatStringsSep "," prometheusNodes} --dport ${toString port} -j nixos-fw-accept
      '';

      services.smartd = {
        enable = true;
        # Watch everything, and also warn about newly reallocated sectors (5) and SATA link
        # errors (199). Short self-test on Sundays at 2AM, long one on the 15th at 3AM.
        defaults.monitored = "-a -o on -R 5! -R 199! -s (S/../../7/02|L/../15/./03)";
      };

      environment.systemPackages = [ pkgs.smartmontools ];
    };
}
