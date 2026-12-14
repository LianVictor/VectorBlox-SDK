#!/bin/bash
# Colab (system Python 3.12) setup for the installed SDK (build/install/sdk).
# Counterpart of setup_vars.sh for Colab: no venv, packages go into the interpreter on PATH.
# Covers the core toolchain (vnnx_compile, vnnx_infer, tflite_* tools). The tutorial-conversion
# stack (onnx2tf, openvino, torch, ultralytics, tflite_support) has no cp312 builds for the
# pinned versions; use setup_vars.sh with Python 3.10 for those tutorials.
#
# Usage (notebook cell):  !bash /content/VectorBlox-SDK/sdk/build/install/sdk/setup_colab.sh
# Then set the environment variables in the kernel (printed at the end).

SCRIPTDIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
set -e

if [ ! -f "$SCRIPTDIR/lib/libvbx_cnn_sim.so" ] || [ ! -f "$SCRIPTDIR/python/vbx/setup.py" ]; then
    echo "Error: $SCRIPTDIR is not an installed SDK (missing lib/libvbx_cnn_sim.so or python/vbx)." >&2
    echo "Run this from build/install/sdk, or use sdk/setup_colab.sh to build from source." >&2
    exit 1
fi

PYBIN=$(command -v python)
PY_VER=$("$PYBIN" -c 'import sys; print("%d.%d" % sys.version_info[:2])')
if [ "$PY_VER" != "3.12" ]; then
    echo "Expected Python 3.12, found $PY_VER. Use setup_vars.sh for Python 3.10." >&2
    exit 1
fi

if ! command -v uv >/dev/null 2>&1; then
    "$PYBIN" -m pip install -q uv
fi

# --break-system-packages only matters on externally-managed Pythons; Colab's is not.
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

# The installed python/vbx/setup.py pins onnx/onnxruntime/opencv to versions without cp312 wheels,
# so install it editable with --no-deps (same as setup_vars.sh does with -e, minus the deps).
$UV_INSTALL --no-deps -e "$SCRIPTDIR/python/vbx"

# ultralytics: Colab preinstalls torch/torchvision, so install ultralytics without its torch pins.
# 8.4.x accepts NumPy 2.x (8.3.72 caps numpy<=2.1.1). Add the runtime deps it needs beyond the base set.
$UV_INSTALL --no-deps "ultralytics==8.4.239" ultralytics-thop py-cpuinfo ultralytics-platform
$UV_INSTALL polars nvidia-ml-py httpx2

# flatc is used by vnnx_compile for schema conversion.
if ! command -v flatc >/dev/null 2>&1; then
    wget -q --no-check-certificate https://github.com/PINTO0309/onnx2tf/releases/download/1.16.31/flatc.tar.gz -O /tmp/flatc.tar.gz
    tar -zxf /tmp/flatc.tar.gz -C /tmp
    sudo mv /tmp/flatc /usr/local/bin/flatc
    sudo chmod +x /usr/local/bin/flatc
fi

export VBX_SDK=$SCRIPTDIR
export NX_SDK=$SCRIPTDIR/snp_compiler/
export TF_CPP_MIN_LOG_LEVEL=3

echo ""
echo "export VBX_SDK=$VBX_SDK"
echo "export NX_SDK=$NX_SDK"
echo ""
echo "Core toolchain ready (system Python $PY_VER). A shell script cannot set variables in the notebook kernel."
echo "Run this in a Python cell (the paths are already expanded; do not paste \$VBX_SDK literally):"
echo "  import os; os.environ['VBX_SDK']='$VBX_SDK'; os.environ['NX_SDK']='$NX_SDK'; os.environ['TF_CPP_MIN_LOG_LEVEL']='3'"
