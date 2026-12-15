set -eu
arch=${1:-E}
stage=${2:-synth}
workdir=${3:-build/orfs}
case "$arch" in A|B|C|D|E) ;; *) echo "Expected A, B, C, D or E" >&2; exit 2;; esac
case "$stage" in synth|floorplan|place|cts|route|finish|gds|drc|lvs) ;; *) echo "Unknown flow stage" >&2; exit 2;; esac
test -f "$workdir/configs/$arch/config.mk" || { echo "Run python3 physical/prepare.py first" >&2; exit 2; }
image=${ORFS_IMAGE:-openroad/orfs@sha256:be5461e2aef206922b50193c3535e5812fd91677cacd758efebec71072d9e094}
docker run --rm --network none -u "$(id -u):$(id -g)" \
    -e HOME=/tmp -e WORK_HOME=/work -e FLOW_HOME=/OpenROAD-flow-scripts/flow \
    -e YOSYS_EXE=/OpenROAD-flow-scripts/tools/install/yosys/bin/yosys \
    -e OPENROAD_EXE=/OpenROAD-flow-scripts/tools/install/OpenROAD/bin/openroad \
    -v "$(realpath "$workdir"):/work" -w /OpenROAD-flow-scripts/flow \
    "$image" bash -c 'if [ -f ../env.sh ]; then . ../env.sh; fi; exec make DESIGN_CONFIG=/work/configs/"$1"/config.mk FLOW_VARIANT=base NUM_CORES=8 "$2"' _ "$arch" "$stage"
