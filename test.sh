#!/bin/sh
# Runs the tests in a container:  ./test.sh   (set DOCKER_CONTEXT to use another machine)
set -eu
cd "$(dirname "$0")"
image=node:22-bookworm-slim@sha256:c88745c2d38bc82ba20d2bdfdb18423b1d2b8968dbcfc6dbae140044ed14b31e
# no settings.json in the repository: the defaults are in the program, and a file here could replace saved settings
root=
[ ! -f settings.json ] || root=settings.json
tar -c bin test $root plugins maintainer.json page/package.json page/plugin.config.js page/vite.config.js page/src page/test |
	docker run --rm -i --memory=1500m --memory-swap=1500m "$image" sh -euc '
		mkdir /w; cd /w; tar x
		apt-get update -qq >&2
		apt-get install -qq -y --no-install-recommends jq cron shellcheck >&2
		shellcheck -S warning bin/mos-userscripts test/convert.sh
		for f in maintainer.json plugins/*.json; do jq -e . "$f" >/dev/null; done
		bash test/convert.sh
		node --test test/release.test.js page/test/*.test.js'
