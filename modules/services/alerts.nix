{ ... }:
{
  # Sends alerts directly to Discord: whatever ZED and smartd report, and any failed service.
  flake.nixosModules.alerts =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # A file holding the webhook URL.
      webhook = config.sops.secrets.discord-webhook.path;

      # Usage: notify-discord TITLE < MESSAGE
      notify = pkgs.writeShellApplication {
        name = "notify-discord";
        runtimeInputs = with pkgs; [
          coreutils
          curl
          jq
        ];
        text = ''
          # Discord rejects titles over 256 characters and descriptions over 4096.
          jq -n --arg title "$1" --arg body "$(cat)" \
            '{embeds: [{title: $title[:256], description: "```\n\($body[:4000])\n```"}]}' |
            curl --silent --show-error --fail --output /dev/null \
              --connect-timeout 5 --retry 3 --retry-all-errors --json @- --variable url@${webhook} --expand-url '{{url:trim}}'
        '';
      };

      smartdNotify = pkgs.writeShellScript "smartd-notify-discord" ''
        printf '%s\n' "$SMARTD_FULLMESSAGE" | ${lib.getExe notify} "$SMARTD_SUBJECT"
      '';
    in
    {
      sops.secrets.discord-webhook = { };

      environment.systemPackages = [ notify ];

      services.zfs.zed.settings = {
        ZED_EMAIL_ADDR = "discord"; # Unused, but nothing is sent without one.
        ZED_EMAIL_PROG = lib.getExe notify;
        ZED_EMAIL_OPTS = "'@SUBJECT@'";
        ZED_NOTIFY_DATA = true; # Unrecoverable data errors.
        ZED_NOTIFY_VERBOSE = true; # Clean scrubs too, which shows that alerts still work.
      };

      services.smartd = {
        notifications.wall.enable = false;
        # Repeats daily, as a message that fails to send is otherwise never retried.
        defaults.monitored = "-m <nomailer> -M daily -M exec ${smartdNotify}";
      };

      # Applies to every service, which NixOS has no option for. The empty file exempts
      # notify-failure itself, and does the same for any other service. Failed assertions
      # don't trigger this: when a dataset is missing, it's the import or mount that reports.
      systemd.packages = [
        (pkgs.writeTextDir "etc/systemd/system/service.d/10-notify-failure.conf" ''
          [Unit]
          OnFailure=notify-failure@%N.service
        '')
        (pkgs.writeTextDir "etc/systemd/system/notify-failure@.service.d/10-notify-failure.conf" "")
      ];

      systemd.services."notify-failure@" = {
        description = "Report failure of %i to Discord";
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        serviceConfig.Type = "oneshot";
        scriptArgs = "%i";
        startLimitIntervalSec = 60 * 60;
        startLimitBurst = 2;
        script = ''
          journalctl --boot --unit "$1" --lines 15 --no-pager --no-hostname |
            ${lib.getExe notify} "$1 failed on ${config.networking.hostName}"
        '';
      };
    };
}
