# Community fork of Kiln OS

Repository: [dmonteirosouza/kiln-os](https://github.com/dmonteirosouza/kiln-os).
Maintainer: Danilo Gomes Monteiro de Souza.

This is a fork of **[djvalic/kiln-os](https://github.com/djvalic/kiln-os)**,
based on the public v1.0.1-rc6 export, commit `b28b812`.
Credit for Kiln OS, its original code, documentation and branding belongs
to the upstream project and its contributors. The original license and
third-party notices are retained; see [LICENSE](../LICENSE).

## Changes in this fork

- Kernel 6.6 patch `0019-rtw88-usb-reuse-rx-transfer-buffers.patch`
  keeps four USB receive buffers allocated for their URBs' lifetimes.
  This prevents permanent loss of reception after large atomic skb
  allocations fail during a Wi-Fi scan.
- A conservative recovery service can rebind the specific RTL8821CU
  interface after a previously connected adapter stalls. It checks the
  USB identity, radio state, fresh TX-report failures, cooldown and an
  attempt limit. See [network documentation](network.md).

The kernel change adapts the allocation-lifetime approach described in
[Bitterblue Smith's upstream receive-buffer pool fix](https://github.com/torvalds/linux/commit/3e3aa566dd1803f1697530de6c8489a8350765b3)
to the older, non-aggregating 6.6 receive path. It uses persistent per-URB
buffers and packet-sized copies rather than importing the newer RX
aggregation and BH workqueue changes.

## Hardware validation

Tested on one Flashforge AD5X with RTL8821CU, associated on 5 GHz, using
rc6 userspace and a custom `6.6.18-rt23-ad5x-wififix3` kernel.

The instrumented baseline reproduced four failed 32768-byte atomic skb
allocations, exhausting all four receive URBs. With the kernel patch:

- Five consecutive full scans returned 24–29 visible networks.
- All 110 one-second link samples remained associated.
- The recovery log was unchanged throughout those scans.
- An unthrottled 32 MiB upload completed with the expected SHA-256.
- A deliberate driver unbind/bind reconnected successfully.
- Kernel compilation and patch style checks passed. All nine offline
  recovery guard tests passed (`python3 tools/test_wifi_recovery.py`).

One of 107 HTTP probes exceeded two seconds during scanning, and 18
queue-flush timeout warnings remained. No TX-report stall or
disassociation occurred during the fixed scan window. This is
single-printer validation; printing endurance and full release
qualification have not been performed. The test system repacked official
rc6 userspace with the custom kernel, rather than rebuilding all of
Buildroot.

## Updates and contributions

These are experimental local changes. Full OS updates from upstream can
replace the patched kernel. The existing updater configuration continues
to target upstream releases; this repository is not a separate release
channel.

Follow [CONTRIBUTING.md](../CONTRIBUTING.md) for building and contributing.
The upstream public repository is a release export; its maintainer may
need to port proposed changes into the private development repository.
The fixes in this fork have not yet been submitted upstream.
