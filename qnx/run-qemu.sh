#!/bin/sh
# Build and boot the QNX 8.0 QEMU x86_64 target used to validate this port.
#
# Prerequisites (host): QNX SDP 8.0 with environment loaded
# (source <sdp>/qnxsdp-env.sh), qemu-system-x86_64, an SSH keypair at
# ~/.ssh/id_ed25519(.pub).
#
# Usage:  sh qnx/run-qemu.sh [image-dir]     (default: ./qnx-image)
#
# The VM boots with user-mode networking (guest 10.0.2.15, host port
# 2222 forwarded to guest SSH) and a serial console on stdio.
#
# IMPORTANT — two environment quirks found while validating (see
# PORTING-NOTES.md, "Development environment notes"):
#   1. Use -cpu max. Older CPU models (qemu64, Westmere) did not boot
#      the QNX 8.0 image in our testing.
#   2. The stock image's sshd segfaults under TCG emulation because its
#      OpenSSL uses hardware crypto paths. At the guest console run:
#          export OPENSSL_ia32cap=0
#          /system/bin/sshd -f /system/etc/ssh/sshd_config
#      then connect from the host:  ssh -p 2222 root@localhost
set -eu

IMGDIR="${1:-./qnx-image}"
mkdir -p "${IMGDIR}"
cd "${IMGDIR}"

if [ ! -f output/disk-qemu.vmdk ]; then
    mkqnximage --type=qemu --arch=x86_64 \
        --ssh-ident="${HOME}/.ssh/id_ed25519.pub" \
        --sshd-pregen=yes --noprompt --build
fi

exec qemu-system-x86_64 \
    -smp 1 -cpu max -m 1024 \
    -drive file=output/disk-qemu.vmdk,if=ide,id=drv0 \
    -netdev user,id=net0,hostfwd=tcp::2222-:22 \
    -device virtio-net-pci,netdev=net0 \
    -kernel output/ifs.bin \
    -object rng-random,filename=/dev/urandom,id=rng0 \
    -device virtio-rng-pci,rng=rng0 \
    -nographic -serial mon:stdio -display none
