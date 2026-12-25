/* HTTPPCHK.C
** Is a decoded request path in plain form?  The contract is in httppchk.h.
*/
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
