{ ... }:
{
  # Declarative libvirt VMs. Switching never starts or restarts a VM. Changed definitions
  # take effect the next time the VM is shut down and started (reboots inside the guest
  # don't count). Removing a definition shuts down and removes the respective VM but
  # never touches its disks. Renaming a VM works but the MAC and UUID will change if
  # not made explicit in the config.
  flake.nixosModules.vms =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (lib) mkOption types escapeXML;
      cfg = config.vms;
      libvirt = config.virtualisation.libvirtd.package;

      # Marks domains this module owns so hand-made ones are left alone.
      ns = "https://nixos.org/ns/vms";

      pciAddress = "([0-9a-f]{4}):([0-9a-f]{2}):([0-9a-f]{2})\\.([0-7])";

      # The second digit must be even: odd ones are multicast (not supported in libvirt).
      macAddress = "[0-9a-fA-F][02468aceACE](:[0-9a-fA-F]{2}){5}";

      diskType = types.submodule {
        options = {
          path = mkOption { type = types.str; };
          serial = mkOption {
            type = types.nullOr types.str;
            default = null;
          };
          blockSize = mkOption {
            type = types.nullOr types.int;
            default = null;
            description = "Logical and physical sector size. Must match what the guest formatted against.";
          };
        };
      };

      vmType = types.submodule (
        { name, ... }:
        {
          options = {
            uuid = mkOption {
              type = types.str;
              # Stable across rebuilds, so redefining a domain never trips over a new UUID.
              default =
                let
                  h = builtins.hashString "sha256" name;
                  part = start: len: builtins.substring start len h;
                in
                "${part 0 8}-${part 8 4}-${part 12 4}-${part 16 4}-${part 20 12}";
              description = "Set to keep a carried-over guest's SMBIOS identity. Otherwise derived from the name.";
            };
            cores = mkOption { type = types.int; };
            memory = mkOption {
              type = types.int;
              description = "Memory in MiB.";
            };
            autostart = mkOption {
              type = types.bool;
              default = false;
              description = "Start when the host boots. A switch never starts a VM.";
            };
            disks = mkOption {
              type = types.listOf (types.coercedTo types.str (path: { inherit path; }) diskType);
              description = "Block devices, in boot order.";
            };
            iso = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "Installer image. Must be readable by the qemu-libvirtd user, so not in a home folder.";
            };
            mac = mkOption {
              type = types.strMatching macAddress;
              # Stable like the UUID. libvirt would pick a new random one on every define.
              default =
                let
                  h = builtins.hashString "sha256" name;
                  byte = start: builtins.substring start 2 h;
                in
                "52:54:00:${byte 0}:${byte 2}:${byte 4}";
              description = "Set to keep a carried-over guest's address. Otherwise derived from the name.";
            };
            bridge = mkOption {
              type = types.str;
              default = "br0";
            };
            pciDevices = mkOption {
              type = types.listOf (types.strMatching pciAddress);
              default = [ ];
              description = "Host PCI addresses to pass through, like 0000:03:00.0.";
            };
          };
        }
      );

      diskXml =
        index: disk:
        let
          target = "vd" + builtins.elemAt lib.strings.lowerChars index;
        in
        ''
          <disk type='block' device='disk'>
            <driver name='qemu' type='raw' cache='none' io='threads' discard='unmap'/>
            <source dev='${escapeXML disk.path}'/>
            <target dev='${target}' bus='virtio'/>
            ${lib.optionalString (disk.serial != null) "<serial>${escapeXML disk.serial}</serial>"}
            ${lib.optionalString (disk.blockSize != null)
              "<blockio logical_block_size='${toString disk.blockSize}' physical_block_size='${toString disk.blockSize}'/>"
            }
            <boot order='${toString (index + 1)}'/>
          </disk>
        '';

      # Optional and last in the boot order.
      isoXml =
        vm:
        lib.optionalString (vm.iso != null) ''
          <disk type='file' device='cdrom'>
            <driver name='qemu' type='raw'/>
            <source file='${escapeXML vm.iso}' startupPolicy='optional'/>
            <target dev='sda' bus='sata'/>
            <readonly/>
            <boot order='${toString (lib.length vm.disks + 1)}'/>
          </disk>
        '';

      hostdevXml =
        address:
        let
          part = builtins.elemAt (builtins.match pciAddress address);
        in
        ''
          <hostdev mode='subsystem' type='pci' managed='yes'>
            <source>
              <address domain='0x${part 0}' bus='0x${part 1}' slot='0x${part 2}' function='0x${part 3}'/>
            </source>
          </hostdev>
        '';

      domainXml = name: vm: hash: ''
        <domain type='kvm'>
          <name>${escapeXML name}</name>
          <uuid>${vm.uuid}</uuid>
          <metadata><nixos:managed xmlns:nixos='${ns}' hash='${hash}'/></metadata>
          <memory unit='MiB'>${toString vm.memory}</memory>
          <vcpu>${toString vm.cores}</vcpu>
          <os firmware='efi'>
            <type arch='x86_64' machine='q35'>hvm</type>
            <firmware><feature enabled='no' name='secure-boot'/></firmware>
          </os>
          <features>
            <acpi/>
            <apic/>
          </features>
          <cpu mode='host-passthrough'>
            <topology sockets='1' dies='1' cores='${toString vm.cores}' threads='1'/>
          </cpu>
          <devices>
            ${lib.concatStrings (lib.imap0 diskXml vm.disks)}${isoXml vm}
            <interface type='bridge'>
              <source bridge='${escapeXML vm.bridge}'/>
              <mac address='${vm.mac}'/>
              <model type='virtio'/>
            </interface>
            ${lib.concatMapStrings hostdevXml vm.pciDevices}
            <graphics type='spice' autoport='yes' listen='127.0.0.1'/>
            <video><model type='bochs'/></video>
            <input type='tablet' bus='usb'/>
            <serial type='pty'/>
            <channel type='unix'><target type='virtio' name='org.qemu.guest_agent.0'/></channel>
          </devices>
        </domain>
      '';

      # Identifies a definition. Kept in the domain's metadata, where a running VM holds on to
      # the one it was started with. "" used because the hash is stored inside the XML it describes.
      hashFor = name: vm: builtins.hashString "sha256" (domainXml name vm "");

      domainFile =
        name: vm:
        pkgs.writeTextFile {
          name = "${name}.xml";
          # Fails the build on XML that libvirt's schema rejects.
          checkPhase = ''
            ${libvirt}/bin/virt-xml-validate "$target" domain
          '';
          text = domainXml name vm (hashFor name vm);
        };

      vms = lib.attrValues cfg;
      diskPaths = map (disk: disk.path) (lib.concatMap (vm: vm.disks) vms);
      pciDevices = lib.concatMap (vm: vm.pciDevices) vms;

      # An assertion that no two VMs, or one VM twice, use the same value. PCI devices may be
      # shared since libvirt only lets one VM run with them at a time.
      unique = what: values: {
        assertion = lib.allUnique values;
        message = "vms: the same ${what} is used more than once";
      };
    in
    {
      options.vms = mkOption {
        type = types.attrsOf vmType;
        default = { };
        description = "libvirt domains to define. Removing one here shuts it down and undefines it, leaving its disks.";
      };

      # Applies even with no VMs declared, so removing the last one still cleans it up.
      config = {
        assertions = [
          (unique "MAC address" (map (vm: lib.toLower vm.mac) vms))
          (unique "UUID" (map (vm: lib.toLower vm.uuid) vms))
          (unique "disk" diskPaths)
        ];

        # At switch time, warns about missing devices and which VMs need restarting. Never aborts,
        # as the switch may be what fixes it. Skipped for `nixos-rebuild boot` and nixos-install,
        # as the pools may not be imported yet.
        system.preSwitchChecks.vms = ''
          if [ "$2" = switch ] || [ "$2" = test ]; then
            paths=(${
              lib.escapeShellArgs (diskPaths ++ map (address: "/sys/bus/pci/devices/${address}") pciDevices)
            })
            for path in "''${paths[@]}"; do
              [ -e "$path" ] || echo "vms: warning: $path does not exist, VMs that use it won't start"
            done

            # Prints nothing for VMs that are off or made by hand.
            ${lib.concatStrings (
              lib.mapAttrsToList (name: vm: ''
                case "$(${libvirt}/bin/virsh -c qemu:///system metadata --live ${lib.escapeShellArg name} ${ns} 2>/dev/null || true)" in
                  *${hashFor name vm}*) ;;
                  *managed*) echo ${lib.escapeShellArg "vms: ${name} has a changed definition, shut it down and start it to apply"} ;;
                esac
              '') cfg
            )}
          fi
        '';

        virtualisation.libvirtd = {
          enable = true;
          # vms-define decides what starts on boot. The default would also resume
          # every VM that happened to be running at shutdown.
          onBoot = "ignore";
          onShutdown = "shutdown";
          # Shut all VMs down at once, sharing one 5 minute limit.
          parallelShutdown = lib.length vms;
          # To avoid VM escapees having root on host.
          qemu.runAsRoot = false;
        };

        users.users.x0lie.extraGroups = [ "libvirtd" ];
        # Without this, virsh as a normal user shows that user's own empty VM list.
        environment.sessionVariables.LIBVIRT_DEFAULT_URI = "qemu:///system";

        # AMD enables the IOMMU by default; Intel needs it asked for.
        boot.kernelParams = lib.mkIf (pciDevices != [ ]) [
          "intel_iommu=on"
          "iommu=pt"
        ];

        # VM disks may be zvols, whose /dev links appear some time after the pools are
        # imported. Does nothing on hosts without ZFS.
        systemd.services.libvirtd = {
          wants = [ "zfs-volumes.target" ];
          after = [ "zfs-volumes.target" ];
        };

        # VMs may mount shares from this host.
        systemd.services.libvirt-guests.after = [ "nfs-server.service" ];

        # Makes libvirt match `vms`; removes VMs no longer in config and defines those declared.
        # On the first run after host boots, autostart VMs are started. Does not rely on libvirt's
        # autostart because libvirt runs before vms-define does (would run with old definitions).
        systemd.services.vms-define = {
          description = "Update libvirt VM definitions";
          wantedBy = [ "multi-user.target" ];
          after = [ "libvirtd.service" ];
          requires = [ "libvirtd.service" ];
          path = [ libvirt ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            failed=0

            # Remove VMs this module made that are no longer in config.
            while read -r vm; do
              case "$vm" in "" ${
                lib.concatMapStrings (name: " | ${lib.escapeShellArg name}") (lib.attrNames cfg)
              }) continue ;; esac
              # Succeeds even without the mark, so check the output.
              virsh metadata --config "$vm" ${ns} 2>/dev/null | grep -q managed || continue
              if [ "$(virsh domstate "$vm")" != "shut off" ]; then
                # Wait for shutdown (for renamed VMs to let go of their UUID and disks).
                virsh shutdown "$vm" &&
                  virsh await "$vm" --condition domain-inactive --timeout 300 ||
                  { failed=1; continue; }
              fi
              virsh undefine --nvram "$vm" || failed=1
            done < <(virsh list --all --name)

            # Takes effect on a running VM's next start, not its live state.
            ${lib.concatStrings (
              lib.mapAttrsToList (name: vm: "virsh define ${domainFile name vm} || failed=1\n") cfg
            )}
            # Autostart only while the host is booting, not on a switch.
            if [ "$(systemctl is-system-running)" = starting ]; then
              for vm in ${lib.escapeShellArgs (lib.attrNames (lib.filterAttrs (_: vm: vm.autostart) cfg))}; do
                [ "$(virsh domstate "$vm")" != "shut off" ] || virsh start "$vm" || failed=1
              done
            fi
            exit $failed
          '';
        };
      };
    };
}
