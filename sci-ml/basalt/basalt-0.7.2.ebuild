# Copyright 2026 playntoo contributors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )

inherit cmake cuda python-single-r1

DESCRIPTION="Local LLM inference engine optimized for NVIDIA Blackwell GPUs"
HOMEPAGE="
	https://basalt.jgulfo.com/
	https://github.com/jesdga95/basalt
"
# Upstream v0.7.2
MY_COMMIT="c696074aa19b348df8efcdf2ce5da31f3a61293e"
SRC_URI="
	https://github.com/jesdga95/basalt/archive/${MY_COMMIT}.tar.gz
		-> ${P}.gh.tar.gz
"
S="${WORKDIR}/${PN}-${MY_COMMIT}"

LICENSE="MIT Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"

REQUIRED_USE="${PYTHON_REQUIRED_USE}"

# GPU and model-dependent test suite requires separate validation.
RESTRICT="test"

DEPEND="
	>=dev-util/nvidia-cuda-toolkit-13.0:=
"

RDEPEND="
	${DEPEND}
	${PYTHON_DEPS}
	>=x11-drivers/nvidia-drivers-580.95.05
	$(python_gen_cond_dep '
		dev-python/numpy[${PYTHON_USEDEP}]
		dev-python/jinja2[${PYTHON_USEDEP}]
		dev-python/markupsafe[${PYTHON_USEDEP}]
		dev-python/regex[${PYTHON_USEDEP}]
		dev-python/pyyaml[${PYTHON_USEDEP}]
		dev-python/tqdm[${PYTHON_USEDEP}]
		dev-python/pillow[${PYTHON_USEDEP}]
		dev-python/pypdf[${PYTHON_USEDEP}]
		dev-python/psutil[${PYTHON_USEDEP}]
	')
	app-misc/ca-certificates
"

BDEPEND="
	>=dev-build/cmake-3.24
	dev-build/ninja
	dev-vcs/git
	>=sys-devel/gcc-13
	${PYTHON_DEPS}
"

CMAKE_BUILD_TYPE=Release

src_prepare() {
	cmake_src_prepare
}

src_configure() {
	local gccdir
	gccdir="$(cuda_gccdir)" || die "No CUDA-compatible GCC found"

	local nvcc
	nvcc="$(command -v nvcc)" || die "nvcc not found"

	export CC="${gccdir}/gcc"
	export CXX="${gccdir}/g++"

	local mycmakeargs=(
		-DCMAKE_C_COMPILER="${CC}"
		-DCMAKE_CXX_COMPILER="${CXX}"
		-DCMAKE_CUDA_COMPILER="${nvcc}"
		-DCMAKE_CUDA_HOST_COMPILER="${CXX}"
		-DCMAKE_CUDA_ARCHITECTURES=120

		-DCMAKE_CUDA_RUNTIME_LIBRARY=Shared

		-DBASALT_MODELS=all

		-DBUILD_TESTING=OFF
		-DBASALT_BUILD_BENCH=OFF
		-DWERROR=OFF
		-DPEER_ADA=OFF
	)

	cmake_src_configure
}

src_compile() {
	cmake_src_compile
}

src_install() {
	# Basalt discovers its runtime root relative to bin/basalt.
	exeinto /usr/libexec/basalt/bin

	local binary
	for binary in basalt basalt-bench basalt-probe basalt-vision; do
		if [[ -x "${S}/bin/${binary}" ]]; then
			doexe "${S}/bin/${binary}"
		elif [[ -x "${BUILD_DIR}/${binary}" ]]; then
			doexe "${BUILD_DIR}/${binary}"
		else
			die "Expected executable not found: ${binary}"
		fi
	done

	# Preserve the layout used by upstream release archives.
	insinto /usr/libexec/basalt
	doins -r \
		"${S}/serve" \
		"${S}/tools" \
		"${S}/data"

	# Ensure the API server uses the correct Python interpreter.
	cat > "${T}/basalt" <<-WRAPPER || die
	#!/bin/sh
	export PYTHONDONTWRITEBYTECODE=1
	if [ "\$1" = "serve" ]; then
		shift
		exec /usr/libexec/basalt/bin/basalt serve --python "${PYTHON}" "\$@"
	fi
	exec /usr/libexec/basalt/bin/basalt "\$@"
	WRAPPER

	dobin "${T}/basalt"

	dosym ../libexec/basalt/bin/basalt-bench /usr/bin/basalt-bench
	dosym ../libexec/basalt/bin/basalt-probe /usr/bin/basalt-probe
	dosym ../libexec/basalt/bin/basalt-vision /usr/bin/basalt-vision

	dodoc \
		"${S}/README.md" \
		"${S}/LICENSE" \
		"${S}/THIRD_PARTY_LICENSES" \
		"${S}/requirements.txt"

	docinto upstream
	dodoc -r "${S}/docs"
}

pkg_postinst() {
	elog "Basalt is compiled for NVIDIA Blackwell (sm_120)."
	elog
	elog "Available commands:"
	elog "    basalt"
	elog "    basalt-bench"
	elog "    basalt-probe"
	elog "    basalt-vision"
	elog
	elog "Start the API server using:"
	elog "    basalt serve --config /path/to/basalt_config.json"
	elog
	elog "Model packs are not installed by Portage."
	elog "Use absolute paths to model files in runtime configurations."
	elog "No systemd service has been enabled."
}
