{ ... }:
{
  # install.sh encrypts the disk of any host that imports this.
  flake.nixosModules.encryption =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (config.boot.initrd.luks.devices) root;

      # Run once after installing, and again if the TPM stops unlocking the disk.
      tpmEnroll = pkgs.writeShellApplication {
        name = "tpm-enroll";
        text = ''
          [[ $(bootctl status 2>/dev/null) == *"Secure Boot: enabled"* ]] || {
            echo "error: turn on Secure Boot in the BIOS first" >&2
            exit 1
          }
          # Separately, as enrolling does nothing if the old key looks the same.
          systemd-cryptenroll --wipe-slot=tpm2 ${root.device}
          # 7 is the Secure Boot state. 15 is only zero until the disk is unlocked, so nothing
          # that starts after that can get the key.
          systemd-cryptenroll --tpm2-device=auto \
            --tpm2-pcrs=7+15:sha256=${lib.strings.replicate 64 "0"} ${root.device}
        '';
      };
    in
    {
      boot = {
        loader.limine = {
          panicOnChecksumMismatch = true;
          secureBoot = {
            enable = true;
            autoGenerateKeys = true;
            autoEnrollKeys.enable = true;
          };
        };

        initrd.luks.devices.root = {
          device = lib.mkDefault "/dev/disk/by-partlabel/root";
          allowDiscards = true;
          crypttabExtraOpts = [
            "tpm2-device=auto"
            "tpm2-measure-pcr=yes" # Into 15.
          ];
        };
        kernelParams = [ "systemd.tpm2_measured_os=1" ]; # Nothing is measured without it.
      };

      environment.systemPackages = [
        pkgs.sbctl
        tpmEnroll
      ];
    };
}
