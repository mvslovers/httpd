/* HTTPPCHK.C
** Decisions about a decoded request path.  The contract is in httppchk.h.
*/
#include <string.h>
#include "httppchk.h"

int
httppchk(const char *path, const char *pgmroute)
{
	const char *p;

	if (pgmroute && pgmroute[0] == '/') return 1;
	if (!path || path[0] != '/') return 0;

	for (p = path; *p; p++) {
		if (*p != '/') continue;
		if (p[1] == '/') return 0;                             /* "//"  */
		if (p[1] != '.') continue;
		if (p[2] == '/' || !p[2]) return 0;                    /* "."   */
		if (p[2] == '.' && (p[3] == '/' || !p[3])) return 0;   /* ".."  */
	}
	return 1;
}

int
httpexem(const char *path)
{
	if (!path) return 0;
	if (strncmp(path, "/login.", 7) != 0 &&
	    strncmp(path, "/favicon.", 9) != 0) return 0;
	return strchr(path + 1, '/') == NULL;      /* directly under "/" */
}
