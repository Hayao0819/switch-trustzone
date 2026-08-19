/* SPDX-License-Identifier: MIT */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/mman.h>
#include <stdint.h>

int main(int argc, char **argv)
{
	unsigned long phys, page, off;
	size_t len = 32;
	int fd, i;
	volatile uint8_t *map;
	const uint8_t *p;

	if (argc < 2) {
		fprintf(stderr, "usage: %s <phys-addr> [len]\n", argv[0]);
		return 2;
	}
	phys = strtoul(argv[1], NULL, 0);
	if (argc > 2)
		len = strtoul(argv[2], NULL, 0);

	page = phys & ~(unsigned long)(sysconf(_SC_PAGESIZE) - 1);
	off = phys - page;

	fd = open("/dev/mem", O_RDONLY | O_SYNC);
	if (fd < 0) {
		perror("open /dev/mem");
		return 1;
	}
	map = mmap(NULL, off + len, PROT_READ, MAP_SHARED, fd, page);
	if (map == MAP_FAILED) {
		perror("mmap");
		return 1;
	}

	p = (const uint8_t *)map + off;
	for (i = 0; i < (int)len; i += 16) {
		int j, n = ((int)len - i < 16) ? (int)len - i : 16;

		printf("0x%08lx  ", phys + i);
		for (j = 0; j < 16; j++)
			if (j < n)
				printf("%02x ", p[i + j]);
			else
				printf("   ");
		printf(" |");
		for (j = 0; j < n; j++)
			putchar((p[i + j] >= 0x20 && p[i + j] < 0x7f) ? p[i + j]
								      : '.');
		printf("|\n");
	}

	munmap((void *)map, off + len);
	close(fd);
	return 0;
}
