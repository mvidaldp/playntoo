# Copyright 2026 playntoo contributors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )

inherit cmake cuda python-single-r1

MY_PV="${PV/_p/-poly.}"
MY_P="PolyStrata-${MY_PV}"

DESCRIPTION="GPU-accelerated local LLM inference engine with hybrid expert offloading"
HOMEPAGE="https://github.com/simplexai-labs/PolyStrata"
SRC_URI="
	https://github.com/simplexai-labs/PolyStrata/archive/refs/tags/v${MY_PV}.tar.gz
		-> ${MY_P}.gh.tar.gz
"

S="${WORKDIR}/${MY_P}"

LICENSE="MIT Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"
IUSE="vision"

REQUIRED_USE="${PYTHON_REQUIRED_USE}"

# Upstream's complete test suite includes GPU-dependent tests.
RESTRICT="test"

# vision: strata-vision links cuBLAS from the CUDA toolkit; stb is vendored.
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
		dev-python/requests[${PYTHON_USEDEP}]
		dev-python/pillow[${PYTHON_USEDEP}]
		dev-python/psutil[${PYTHON_USEDEP}]
		dev-python/certifi[${PYTHON_USEDEP}]
		dev-python/truststore[${PYTHON_USEDEP}]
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

CMAKE_USE_DIR="${S}/engine"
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

	# Shared by the engine and the vision encoder.
	local cuda_args=(
		-DCMAKE_C_COMPILER="${CC}"
		-DCMAKE_CXX_COMPILER="${CXX}"
		-DCMAKE_CUDA_COMPILER="${nvcc}"
		-DCMAKE_CUDA_HOST_COMPILER="${CXX}"
		-DCMAKE_CUDA_ARCHITECTURES=120
		-DCMAKE_CUDA_RUNTIME_LIBRARY=Shared
		-DSTRATA_PORTABLE=OFF
	)

	local mycmakeargs=(
		"${cuda_args[@]}"

		-DSTRATA_ENABLE_CUDA=ON
		-DSTRATA_ENABLE_HIP=OFF
		-DSTRATA_ENABLE_SYCL=OFF

		-DSTRATA_BUILD_POLY=ON
		-DSTRATA_BUILD_TESTS=OFF
		-DSTRATA_BUILD_SPLIT=OFF
		-DSTRATA_BUILD_HY4=OFF

		-DSTRATA_NATIVE_EXPERTS=ON
		-DSTRATA_OWN_CPU_QUANT=ON
		-DSTRATA_POLY_MMQ=OFF
	)

	cmake_src_configure

	if use vision; then
		# strata-vision is a separate CMake project (terminal/tools/vision).
		# Upstream defaults it to a portable build and to CUDA "native",
		# which needs a GPU inside the sandbox, so both are set explicitly.
		mycmakeargs=(
			"${cuda_args[@]}"
			-DSTRATA_VISION_CUDA=ON
			-DSTRATA_VISION_HIP=OFF
			-DSTRATA_VISION_SYCL=OFF
			-DSTRATA_VISION_METAL=OFF
			-DSTRATA_VISION_ORACLES=OFF
		)
		CMAKE_USE_DIR="${S}/terminal/tools/vision" \
		BUILD_DIR="${WORKDIR}/vision_build" \
			cmake_src_configure
	fi
}

src_compile() {
	cmake_src_compile strata-poly

	if use vision; then
		BUILD_DIR="${WORKDIR}/vision_build" cmake_build strata-vision
	fi
}

src_install() {
	dobin "${BUILD_DIR}/strata-poly"

	if use vision; then
		dobin "${WORKDIR}/vision_build/bin/strata-vision"
	fi

	# Preserve the upstream Python runtime layout.
	# Do not execute setup.py or setup.sh.
	insinto /usr/share/polystrata
	doins -r "${S}/terminal"

	# Expose the API server using Portage's selected Python interpreter.
	cat > "${T}/polystrata-serve" <<-WRAPPER || die
	#!/bin/sh
	export PYTHONPATH="/usr/share/polystrata/terminal"
	export PYTHONDONTWRITEBYTECODE=1
	exec "${PYTHON}" -P -m serve.server "\$@"
	WRAPPER

	dobin "${T}/polystrata-serve"

	dodoc "${S}/README.md" "${S}/LICENSE"

	docinto upstream
	dodoc -r "${S}/docs"
}

pkg_postinst() {
	elog "PolyStrata's native engine is installed as:"
	elog "    /usr/bin/strata-poly"
	elog
	elog "Start the OpenAI-compatible server using:"
	elog "    polystrata-serve --engine strata --config /path/to/config.json"
	elog
	elog "Model weights, tokenizer packs and runtime configuration"
	elog "must be prepared separately in a user-writable directory."
	elog
	elog "This package targets NVIDIA Blackwell (sm_120)."
	if use vision; then
		elog
		elog "The vision encoder is installed as /usr/bin/strata-vision."
		elog "Enable it per model with a \"vision\" entry in the config, e.g.:"
		elog "    \"vision\": {\"exe\": \"/usr/bin/strata-vision\", \"mmproj\": \"/path/to/mmproj.gguf\"}"
	else
		elog "The separate vision encoder is not built (USE=vision)."
	fi
	elog "No service has been enabled or started."
}
