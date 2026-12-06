#!/usr/bin/env bash
set -euo pipefail

pool=site/pool/main/l/lego
mkdir -p "$pool"
tags=$(gh api --paginate "repos/${GH_REPO:?}/releases" --jq '.[] | select(.draft == false and .prerelease == false) | .tag_name' |
  grep -Ex 'deb-5\.[0-9]+\.[0-9]+-[1-9][0-9]*' | sort -Vr | sed -n '1,3p')
while IFS= read -r tag; do
  version=${tag#deb-}
  for arch in amd64 arm64; do
    file="lego_${version}_${arch}.deb"
    gh release download "$tag" --pattern "$file" --dir "$pool"
    test "$(dpkg-deb -f "$pool/$file" Package)" = lego
    test "$(dpkg-deb -f "$pool/$file" Version)" = "$version"
    test "$(dpkg-deb -f "$pool/$file" Architecture)" = "$arch"
  done
done <<< "$tags"

cd site
dist=dists/trixie
for arch in amd64 arm64; do
  index="$dist/main/binary-$arch/Packages"
  mkdir -p "$(dirname "$index")"
  dpkg-scanpackages --multiversion --arch "$arch" pool /dev/null > "$index"
  test -s "$index"
  gzip -nc "$index" > "$index.gz"
done
release=$(mktemp)
trap 'rm -f "$release"' EXIT
apt-ftparchive -o APT::FTPArchive::Release::Origin=lego-deb \
  -o APT::FTPArchive::Release::Label=lego-deb \
  -o APT::FTPArchive::Release::Suite=trixie \
  -o APT::FTPArchive::Release::Codename=trixie \
  -o 'APT::FTPArchive::Release::Architectures=amd64 arm64' \
  -o APT::FTPArchive::Release::Components=main release "$dist" > "$release"
install -m 0644 "$release" "$dist/Release"
