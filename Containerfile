# Renovate pins this to a digest and auto-merges digest bumps.
# Fedora release upgrades (45 -> 46) are a deliberate manual change.
FROM quay.io/fedora/fedora-bootc:45@sha256:a606338c2a6ce73e86bfca84aea68ca8068baae2662b5f38120b0c7aa78c0e6b

# renovate: datasource=github-releases depName=ryanoasis/nerd-fonts
ARG NERD_FONTS_VERSION=3.5.1
# Update by hand with NERD_FONTS_VERSION; a mismatch fails the build.
ARG NERD_FONTS_SHA256=054a4a369cdcc5d57e9bc91ea56dfefd66c71c253dcb0c0d7b72c0810373da26

# Build-only helpers, removed before the final lint.
COPY build/ /tmp/build/

# Third-party repo definitions are needed before installing packages.
# The rest of files/ is copied after packages so our configs always win.
COPY files/etc/yum.repos.d/ /etc/yum.repos.d/

# Hardware enablement. Weak deps allowed so firmware pulls in vendor subpackages.
# cups-filters is explicit: driverless (IPP Everywhere) printing needs it.
# bolt authorizes Thunderbolt/USB4 devices (automatically with the IOMMU on);
# fprintd drives fingerprint readers (Noctalia's lock screen uses it over D-Bus).
# Both start on demand, so nothing runs on laptops without the hardware.
# pciutils (lspci) for hardware checks; it used to arrive only as a weak dep.
# No NetworkManager-bluetooth: it requires the mobile broadband plugin and
# ModemManager, which ran at every boot, and only adds internet over a
# Bluetooth tether. Bluetooth devices and phone hotspots don't need it.
RUN dnf5 install -y \
      linux-firmware \
      alsa-sof-firmware \
      alsa-ucm \
      alsa-utils \
      iwlwifi-mld-firmware \
      iwlbluetooth-firmware \
      mesa-dri-drivers \
      mesa-va-drivers \
      mesa-vulkan-drivers \
      libva-intel-media-driver \
      libva-utils \
      pciutils \
      fwupd \
      upower \
      thermald \
      intel-lpmd \
      bolt \
      fprintd \
      bluez \
      NetworkManager-wifi \
      zram-generator-defaults \
      firewalld \
      cups \
      cups-filters \
    && dnf5 clean all

# Desktop, applications, and CLI tools.
# Nautilus draws previews through separate thumbnailers: glycin's for images
# and Papers' for PDFs (without the Papers app). No video thumbnailer for
# now: most videos are H.264 or HEVC, which Fedora can't decode, and
# OpenH264's patent licence only covers copies downloaded from Cisco, not one
# built into this image. gst-thumbnailers would add WebM/VP9 previews.
# default-fonts-core-emoji is Fedora's pick for the color emoji font (Noto
# Color Emoji today); without it emoji show as empty boxes in Brave.
RUN dnf5 --setopt=install_weak_deps=False install -y \
      greetd \
      greetd-selinux \
      tuigreet \
      niri \
      noctalia \
      polkit \
      gnome-keyring \
      gnome-keyring-pam \
      xdg-desktop-portal \
      xdg-desktop-portal-gnome \
      xdg-desktop-portal-gtk \
      xdg-user-dirs \
      xdg-utils \
      pipewire \
      pipewire-alsa \
      pipewire-pulseaudio \
      wireplumber \
      playerctl \
      brightnessctl \
      wl-clipboard \
      tuned \
      tuned-ppd \
      gvfs \
      gvfs-fuse \
      gvfs-smb \
      flatpak \
      nautilus \
      glycin-thumbnailer \
      papers-thumbnailer \
      adw-gtk3-theme \
      gnome-calculator \
      swayimg \
      zathura \
      zathura-pdf-poppler \
      sound-theme-freedesktop \
      rsms-inter-vf-fonts \
      default-fonts-core-emoji \
      git-core \
      git-delta \
      git-lfs \
      betterleaks \
      ShellCheck \
      gh \
      just \
      jq \
      tldr \
      chezmoi \
      neovim \
      gcc \
      tree-sitter-cli \
      nodejs \
      nodejs-npm \
      bat \
      btop \
      eza \
      fd-find \
      fzf \
      ripgrep \
      wget2-wget \
      yq \
      zoxide \
      dnf5-plugins \
    && dnf5 clean all

