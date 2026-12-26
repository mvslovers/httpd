/* HTTPPRML.C
** Split one line of the Parmlib member into keyword and value.
**
** Kept free of httpd.h so it unit-tests dual (host + MVS).
*/
#include <string.h>
#include "httpprml.h"

/* Trim leading and trailing whitespace in place.
**
** The trailing loop looks at the character BEFORE end, so it can also take the
** last one away: of an all-blank record only the "\n" is left after the
** leading blanks, and it has to go too (issue #481). */
static char *
trim(char *s)
{
    char *end;

    while (*s == ' ' || *s == '\t')
        s++;
    if (*s == '\0')
        return s;

    end = s + strlen(s);
    while (end > s && (end[-1] == ' ' || end[-1] == '\t' || end[-1] == '\n'
           || end[-1] == '\r'))
        *--end = '\0';

    return s;
}

int
httpprml(char *line, char **key, char **value)
{
    char *p;
    char *eq;

    *key   = NULL;
    *value = NULL;

    p = trim(line);

    /* skip empty lines and comments */
    if (*p == '\0' || *p == '#' || *p == '*')
        return HTTP_PRML_SKIP;

    /* find '=' separator */
    eq = strchr(p, '=');
    if (!eq) {
        *key = p;
        return HTTP_PRML_BAD;
    }

    *eq = '\0';

    *key   = trim(p);
    *value = trim(eq + 1);

    return HTTP_PRML_KV;
}
