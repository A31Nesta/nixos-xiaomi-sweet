# Sweet FastRPC daemon

This package override starts from z3ntu/hexagonrpc commit
9f987970f9bc3e72081b7966f1a4e766ce6af6f7 (the base used by the Surya
port) and applies the first six sensor-registry fixes from
[woodyst/surya-pmos](https://github.com/woodyst/surya-pmos/tree/main/packages/hexagonrpcd).

The patches are kept separate and ordered to preserve their upstream context:

1. Correct FastRPC virtual-filesystem error reporting.
2. Implement writable files and apps_std_fwrite.
3. Add -P to map the sensor registry to writable persistent state.
4. Increase the receive buffer to 8 KiB for real registry payloads.
5. Implement FastRPC apps_std_frename.
6. Return unsupported RPC calls without tearing down the reverse tunnel.

The firmware's registry snapshot is copied to
/var/lib/hexagonrpcd-sensors on first start. SensorPD is attached after
RootPD's FastRPC INIT_ATTACH succeeds; this is important because simple
systemd After= ordering alone does not ensure the attach ioctl completed.

Only the sensor-related patches (0001-0006) are included. The Surya repository's
later audio-call patches are not needed for this initialization fix.

## Provenance and license

The six patch files are carried from the Surya port's
`packages/hexagonrpcd` patch series. That repository's
`NOTICE.md` classifies its hexagonrpc patches as GPL-3.0-or-later.
The patch files remain separate and unmodified so their provenance and
licensing can be audited. The daemon source remains the upstream
z3ntu/hexagonrpc revision identified above.
