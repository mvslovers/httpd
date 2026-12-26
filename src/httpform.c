/* HTTPFORM.C
** Recognise a form body by its Content-Type (RFC 9110 8.3).
**
** The media type is followed by optional white space and then nothing or the
** parameters, which start with ";".  A client may send "; charset=UTF-8", so
** comparing the whole header value would lose the form fields (issue #400).
**
** Kept free of httpd.h (char literals only) so it unit-tests dual (host +
** MVS).
*/
#include <ctype.h>
#include "httpform.h"

int
httpform(const unsigned char *ct)
{
    /* lower case; only read */
    const unsigned char *t =
        (const unsigned char *)"application/x-www-form-urlencoded";

    if (!ct) return 0;

    /* a shorter value stops at its terminator, which matches no *t */
    for (; *t; t++, ct++) {
        if (tolower(*ct) != *t) return 0;
    }

    while (*ct == ' ' || *ct == '\t') ct++;

    return *ct == '\0' || *ct == ';';
}
