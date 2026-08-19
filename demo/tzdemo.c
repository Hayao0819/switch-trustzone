/* SPDX-License-Identifier: GPL-2.0 */
#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/mm.h>
#include <linux/io.h>
#include <linux/arm-smccc.h>

#define TZDRAM_BASE 0xFF800000UL
#define BL32_BASE 0xFF840000UL /* TF-A's BL32_BASE */
#define EXPECTED_BL32_FIRST_WORD 0x94000676U

static unsigned long ns_page;

static void smc(const char *name, u32 fid)
{
	struct arm_smccc_res res;

	arm_smccc_smc(fid, 0, 0, 0, 0, 0, 0, 0, &res);
	pr_info("tzdemo   SMC %-22s fid=0x%08x -> %08lx %08lx %08lx %08lx\n",
		name, fid, res.a0, res.a1, res.a2, res.a3);
}

static void peek(const char *name, unsigned long phys)
{
	void __iomem *p = ioremap(phys, PAGE_SIZE);
	u32 v;

	if (!p) {
		pr_info("tzdemo   read %-12s 0x%08lx -> ioremap failed\n", name,
			phys);
		return;
	}
	v = readl(p);
	iounmap(p);
	pr_info("tzdemo   read %-12s 0x%08lx -> 0x%08x\n", name, phys, v);
}

static int __init tzdemo_init(void)
{
	ns_page = __get_free_page(GFP_KERNEL);
	if (!ns_page)
		return -ENOMEM;
	memset((void *)ns_page, 0, PAGE_SIZE);
	scnprintf((char *)ns_page, PAGE_SIZE,
		  "NON-SECURE PAGE OWNED BY LINUX - anyone with /dev/mem may "
		  "read this");

	pr_info("tzdemo ---- non-secure control page ----\n");
	pr_info("tzdemo   phys=0x%llx\n", (u64)virt_to_phys((void *)ns_page));

	pr_info("tzdemo ---- is a Trusted OS answering? ----\n");
	smc("TRUSTED_OS_UID", 0xbf00ff01);
	smc("TRUSTED_OS_REVISION", 0xbf00ff03);

	pr_info("tzdemo ---- kernel (EL1 non-secure) reads secure DRAM ----\n");
	pr_info("tzdemo   expected at 0x%08lx: 0x%08x\n", BL32_BASE,
		EXPECTED_BL32_FIRST_WORD);
	peek("TZDRAM", TZDRAM_BASE);
	peek("BL32", BL32_BASE);

	return 0;
}

static void __exit tzdemo_exit(void)
{
	free_page(ns_page);
}

module_init(tzdemo_init);
module_exit(tzdemo_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Demonstrate TrustZone DRAM isolation on Tegra X1");
