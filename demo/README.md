# Device checks

[日本語](README.ja.md)

The demo asks the trusted OS for its UID and checks on hardware that TZDRAM is isolated. The UID tells Trusty and OP-TEE apart.

![demo output](tz-isolation-demo.png)

## Build and run

Run it on Ubuntu on the Switch. Set `KDIR` to a kernel tree built on switchroot L4T. It also uses BusyBox's `devmem`.

```sh
make KDIR=/path/to/kernel/build/tree
sudo ./tz-isolation-demo.sh
```
