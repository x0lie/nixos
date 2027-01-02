#!/usr/bin/env bash
# Installs a host onto a disk you pick, erasing it. Run from the NixOS live USB, booted in UEFI mode.
#
#   use nmtui for internet if no ethernet
#   git clone https://github.com/x0lie/nixos.git && cd nixos
#   sudo ./install.sh HOST   # e.g. laptop
#
set -euo pipefail

die() {
  echo "error: $*" >&2
  exit 1
}

# Whether the BIOS has no Secure Boot keys, and so accepts new ones.
setup_mode() {
  [[ $(od -An -tu1 -j4 /sys/firmware/efi/efivars/SetupMode-*) -eq 1 ]]
}

[[ $# -eq 1 ]] || die "usage: sudo ./install.sh HOST"
host=$1
user=x0lie
src=$(dirname "$(readlink -f "$0")")
repo=/mnt/home/$user/Projects/nixos

[[ $EUID -eq 0 ]] || die "run this with sudo"
[[ -d /sys/firmware/efi ]] || die "not booted in UEFI mode"
grep -qs "nixosConfigurations\.$host " "$src/modules/hosts/$host.nix" || die "no host named $host"
! mountpoint -q /mnt || die "/mnt is in use."
if grep -q "nixosModules\.encryption$" "$src/modules/hosts/$host.nix"; then
  encrypt=1
  setup_mode || die "$host uses encryption, so clear the Secure Boot keys in the BIOS first (Setup Mode)"
fi

mapfile -t disks < <(lsblk -dnpo NAME,TYPE,SIZE,MODEL,SERIAL | grep ' disk ')
PS3="Disk to install $host on: "
COLUMNS=1 # One disk per line.
select choice in "${disks[@]}"; do
  [[ -z $choice ]] || break
done
[[ -n ${choice:-} ]] || die "no disk picked"
disk=${choice%% *}
[[ -z $(lsblk -no MOUNTPOINTS "$disk") ]] || die "$disk is mounted"

lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,LABEL "$disk"
read -rp "Type 'erase' to erase this disk and install $host on it: " answer
[[ $answer == erase ]] || die "nothing was changed"

[[ ! -e /dev/mapper/root ]] || cryptsetup close root # From an earlier try.
# Partitions first: ZFS, RAID and LVM labels are inside them, and outlive the partition table.
lsblk -lnpo NAME "$disk" | tac | xargs wipefs -a
parted -s "$disk" -- \
  mklabel gpt \
  mkpart ESP fat32 1MiB 1025MiB \
  set 1 esp on \
  mkpart root ext4 1025MiB 100%
udevadm settle

# nvme0n1 has nvme0n1p1, sda has sda1, etc.
part=$disk
[[ $disk != *[0-9] ]] || part+=p
root=${part}2
if [[ -n ${encrypt:-} ]]; then
  echo "Set a recovery passphrase, for when the TPM can't unlock the disk"
  until cryptsetup luksFormat --batch-mode --verify-passphrase "$root"; do
    echo "Try again"
  done
  cryptsetup open "$root" root
  root=/dev/mapper/root
fi
mkfs.fat -F 32 -n boot "${part}1"
mkfs.ext4 -F -L nixos "$root"
mount --mkdir "$root" /mnt
mount --mkdir -o umask=0077 "${part}1" /mnt/boot

mkdir -p "$(dirname "$repo")"
cp -r "$src" "$repo"
# Pulling over HTTPS needs no login, pushing uses the machine's SSH key.
git -C "$repo" config remote.origin.pushurl git@github.com:x0lie/nixos.git
nixos-generate-config --root /mnt --show-hardware-config >"$repo/hardware-configurations/$host.nix"
git -C "$repo" add "hardware-configurations/$host.nix" # The flake can't see untracked files.

nixos-install --root /mnt --flake "$repo#$host" --no-root-passwd

nixos-enter --root /mnt -c "chown -R $user: /home/$user"
for account in root "$user"; do
  echo "Set a password for $account"
  until nixos-enter --root /mnt -c "passwd $account"; do
    echo "Try again"
  done
done

echo "Done, reboot into $disk."
if [[ -n ${encrypt:-} ]]; then
  if setup_mode; then
    echo "warning: the BIOS didn't take the Secure Boot keys. Before the next step, boot $host and run:"
    echo "  sudo sbctl enroll-keys --microsoft"
  fi
  echo "Next, turn on Secure Boot in the BIOS, boot $host and run: sudo tpm-enroll"
fi
