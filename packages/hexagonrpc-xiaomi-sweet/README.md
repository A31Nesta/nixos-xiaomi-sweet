# HexagonRPCD for the Redmi Note 10 Pro

This overlay package builds the HexagonRPC userspace daemon from commit
`9f987970f9bc3e72081b7966a1f4e766ce6af6f7` and applies the six patches in
this directory.

The patch series provides the pieces needed by the SM7150 sensor firmware:

- Real writable file support for the HexagonFS mapping.
- A `-P` option to map the sensor registry to a writable host directory.
- A larger FastRPC listener input buffer for calibration registry entries.
- `apps_std_frename` support used while the sensor registry is initialised.
- Graceful rejection of unsupported optional FastRPC calls without tearing
  down the reverse tunnel.

The initial registry files are copied from the device firmware into
`/var/lib/hexagonrpcd/sensors/registry`. The ADSP root and sensor protection
domains share that directory; the sensor daemon is always started after the
root daemon, independently of whether IIO sensor exposure is enabled.

The package remains based on the upstream HexagonRPC Meson derivation from
Nixpkgs, retaining its build inputs, outputs, and install phase.