# Virtualization for testing images and installers. Socket-activated:
# no daemon runs until a VM tool connects. Only the libvirt drivers these
# VMs use: libvirt-daemon-kvm adds every storage backend (iSCSI, Gluster,
# RBD, LVM...), and iSCSI's NetworkManager hook made the login wait for
# Wi-Fi. Weak deps off, so virt-manager doesn't pull the bundle back; kept
# from them: SELinux policy for the TPM emulator and user-mode networking,
# virt-manager's XML editor, and PipeWire's JACK library (instead of JACK2)
# for QEMU's audio.
RUN dnf5 --setopt=install_weak_deps=False install -y \
      virt-manager \
      virt-install \
      virt-viewer \
      gtksourceview4 \
      libvirt-daemon-driver-qemu \
      libvirt-daemon-driver-network \
      libvirt-daemon-driver-storage-core \
      libvirt-daemon-driver-nodedev \
      libvirt-daemon-driver-secret \
      libvirt-daemon-driver-nwfilter \
      libvirt-daemon-driver-interface \
      libvirt-daemon-lock \
      libvirt-daemon-config-network \
      qemu-kvm \
      edk2-ovmf \
      swtpm-selinux \
      passt-selinux \
      pipewire-jack-audio-connection-kit-libs \
    && dnf5 clean all

# Single-maintainer COPRs: the most fragile dependencies here.
# Replace each with a Fedora package once one exists.
RUN dnf5 -y copr enable scottames/ghostty "fedora-$(rpm -E %fedora)-$(uname -m)" \
    && dnf5 -y copr enable atim/starship \
    && dnf5 -y copr enable magnusrc/lazygit \
    && dnf5 --setopt=install_weak_deps=False install -y ghostty starship lazygit \
    && dnf5 clean all

RUN dnf5 --setopt=install_weak_deps=False install -y brave-origin \
    && dnf5 clean all

# 1Password's setgid helpers need stable GIDs, present before the RPM installs.
# Not system GIDs: the app rejects helpers whose group is below 1000.
RUN cat /tmp/build/1password-groups >> /usr/lib/group \
    && test "$(getent group onepassword | cut -d: -f3)" = 1500 \
    && test "$(getent group onepassword-mcp | cut -d: -f3)" = 1501

RUN dnf5 --setopt=install_weak_deps=False install -y 1password \
    && dnf5 clean all

