/* routepat.h -- route pattern match for the host tests that stand in for
** http_find_route(): "*.ext" matches the end of a path, "prefix*" its start,
** any other pattern the whole path.
*/
#ifndef ROUTEPAT_H
#define ROUTEPAT_H

#include <string.h>

static int
route_matches(const char *pat, const char *path)
{
    size_t  len  = strlen(pat);
    size_t  plen = strlen(path);

    if (pat[0] == '*') {
        return plen >= len - 1 && strcmp(path + plen - (len - 1), pat + 1) == 0;
    }
    if (pat[len - 1] == '*') return strncmp(path, pat, len - 1) == 0;

    return strcmp(path, pat) == 0;
}

#endif
