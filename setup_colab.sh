#!/bin/bash
# Colab / system-Python (3.12) setup for the core VBX toolchain (vnnx_compile, vnnx_infer, tflite_* tools).
# No venv: packages are installed into the interpreter on PATH (`python`) with `uv pip install --python`.
# Not installed here: the tutorial-conversion stack (onnx2tf, openvino, torch, ultralytics, tflite_support),
# which has no cp312 builds for the pinned versions. Use setup_vars.sh (Python 3.10) for those tutorials.
#
# Usage (from a notebook cell):  !bash sdk/setup_colab.sh
# Then set VBX_SDK / NX_SDK in the kernel (see the printed values).

SCRIPTDIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
SDK_INSTALL=$SCRIPTDIR/build/install/sdk
set -e

PYBIN=$(command -v python)
PY_VER=$("$PYBIN" -c 'import sys; print("%d.%d" % sys.version_info[:2])')
if [ "$PY_VER" != "3.12" ]; then
    echo "Expected system Python 3.12, found $PY_VER. The pins below are for 3.12; use setup_vars.sh for 3.10." >&2
    exit 1
fi

if ! command -v uv >/dev/null 2>&1; then
    "$PYBIN" -m pip install -q uv
fi

# Target the notebook's own interpreter. --break-system-packages only matters on externally-managed Pythons.
UV_INSTALL="uv pip install --python $PYBIN --break-system-packages"

# Colab preinstalls TensorFlow (2.19+, numpy 2.x) that conflicts with the pins below.
uv pip uninstall --python "$PYBIN" --break-system-packages -q tensorflow tensorflow-cpu keras tf_keras 2>/dev/null || true

$UV_INSTALL \
    "tensorflow-cpu==2.20.0" \
    "numpy>=2.2" \
    "scipy" \
    "onnx==1.16.1" \
    "onnxruntime>=1.20" \
    "opencv-python==4.10.0.84" \
    tqdm psutil posix-ipc silence_tensorflow natsort XlsxWriter orjson matplotlib

# vbx's setup.py pins onnx/onnxruntime/opencv to versions without cp312 wheels, so install it without deps.
$UV_INSTALL --no-deps -e "$SCRIPTDIR/python/vbx"

# ultralytics: Colab preinstalls torch/torchvision, so install ultralytics without its torch pins.
# 8.4.x accepts NumPy 2.x (8.3.72 caps numpy<=2.1.1). Add the runtime deps it needs beyond the base set.
$UV_INSTALL --no-deps "ultralytics==8.4.239" ultralytics-thop py-cpuinfo ultralytics-platform
$UV_INSTALL polars nvidia-ml-py httpx2

# flatc is used by vnnx_compile (schema conversion). Install the same binary install_dependencies.sh uses.
if ! command -v flatc >/dev/null 2>&1; then
    wget -q --no-check-certificate https://github.com/PINTO0309/onnx2tf/releases/download/1.16.31/flatc.tar.gz -O /tmp/flatc.tar.gz
    tar -zxf /tmp/flatc.tar.gz -C /tmp
    sudo mv /tmp/flatc /usr/local/bin/flatc
    sudo chmod +x /usr/local/bin/flatc
fi

# The simulator library is built, not shipped: vbx.sim loads $VBX_SDK/lib/libvbx_cnn_sim.so.
if [ ! -f "$SDK_INSTALL/lib/libvbx_cnn_sim.so" ]; then
    "$PYBIN" -m pip install -q cmake ninja
    cmake -S "$SCRIPTDIR" -B "$SCRIPTDIR/build" -GNinja -DCMAKE_BUILD_TYPE=Release
    cmake --build "$SCRIPTDIR/build" --target install
fi

export VBX_SDK=$SDK_INSTALL
export NX_SDK=$SDK_INSTALL/snp_compiler/
export TF_CPP_MIN_LOG_LEVEL=3

echo ""
echo "export VBX_SDK=$VBX_SDK"
echo "export NX_SDK=$NX_SDK"
echo "Core toolchain ready (system Python $PY_VER). In a notebook, set os.environ for VBX_SDK, NX_SDK, TF_CPP_MIN_LOG_LEVEL."
