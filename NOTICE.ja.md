# ライセンス

[English](NOTICE.md)

| パス | ライセンス | 上流 |
| -- | -- | -- |
| `tf-a/upstream`, `tf-a/fork`, `tf-a/patches` | BSD-3-Clause | [Trusted Firmware-A](https://github.com/ARM-software/arm-trusted-firmware)、[CTCaer の Tegra210 フォーク](https://github.com/CTCaer/switch-l4t-atf) |
| `hekate/upstream`, `hekate/patches` | GPL-2.0 | [hekate](https://github.com/CTCaer/hekate) |
| `optee/upstream`, `optee/patches` | BSD-2-Clause | [OP-TEE OS](https://github.com/OP-TEE/optee_os) |
| `optee/linux/kernel-4.9`, `optee/linux/nvidia`, `optee/linux/nvgpu`, `optee/linux/patches` | GPL-2.0 | [switchroot の L4T カーネル](https://github.com/theofficialgman/switch-l4t-kernel-4.9) |
| `emulator/upstream`, `emulator/fork`, `emulator/patches` | GPL-2.0 | [QEMU](https://www.qemu.org/), [tegra_qemu](https://github.com/yellows8/tegra_qemu) |
| `trusty/switch-tz.xml` | Apache-2.0 | [AOSP Trusty](https://android.googlesource.com/trusty/manifest) |
| `demo/tzdemo.c`, `demo/smcprobe.c` | GPL-2.0 | Linux カーネルモジュール |
| このリポジトリのコードと文書 | MIT | このリポジトリ |

submodule 内のコードとそれに対するパッチには、上流のライセンスが適用されます。カーネルモジュールのライセンスは、各ファイルの SPDX 識別子で示しました。