# IosevkaTerm Nerd Font: pinned release, verified checksum.
RUN set -eu; \
    archive=/tmp/IosevkaTerm.tar.xz; \
    fontdir=/usr/share/fonts/iosevka-term-nerd-font; \
    curl --fail --location --show-error --silent --output "$archive" \
      "https://github.com/ryanoasis/nerd-fonts/releases/download/v${NERD_FONTS_VERSION}/IosevkaTerm.tar.xz"; \
    echo "${NERD_FONTS_SHA256}  ${archive}" | sha256sum --check; \
    mkdir -p "$fontdir"; \
    tar --no-same-owner -xJf "$archive" -C "$fontdir" \
      IosevkaTermNerdFont-Regular.ttf \
      IosevkaTermNerdFont-Bold.ttf \
      IosevkaTermNerdFont-Italic.ttf \
      IosevkaTermNerdFont-BoldItalic.ttf; \
    chmod 0644 "$fontdir"/*.ttf; \
    fc-cache -f "$fontdir"; \
    rm -f "$archive"

# irqbalance (from the base image) spreads interrupts across CPUs, which helps
# servers; Debian, Ubuntu and Pop!_OS leave it out of desktop installs. On this
# laptop it can't move most interrupts (the kernel pins them) and 1.9.5 logs
# each refusal, thousands of lines a boot. intel-lpmd moves interrupts to the
# low-power cores itself when irqbalance isn't running.
# bluez 5.88's bluetooth.service asks for /etc/bluetooth 0755 (upstream fixed a
# needless 0555), but Fedora's package still creates it 0555, so systemd warns
# at every start. The check fails once Fedora ships 0755: then drop the chmod.
RUN dnf5 remove -y irqbalance \
    && dnf5 clean all \
    && if rpm -q irqbalance; then exit 1; fi \
    && grep -qx 'ConfigurationDirectoryMode=0755' /usr/lib/systemd/system/bluetooth.service \
    && test "$(stat -c %a /etc/bluetooth)" = 555 \
    && chmod 0755 /etc/bluetooth

# Server and enterprise parts of the base image this laptop doesn't use; their
# services started or were checked at every boot. SSSD: domain logins (Active
# Directory, FreeIPA, LDAP); authselect's local profile and nsswitch don't use
# it. NFS client tools, gssproxy (Kerberos for NFS) and the NFS ID-mapping
# library (nothing else requires it). LVM: the installer guide uses automatic
# partitioning (Btrfs on LUKS), never LVM.
# mdadm stays: udisks2 requires it (through libblockdev-mdraid).
# The build fails if a package is missing beforehand (Fedora renamed or dropped
# it: update the list), if dnf removes anything else (a new dependent package:
# review it), or if a package remains. ModemManager and the mobile broadband
# plugin must stay out too (see the hardware step).
RUN set -eu; \
    pkgs="sssd-common sssd-client sssd-ad sssd-common-pac sssd-ipa sssd-krb5 \
          sssd-krb5-common sssd-ldap sssd-nfs-idmap libsss_certmap libsss_idmap \
          libsss_nss_idmap libsss_sudo \
          nfs-utils nfs-common-utils nfs-client-utils nfsv3-client-utils \
          nfsv4-client-utils gssproxy libnfsidmap \
          lvm2 lvm2-libs device-mapper-event device-mapper-event-libs"; \
    rpm -q $pkgs; \
    before=$(rpm -qa | wc -l); \
    dnf5 remove -y $pkgs; \
    dnf5 clean all; \
    removed=$((before - $(rpm -qa | wc -l))); \
    test "$removed" = "$(echo $pkgs | wc -w)" \
      || { echo "removed $removed packages, expected $(echo $pkgs | wc -w)"; exit 1; }; \
    for p in $pkgs ModemManager NetworkManager-wwan NetworkManager-bluetooth; do \
      if rpm -q "$p"; then exit 1; fi; \
    done

# auditd collects the kernel's audit records (logins, sudo, service events,
# SELinux denials) in /var/log/audit/audit.log, rotated at 5 x 8 MB. Without a
# collector the kernel also prints every record to the kernel log, about 120
# lines a boot, and warns "kauditd_printk_skb: N callbacks suppressed";
# journald keeps its own copy either way. Fedora's defaults, as on Workstation:
# no per-process syscall auditing (-a task,never). The build fails if those
# default rules change or the package stops creating /var/log/audit through
# tmpfiles (auditd exits without it).
RUN dnf5 --setopt=install_weak_deps=False install -y audit \
    && dnf5 clean all \
    && grep -qx -- '-a task,never' /etc/audit/rules.d/audit.rules \
    && grep -q '^d /var/log/audit ' /usr/lib/tmpfiles.d/audit.conf

# System configuration. Also restores 1password.repo, which its RPM rewrites.
COPY files/ /
COPY cosign.pub /etc/pki/containers/fedora-bootc-niri-noctalia.pub

RUN test "$(stat -c '%g:%a' /opt/1Password/1Password-BrowserSupport)" = 1500:2755 \
    && test "$(stat -c '%g:%a' /opt/1Password/1password-mcp)" = 1501:2755 \
    && grep -qx 'gpgcheck=1' /etc/yum.repos.d/1password.repo \
    && grep -qx 'repo_gpgcheck=1' /etc/yum.repos.d/1password.repo \
    && /tmp/build/check-repo-gpgcheck.sh \
    && yq -e '.default[0].type == "reject"' /etc/containers/policy.json > /dev/null

# Rebuild the initramfs for one fix: build/patch-dracut-crypt.sh removes a
# dracut bug (a failing duplicate disk unlock job). Otherwise it stays Fedora's
# base initramfs: no Plymouth and no graphics drivers, so the firmware's display
# shows the disk passphrase prompt and nothing takes it over while you type.
# /root links to /var/roothome, which only exists on a booted system: create it
# for the run. No syslog in a build container: a temporary drop-in turns it off
# (dracut has no command-line option for it).
# The build fails on any dracut error, if the dracut modules differ from the
# base initramfs's (minus lvm and nfs, whose packages are removed above), if
# Plymouth or a graphics driver got in, or if the fix is missing. The base's
# 30-bootc-standard.conf adds lvm, so files/ omits it (40-omit-lvm.conf); the
# build fails once the base stops adding lvm: then delete that file.
# 40-install-nsswitch.conf adds /etc/nsswitch.conf (dracut's nfs module used to
# bring it); the build fails unless its target is in the initramfs and looks
# up groups with altfiles.
RUN set -eu; \
    if rpm -q plymouth; then exit 1; fi; \
    /tmp/build/patch-dracut-crypt.sh; \
    kver=$(ls /usr/lib/modules); \
    test "$(echo "$kver" | wc -w)" = 1; \
    img="/usr/lib/modules/$kver/initramfs.img"; \
    lsinitrd -f usr/lib/dracut/modules.txt "$img" | sort > /tmp/modules.base; \
    test -s /tmp/modules.base; \
    test "$(grep -cxE 'lvm|nfs' /tmp/modules.base)" = 2; \
    grep -qF ' lvm ' /usr/lib/dracut/dracut.conf.d/30-bootc-standard.conf; \
    grep -qxF 'omit_dracutmodules+=" lvm "' /usr/lib/dracut/dracut.conf.d/40-omit-lvm.conf; \
    grep -vxE 'lvm|nfs' /tmp/modules.base > /tmp/modules.expected; \
    size_base=$(du -h "$img" | cut -f1); \
    mkdir /var/roothome; \
    mkdir -p /etc/dracut.conf.d; \
    echo 'sysloglvl=0' > /etc/dracut.conf.d/99-build-no-syslog.conf; \
    DRACUT_NO_XATTR=1 dracut --force --kver "$kver" "$img" > /tmp/dracut.log 2>&1 \
      || { cat /tmp/dracut.log; exit 1; }; \
    rm /etc/dracut.conf.d/99-build-no-syslog.conf; \
    rmdir --ignore-fail-on-non-empty /etc/dracut.conf.d; \
    rmdir /var/roothome; \
    if grep -E 'dracut\[E\]|ERROR' /tmp/dracut.log; then exit 1; fi; \
    lsinitrd -f usr/lib/dracut/modules.txt "$img" | sort > /tmp/modules.new; \
    lsinitrd "$img" > /tmp/initramfs.lst; \
    if ! cmp -s /tmp/modules.expected /tmp/modules.new; then \
      echo "dracut modules differ from the base initramfs (minus lvm, nfs):"; \
      diff /tmp/modules.expected /tmp/modules.new || true; exit 1; \
    fi; \
    if grep -iE 'plymouth|/kernel/drivers/gpu/' /tmp/initramfs.lst; then exit 1; fi; \
    grep -qE ' etc/nsswitch\.conf( |$)' /tmp/initramfs.lst; \
    lsinitrd -f "$(realpath --relative-to=/ /etc/nsswitch.conf)" "$img" | grep -qE '^group:.* altfiles'; \
    crypt=$(grep -o '[^ ]*/hooks/[^ ]*parse-crypt\.sh' /tmp/initramfs.lst | head -1); \
    test -n "$crypt"; \
    if lsinitrd -f "$crypt" "$img" | grep -F 'str_replace "$luksname"'; then exit 1; fi; \
    echo "initramfs: $size_base -> $(du -h "$img" | cut -f1), dracut modules: $(wc -l < /tmp/modules.new)"; \
    rm /tmp/initramfs.lst /tmp/dracut.log /tmp/modules.base /tmp/modules.expected /tmp/modules.new

