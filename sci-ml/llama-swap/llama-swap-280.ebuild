# Copyright 2026 playntoo contributors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit go-module systemd

DESCRIPTION="On-demand model switching proxy for local inference servers"
HOMEPAGE="https://github.com/mostlygeek/llama-swap https://llama-swap.ai/"
MY_COMMIT="acb9e0b6f174293c83b6739e89b0c2a8e9e1af6d"
SRC_URI="${P}.source.tar.gz ${P}-deps.tar.xz"
S="${WORKDIR}/${PN}-${MY_COMMIT}"

# Review the bundled licenses before committing.
LICENSE="MIT Apache-2.0 BSD BSD-2 ISC MPL-2.0 0BSD OFL-1.1"
SLOT="0"
KEYWORDS="~amd64"
RESTRICT="fetch"

BDEPEND="
	>=dev-lang/go-1.27.3:=
	>=dev-lang/bun-bin-1.4.4
"

pkg_nofetch() {
	einfo "Stage ${P}.source.tar.gz and ${P}-deps.tar.xz in DISTDIR."
	einfo "Generate them from upstream v${PV} (${MY_COMMIT}) using the Phase I recipe."
}

src_unpack() {
	local -x GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
	go-module_src_unpack
}

src_compile() {
	local -x GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off CGO_ENABLED=0
	local -x BUN_INSTALL_CACHE_DIR="${T}/bun-cache"

	# Keep upstream's lockfile and integrity checks; resolve only local tarballs.
	bun - "${WORKDIR}/npm-distfiles" <<-'JS' || die "Preparing Bun lockfile inputs failed"
		import { createHash } from "node:crypto";
		import { readFileSync } from "node:fs";
		import { join } from "node:path";

		const file = "ui/package-lock.json";
		const lock = await Bun.file(file).json();
		const verified = new Set();

		for (const [name, entry] of Object.entries(lock.packages)) {
			if (!name) continue;
			const match = /^sha512-([A-Za-z0-9+/]+={0,2})$/.exec(entry.integrity ?? "");
			if (!match) throw Error(`Missing locked SHA-512: ${name}`);
			const digest = Buffer.from(match[1], "base64");
			if (digest.length !== 64) throw Error(`Invalid SHA-512: ${name}`);

			const local = join(process.argv[2], `${digest.toString("hex")}.tgz`);
			if (!verified.has(local)) {
				const actual = createHash("sha512").update(readFileSync(local)).digest("base64");
				if (actual !== match[1]) throw Error(`Tarball integrity mismatch: ${name}`);
				verified.add(local);
			}
			entry.resolved = `file:${local}`;
		}

		await Bun.write(file, JSON.stringify(lock));
	JS

	pushd ui >/dev/null || die
	bun install --offline --frozen-lockfile --ignore-scripts ||
		die "Offline Bun install failed"
	bun run --bun build || die "UI build failed"
	popd >/dev/null || die
	[[ -s internal/server/ui_dist/index.html ]] || die "No built UI"

	emake src
	ego build -mod=readonly -trimpath -buildvcs=false -tags embed_ui,embed_src \
		-ldflags "-X main.version=v${PV} -X main.commit=${MY_COMMIT:0:7} -X main.date=2026-12-07T04:23:43Z" \
		-o "${PN}" .
}

src_test() {
	local -x GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off CGO_ENABLED=0
	ego test -mod=readonly -short -tags embed_ui,embed_src ./...
}

src_install() {
	dobin "${PN}"
	dodoc README.md LICENSE.md docs/config.example.yaml
	systemd_dounit "${FILESDIR}/${PN}.service"
}
