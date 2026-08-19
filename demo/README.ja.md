# 実機確認

[English](README.md)

Trusty が公開する SMC と、TZDRAM がハードウェアで隔離されていることを実機で確認します。

![demo output](tz-isolation-demo.png)

## ビルドと実行

switchroot L4T でネイティブビルドしたカーネルツリーを指定してください。配布パッケージのヘッダに入っているホストツールは x86 向けなので、Switch 上のモジュールビルドには使えません。実行には BusyBox の `devmem` も必要です。

```sh
make KDIR=/path/to/kernel/build/tree
sudo ./tz-isolation-demo.sh
```

確認済みの Tegra X1 では、拒否された読み出しが `0xFFFFFFFF` を返し、`mc-err` 割り込みが発生します。別の SoC で実行する場合は、アクセス拒否時の動作を先に確認してください。
