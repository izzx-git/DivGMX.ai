# AGENTS.md

- Root currently contains no native build manifests; reference/legacy designs live under `External/` (notably `External/DivGMX/divgmx_basic`).
- Active firmware project: `zx_videocard/` (DivGMX ZXBUS sniffer/videocard, HDMI 720x576@50). Build with **Quartus II 13.0** by opening:
  - `zx_videocard/syn/divgmx_ep3c10e144c8n.qpf` (Cyclone III EP3C10E144C8)
  - `zx_videocard/syn/divgmx_ep4ce10e22c8n.qpf` (Cyclone IV E EP4CE10E22C8)
- Top entity: `rtl/zx_videocard.vhd` (`zx_videocard`). QSFs list required RTL and pin assignments (copied from DivGMX basic). Device-specific files are under `rtl/{pll,hdmi,video}/ep3|ep4/`.
- When reusing HDL from `External/DivGMX/divgmx_basic`, keep board pinout and bus-direction conventions compatible (see its `syn/*.qsf`, `rtl/basic.vhd`).
- Do not invent test commands; there is no automated testbench setup in this repo. Verify changes against the reference projects and Quartus compilation.
