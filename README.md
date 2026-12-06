# acme-lego

Debian 13 (trixie) packages for the [lego ACME client](https://go-acme.github.io/lego/) on amd64 and arm64, with support for Cloudflare DNS challenges.

[APT installation guide](https://yuuki-deb.x86.men/acme-lego/) · [Download .deb packages](https://github.com/yuuki-deb/acme-lego/releases)

The package enables `lego-renew.timer` on installation. Each host checks `/etc/lego/lego.yml` once a day at a fixed, randomly selected time between 03:00 and 06:00 local time when the file exists. Run `systemctl list-timers lego-renew.timer` to see the next check.
