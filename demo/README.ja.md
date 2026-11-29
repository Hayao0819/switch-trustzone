# 実機確認

[English](README.md)

Trusted OS に UID を問い合わせ、TZDRAM がハードウェアで隔離されているかを実機で確かめるデモです。返ってきた UID から Trusty と OP-TEE を見分けます。

![demo output](tz-isolation-demo.png)

## ビルドと実行

カーネルモジュールのビルドには、switchroot L4T 上でネイティブにビルドしたカーネルツリーが要ります。配布パッケージのヘッダに入っているホストツールは x86 向けで、Switch 上では動きません。実行時には BusyBox の `devmem` も必要です。

```sh
make KDIR=/path/to/kernel/build/tree
sudo ./tz-isolation-demo.sh
```

確認した Tegra X1 では、拒否された読み出しは `0xFFFFFFFF` を返し、同時に `mc-err` 割り込みが上がりました。別の SoC で試すなら、アクセスを拒否したときの挙動を先に調べておいてください。
