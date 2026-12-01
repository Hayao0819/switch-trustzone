// SPDX-License-Identifier: MIT
//
// Preloaded on the fbdev image: switchroot's libX11 does not call XInitThreads
// when it loads, and Mesa's GLX rejects a display opened without it.

extern int XInitThreads(void) __attribute__((weak));

__attribute__((constructor)) static void init_threads(void)
{
	if (XInitThreads)
		XInitThreads();
}
