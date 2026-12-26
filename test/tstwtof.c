/* TSTWTOF.C
** The operator messages use no conversion that wtof() cannot do -- issue #504.
**
** Since libc370 2.30.0 wtof() has a formatter of its own.  It writes %ll, %j,
** %L, %n and floating point conversions to the console as they stand in the
** format.  Neither the compiler nor a build against an older libc370 notices,
** so this reads the message catalog and looks at every string literal in it.
** Such a value goes through snprintf() and is passed with %s.
**
** Reads include/httpdmsg.h relative to the project, so host only
** (mvs = false in mbt.toml).
*/
#include <stdio.h>
#include <string.h>
#include <mbtcheck.h>

#define CATALOG     "include/httpdmsg.h"

static char text[128 * 1024];

/* First conversion in s[0..len) that wtof() does not do, or NULL. */
static const char *
bad_conversion(const char *s, size_t len)
{
	const char	*end = s + len;
	const char	*start;

	while (s < end) {
		if (*s++ != '%') continue;
		start = s - 1;
		while (s < end && strchr("-+ #0123456789.*", *s)) s++;
		if (s >= end) break;
		if (*s == 'j' || *s == 'L') return start;
		if (*s == 'l' && s + 1 < end && s[1] == 'l') return start;
		while (s < end && strchr("hlzt", *s)) s++;
		if (s >= end) break;
		if (strchr("aAeEfFgGn", *s)) return start;
		s++;
	}
	return NULL;
}

static int
is_bad(const char *s)
{
	return bad_conversion(s, strlen(s)) != NULL;
}

/* Walk the string literals of C source, comments left out.  Returns how many
** there are; *bad counts those with a conversion wtof() does not do. */
static int
scan_literals(const char *p, int *bad)
{
	const char	*start;
	int			count = 0;

	*bad = 0;
	while (*p) {
		if (p[0] == '/' && p[1] == '*') {
			p = strstr(p + 2, "*/");
			if (!p) break;
			p += 2;
			continue;
		}
		if (p[0] == '/' && p[1] == '/') {
			while (*p && *p != '\n') p++;
			continue;
		}
		if (*p++ != '"') continue;
		start = p;
		while (*p && *p != '"') {
			if (*p == '\\' && p[1]) p++;
			p++;
		}
		count++;
		if (bad_conversion(start, (size_t)(p - start))) {
			printf("  not done by wtof(): \"%.*s\"\n", (int)(p - start), start);
			(*bad)++;
		}
		if (*p) p++;
	}
	return count;
}

int
main(void)
{
	FILE	*fp;
	size_t	len = 0;
	int		bad = 0;
	int		count;

	/* the check itself has to find what it is here for */
	CHECK(is_bad("HTTPD141I .DISPCNT %llu"), "%llu is found");
	CHECK(is_bad("HTTPD115I ...START %016llX  %s"), "%016llX is found");
	CHECK(is_bad("AFTER %g SECONDS"), "%g is found");
	CHECK(is_bad("AFTER %-8.2f SECONDS"), "%-8.2f is found");
	CHECK(is_bad("%jd") && is_bad("%Lf") && is_bad("%n"), "%jd %Lf %n are found");
	CHECK(!is_bad("%s %-8.8s %08X %8u %lu %d %c %p"), "supported ones pass");
	CHECK(!is_bad("100%% FULL"), "%% is not a conversion");
	CHECK_EQ(scan_literals("/* \"%llu\" */ \"%u\" // \"%g\"\n \"%llu\"", &bad), 2,
		"literals in comments do not count");
	CHECK_EQ(bad, 1, "one bad literal in the sample");

	fp = fopen(CATALOG, "r");
	CHECK(fp != NULL, "the message catalog opens");
	if (fp) {
		len = fread(text, 1, sizeof(text) - 1, fp);
		fclose(fp);
	}
	CHECK(len > 0 && len < sizeof(text) - 1, "the catalog is read whole");
	text[len] = 0;

	count = scan_literals(text, &bad);
	printf("  %d literals in %s\n", count, CATALOG);
	CHECK(count > 100, "the messages are found");
	CHECK_EQ(bad, 0, "no message uses a conversion wtof() does not do");

	return mbt_test_summary("TSTWTOF");
}
