# 実機確認

[English](README.md)

Trusted OS に UID を問い合わせ、TZDRAM の隔離を実機で確認するデモです。応答された UID から Trusty と OP-TEE を識別します。

![demo output](tz-isolation-demo.png)

## ビルドと実行

Switch 上の Ubuntu で実行します。`KDIR` には switchroot L4T 上でビルドしたカーネルツリーを指定してください。BusyBox の `devmem` も使います。

```sh
make KDIR=/path/to/kernel/build/tree
sudo ./tz-isolation-demo.sh
```
