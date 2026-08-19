/* SPDX-License-Identifier: GPL-2.0 */
#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/arm-smccc.h>

/* Discovery-only function IDs: TF-A answers unimplemented ones with SMC_UNK. */

static void probe(const char *name, u32 fid, unsigned long a1)
{
	struct arm_smccc_res res;

	arm_smccc_smc(fid, a1, 0, 0, 0, 0, 0, 0, &res);
	pr_info("smcprobe %-24s fid=0x%08x a1=0x%08lx -> %016lx %016lx %016lx "
		"%016lx (%ld)\n",
		name, fid, a1, res.a0, res.a1, res.a2, res.a3,
		(long)(int32_t)res.a0);
}

static const struct {
	const char *name;
	u32 fid;
} uid_calls[] = {
    {"ARCH_SVC_UID", 0x8000ff01},      {"CPU_SVC_UID", 0x8100ff01},
    {"SIP_SVC_UID", 0x8200ff01},       {"SIP_SVC_REVISION", 0x8200ff03},
    {"OEM_SVC_UID", 0x8300ff01},       {"STD_SVC_UID", 0x8400ff01},
    {"STD_SVC_REVISION", 0x8400ff03},  {"TRUSTED_APP_UID", 0xb000ff01},
    {"TRUSTED_OS_UID_50", 0xb200ff01}, {"TRUSTED_OS_UID_63", 0xbf00ff01},
    {"TRUSTED_OS_REV_63", 0xbf00ff03},
};

static const struct {
	const char *name;
	u32 fid;
} psci_feats[] = {
    {"CPU_SUSPEND", 0xc4000001},
    {"CPU_OFF", 0x84000002},
    {"CPU_ON", 0xc4000003},
    {"AFFINITY_INFO", 0xc4000004},
    {"MIGRATE_INFO_TYPE", 0x84000006},
    {"SYSTEM_OFF", 0x84000008},
    {"SYSTEM_RESET", 0x84000009},
    {"PSCI_FEATURES", 0x8400000a},
    {"NODE_HW_STATE", 0xc400000d},
    {"SYSTEM_SUSPEND", 0xc400000e},
    {"SET_SUSPEND_MODE", 0x8400000f},
    {"STAT_RESIDENCY", 0xc4000010},
    {"STAT_COUNT", 0xc4000011},
    {"SYSTEM_RESET2", 0xc4000012},
    {"MEM_PROTECT", 0x84000013},
};

static int __init smcprobe_init(void)
{
	int i;

	pr_info("smcprobe ===== arch service =====\n");
	probe("SMCCC_VERSION", 0x80000000, 0);
	probe("ARCH_FEATURES(VERSION)", 0x80000001, 0x80000000);
	probe("ARCH_FEATURES(SOC_ID)", 0x80000001, 0x80000002);
	probe("ARCH_SOC_ID(version)", 0x80000002, 0);
	probe("ARCH_SOC_ID(revision)", 0x80000002, 1);

	pr_info("smcprobe ===== service UIDs =====\n");
	for (i = 0; i < ARRAY_SIZE(uid_calls); i++)
		probe(uid_calls[i].name, uid_calls[i].fid, 0);

	pr_info("smcprobe ===== smccc discovery gate =====\n");
	probe("PSCI_FEATURES(SMCCC_VER)", 0x8400000a, 0x80000000);
	probe("ARCH_FEATURES(WA_1)", 0x80000001, 0x80008000);
	probe("ARCH_FEATURES(WA_2)", 0x80000001, 0x80007fff);
	probe("ARCH_FEATURES(WA_3)", 0x80000001, 0x80003fff);

	pr_info("smcprobe ===== psci =====\n");
	probe("PSCI_VERSION", 0x84000000, 0);
	probe("MIGRATE_INFO_TYPE", 0x84000006, 0);
	for (i = 0; i < ARRAY_SIZE(psci_feats); i++)
		probe(psci_feats[i].name, 0x8400000a, psci_feats[i].fid);

	/* CPU_ON would start a core outside the kernel's hotplug framework. */
	pr_info("smcprobe ===== cpu state (0=ON 1=OFF 2=ON_PENDING) =====\n");
	for (i = 0; i < 4; i++)
		probe("AFFINITY_INFO", 0xc4000004, (unsigned long)i);
	probe("AFFINITY_INFO(bogus)", 0xc4000004, 0x99);

	pr_info("smcprobe ===== trusted os surface =====\n");
	probe("TRUSTED_OS_CALL_COUNT", 0xbf00ff00, 0);

	return 0;
}

static void __exit smcprobe_exit(void)
{
	pr_info("smcprobe unloaded\n");
}

module_init(smcprobe_init);
module_exit(smcprobe_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Enumerate SMC services exposed by the EL3 secure monitor");
