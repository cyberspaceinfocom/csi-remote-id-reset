Name:           csi-postclone-toolkit
Version:        1.0.0
Release:        1%{?dist}
Summary:        CSI Post-Clone & Master Golden Image Toolkit for Linux
License:        MIT
URL:            https://github.com/cyberspaceinfocom/csi-remote-id-reset
BuildArch:      noarch
Requires:       bash, newt, systemd

%description
Interactive Terminal setup tool by Cyber Space Infocom to resolve duplicate
client IDs on cloned Linux PCs (AnyDesk, RustDesk, TeamViewer, SSH host keys,
Tailscale/ZeroTier, Hostname, and /etc/machine-id) or generalize a Master
Golden Image prior to disk cloning.

%install
mkdir -p %{buildroot}%{_bindir}
mkdir -p %{buildroot}%{_datadir}/applications
mkdir -p %{buildroot}%{_datadir}/icons/hicolor/scalable/apps
install -m 0755 %{_sourcedir}/csi-postclone-linux.sh %{buildroot}%{_bindir}/csi-postclone
install -m 0644 %{_sourcedir}/csi-postclone.desktop %{buildroot}%{_datadir}/applications/csi-postclone.desktop
install -m 0644 %{_sourcedir}/csi-postclone.svg %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/csi-postclone.svg

%files
%{_bindir}/csi-postclone
%{_datadir}/applications/csi-postclone.desktop
%{_datadir}/icons/hicolor/scalable/apps/csi-postclone.svg

%changelog
* Fri Jan 02 2027 Cyber Space Infocom - 1.0.0-1
- Initial RPM release of CSI Post-Clone & Master Golden Image Toolkit