# niri-session still calls import-environment without names; systemd 262 only
# warns. Recheck if the session loses its environment after a systemd update.
RUN niri validate --config /etc/niri/config.kdl

# Explicit, so the image doesn't depend on Fedora's presets.
RUN systemctl enable \
      greetd.service \
      tuned.service \
      tuned-ppd.service \
      bluetooth.service \
      thermald.service \
      intel_lpmd.service \
      auditd.service \
      firewalld.service \
      flatpak-system-update.timer \
      virtqemud.socket \
      virtnetworkd.socket \
      virtstoraged.socket \
      virtnodedevd.socket \
      virtsecretd.socket

# Every user gets OpenSSH's agent; SSH_AUTH_SOCK comes from environment.d.
RUN systemctl --global enable ssh-agent.socket

# Laptop: no inbound SSH. Start sshd manually when needed.
RUN systemctl disable sshd.service \
    && firewall-offline-cmd --remove-service=ssh \
    && echo "Firewall zone $(firewall-offline-cmd --get-default-zone) allows: $(firewall-offline-cmd --list-services)"

# mdadm's weekly RAID check and its monitor: no RAID on these laptops.
# Anaconda installs don't run systemd's first-boot presets, so these stay off.
# systemd-homed stays on though unused: accounts-daemon and dbus-broker log a
# warning at every boot when it's disabled or masked; running idle, it's silent.
RUN set -eu; \
    units="raid-check.timer mdmonitor.service"; \
    systemctl disable $units; \
    for u in $units; do \
      test "$(systemctl is-enabled "$u" || true)" = disabled; \
    done

