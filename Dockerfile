# Use CUDA-enabled Ubuntu 22.04 base image for Nvidia GPU support
FROM nvidia/cuda:11.7.1-cudnn8-devel-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHONNOUSERSITE=true

# ── System dependencies (from README) ────────────────────────────────────────
RUN apt-get update && apt-get install -y \
    apt-utils build-essential software-properties-common wget unzip curl git cmake \
    libopencv-dev libboost-all-dev libusb-1.0-0-dev libprotobuf-dev protobuf-compiler \
    libhdf5-dev hdf5-tools libglew-dev libglfw3-dev libcanberra-gtk-module ffmpeg \
    libgtest-dev libgmock-dev \
    python3.10-venv python3.10-dev \
    && rm -rf /var/lib/apt/lists/*

# ── Clone OpenEB ──────────────────────────────────────────────────────────────
WORKDIR /opt
RUN git clone https://github.com/prophesee-ai/openeb.git --branch 5.2.0

# ── Build & install pybind11 2.11.0 (required, no prebuilt package) ───────────
RUN wget https://github.com/pybind/pybind11/archive/v2.11.0.zip \
    && unzip v2.11.0.zip \
    && cd pybind11-2.11.0 \
    && mkdir build && cd build \
    && cmake .. -DPYBIND11_TEST=OFF \
    && cmake --build . \
    && cmake --build . --target install \
    && cd /opt && rm -rf pybind11-2.11.0 v2.11.0.zip

# ── Python virtual environment with CUDA-enabled PyTorch ─────────────────────
RUN python3 -m venv /tmp/prophesee/py3venv --system-site-packages \
    && /tmp/prophesee/py3venv/bin/python -m pip install pip --upgrade \
    && /tmp/prophesee/py3venv/bin/python -m pip install \
        -r /opt/openeb/utils/python/requirements_openeb.txt \
        -r /opt/openeb/utils/python/requirements_pytorch_cuda.txt

# ── Compile OpenEB ────────────────────────────────────────────────────────────
WORKDIR /opt/openeb
RUN mkdir build && cd build \
    && cmake .. \
        -DBUILD_TESTING=OFF \
        -DPython3_EXECUTABLE=/tmp/prophesee/py3venv/bin/python \
    && cmake --build . --config Release -- -j"$(nproc)"

# ── Install into system paths ─────────────────────────────────────────────────
RUN cd /opt/openeb/build && cmake --build . --target install

# ── Environment variables ─────────────────────────────────────────────────────
ENV LD_LIBRARY_PATH="${LD_LIBRARY_PATH}:/usr/local/lib"
ENV HDF5_PLUGIN_PATH="${HDF5_PLUGIN_PATH}:/usr/local/hdf5/lib/plugin"
ENV PATH="/tmp/prophesee/py3venv/bin:${PATH}"

WORKDIR /opt/openeb
CMD ["/bin/bash"]
