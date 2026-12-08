# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit git-r3 linux-mod-r1

DESCRIPTION="Linux kernel driver for reading RAPL energy registers on AMD Zen CPUs"
HOMEPAGE="https://github.com/BoukeHaarsma23/zenergy"
EGIT_REPO_URI="https://github.com/BoukeHaarsma23/zenergy.git"

LICENSE="GPL-2"
SLOT="0"

MODULES_KERNEL_MIN=5.10
CONFIG_CHECK="HWMON PCI AMD_NB"

src_compile() {
	local modlist=( ${PN}=kernel/drivers/hwmon:${S} )
	local modargs=(
		NIH_SOURCE="${KV_OUT_DIR}"
		KDIR="${KV_OUT_DIR}"
	)
	linux-mod-r1_src_compile
}