# Flathub is the only Flatpak remote: flatpak adds it from remotes.d the first
# time it runs, offline. Fedora's unit would add its registry on first boot.
RUN systemctl disable flatpak-add-fedora-repos.service \
    && grep -qx 'Url=https://dl.flathub.org/repo/' /usr/share/flatpak/remotes.d/flathub.flatpakrepo

# The base image's tmpfiles config (rpm-ostree-0-integration-opt-usrlocal.conf)
# lists /usr/local/sbin, which the image lacks; on the read-only /usr it would
# fail at every boot, so ship the empty directory.
RUN mkdir -p /usr/local/sbin

# Remove build helpers, caches, and repo metadata; keep service state in /var/lib.
# A random seed must never ship: every install would start from the same one.
# /run and /tmp are runtime-only: tmpfiles recreates their contents at boot.
# Podman mounts .containerenv, secrets and run/systemd/resolve during builds.
# authselect's checksum comes from nss-mdns's install script; the base image
# has none, and authselect works without it.
RUN find /run /tmp -mindepth 1 -maxdepth 1 \
      ! -name .containerenv ! -name secrets ! -name systemd -exec rm -rf {} + \
    && find /run/systemd -mindepth 1 -maxdepth 1 ! -name resolve -exec rm -rf {} + \
    && rm -rf \
      /var/cache/ldconfig \
      /var/cache/libX11 \
      /var/cache/libdnf5 \
      /var/cache/swcatalog \
      /var/lib/authselect \
      /var/lib/dnf/repos \
    && rm -f /var/log/dnf5.log* \
          /var/lib/systemd/random-seed \
          /var/lib/systemd/catalog/database

RUN bootc container lint --fatal-warnings
