#!/bin/sh
# Builds the plugin's .deb in one container; the same commit gives the same bytes.
#   ./build.sh            (set DOCKER_CONTEXT to build on another machine)
# Writes dist/userscripts-VERSION-1+mos-plugin_all.deb and its .md5.
set -eu
cd "$(dirname "$0")"
node=node:22-bookworm-slim@sha256:c88745c2d38bc82ba20d2bdfdb18423b1d2b8968dbcfc6dbae140044ed14b31e
# MOS reinstalls a plugin at boot only from a folder named by three numbers, and that
# name is the release tag: tag the release exactly as the version here.
version=$(sed -n "s/^ *version: '\([0-9]*\.[0-9]*\.[0-9]*\)',$/\1/p" page/plugin.config.js)
[ -n "$version" ] || { echo "page/plugin.config.js needs a version N.N.N" >&2; exit 1; }
epoch=${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct)}
deb=userscripts-$version-1+mos-plugin_all.deb
mkdir -p dist
tar -c LICENSE bin plugins/userscripts.json page/package.json page/package-lock.json page/plugin.config.js page/vite.config.js page/index.html page/src --transform='s,^images/userscripts\.png$,page/public/icon.png,' images/userscripts.png |
	docker run --rm -i --memory=1500m --memory-swap=1500m -e V="$version" -e E="$epoch" -e D="$deb" "$node" sh -euc '
		mkdir /w; cd /w; tar x
		(cd page && npm ci --no-audit --no-fund >&2 && npm run build >&2)
		mkdir -p root/DEBIAN root/usr/bin/plugins root/usr/share/doc/mos-userscripts root/var/www/mos-plugins
		cp bin/mos-userscripts root/usr/bin/plugins/
		cp LICENSE root/usr/share/doc/mos-userscripts/copyright
		cp -R page/dist/userscripts root/var/www/mos-plugins/
		printf "%s\n" "Package: mos-userscripts-plugin" "Version: $V-1+mos-plugin" "Architecture: all" \
			"Maintainer: luuvasara <dev@localhost>" \
			"Description: Turns Unraid User Scripts into MOS cron jobs" >root/DEBIAN/control
		find root -type d -exec chmod 755 {} +
		find root -type f -exec chmod 644 {} +
		chmod 755 root/usr/bin/plugins/mos-userscripts
		find root -exec touch -h -d "@$E" {} +
		SOURCE_DATE_EPOCH=$E DPKG_DEB_THREADS_MAX=1 dpkg-deb --root-owner-group -Zxz --build root "$D" >&2
		cat "$D"
	' >"dist/$deb"
(cd dist && md5sum "$deb" | awk '{print $1}' >"$deb.md5" && sha256sum "$deb" && ls -l "$deb")
