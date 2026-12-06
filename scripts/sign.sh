#!/usr/bin/env bash
set -euo pipefail
umask 077
GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'gpgconf --kill gpg-agent || true; rm -rf -- "$GNUPGHOME"' EXIT

primary=${APT_PRIMARY_FINGERPRINT:?}
[[ $primary =~ ^[A-F0-9]{40}$ ]]
printf '%s\n' "${APT_SIGNING_KEY:?}" | gpg --batch --import
actual=$(gpg --batch --with-colons --list-keys | awk -F: '$1=="pub"{p=1} p && $1=="fpr"{print $10; p=0}')
[[ "$actual" == "$primary" ]]

dist=site/dists/trixie
sign=(gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 --local-user "$primary" --digest-algo SHA256)
"${sign[@]}" --output "$dist/InRelease" --clearsign "$dist/Release" <<< "${APT_SIGNING_PASSPHRASE:-}"
"${sign[@]}" --output "$dist/Release.gpg" --armor --detach-sign "$dist/Release" <<< "${APT_SIGNING_PASSPHRASE:-}"
gpg --batch --export-options export-minimal --armor --export "$primary" > site/archive-key.asc
gpg --batch --export-options export-minimal --export "$primary" > "$GNUPGHOME/archive.gpg"
gpgv --keyring "$GNUPGHOME/archive.gpg" --output "$GNUPGHOME/checked" "$dist/InRelease"
cmp "$GNUPGHOME/checked" "$dist/Release"
gpgv --keyring "$GNUPGHOME/archive.gpg" "$dist/Release.gpg" "$dist/Release"
chmod 0644 site/archive-key.asc "$dist/InRelease" "$dist/Release.gpg"
