# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="Extensible terminal-based AI coding agent"
HOMEPAGE="https://pi.dev/ https://github.com/earendil-works/pi"

SRC_URI="
	amd64? (
		https://github.com/earendil-works/pi/releases/download/v${PV}/pi-linux-x64.tar.gz
			-> ${P}-linux-x64.tar.gz
	)
	arm64? (
		https://github.com/earendil-works/pi/releases/download/v${PV}/pi-linux-arm64.tar.gz
			-> ${P}-linux-arm64.tar.gz
	)
"

S="${WORKDIR}/pi"

LICENSE="MIT"
SLOT="0"
KEYWORDS="-* ~amd64"
RESTRICT="strip"

# Upstream standalone binaries require glibc.
# NonsolvableDepsInDev for musl profiles is expected.
RDEPEND="
	sys-libs/glibc
	sys-apps/ripgrep
	sys-apps/fd
	app-shells/bash
	dev-vcs/git
	app-misc/ca-certificates
"

QA_PREBUILT="opt/pi/*"

pkg_setup() {
	use elibc_glibc || die "${PN} requires a glibc-based profile"
}

src_configure() {
	:
}

src_compile() {
	:
}

src_install() {
	insinto /opt/pi
	doins -r .

	fperms +x /opt/pi/pi

	dosym ../../opt/pi/pi /usr/bin/pi
}

pkg_postinst() {
	elog "Start Pi as your regular user: pi"
	elog "Use /login to authenticate model providers."
	elog "User configuration is stored in ~/.pi/agent/."
	elog "Manage application updates through Portage."
}
