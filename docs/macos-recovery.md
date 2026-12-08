# MacOS Upgrade Recovery

MacOS major upgrades will break nix configs, disable nix-daemon, umount and lock apfs volume.

## Recover Networks

```
dig @223.5.5.5 www.apple.com +short

sudo killall -HUP mDNSResponder
sudo dscacheutil -flushcache

ping -c 2 www.apple.com
```

## Recover APFS Volume

```
printf 'nix\t\n' | sudo tee -a /etc/synthetic.conf
sudo /System/Library/Filesystems/apfs.fs/Contents/Resources/apfs.util -t

security find-generic-password -a "Nix Store" -w /Library/Keychains/System.keychain \
  | sudo diskutil apfs unlockVolume "Nix Store" -stdinpassphrase
```

## Recover Nix-daemon

```
. '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'

sudo launchctl enable system/org.nixos.nix-daemon
sudo launchctl bootstrap system /Library/LaunchDaemons/org.nixos.nix-daemon.plist
sudo launchctl kickstart -k system/org.nixos.nix-daemon
```

## Recover Nix-config

```
ls -la /nix/var/nix/profiles/system*
sudo /nix/var/nix/profiles/system/activate

# build/switch again from nix-config if something still missing.
```
