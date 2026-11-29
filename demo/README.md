# Device checks

[日本語](README.ja.md)

The demo asks the trusted OS for its UID and checks that TZDRAM is isolated in hardware. It recognizes the Trusty and OP-TEE UIDs.

![demo output](tz-isolation-demo.png)

## Build and run

Build the modules against a native switchroot L4T kernel build tree. The packaged headers contain x86 host tools. The target also needs BusyBox with the `devmem` applet.

```sh
make KDIR=/path/to/kernel/build/tree
sudo ./tz-isolation-demo.sh
```

On the tested Tegra X1, denied reads return `0xFFFFFFFF` and raise an `mc-err` interrupt. Confirm the fault behaviour before using the demo on another SoC.
