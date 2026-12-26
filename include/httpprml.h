/* HTTPPRML.H
** Split one line of the Parmlib member (DD:HTTPPRM) into keyword and value.
**
** Free of httpd.h so the pure decision logic unit-tests on the host as well as
** on MVS (see test/tstprml.c).  The name is 8 characters so it needs no asm()
** CSECT alias.
*/
#ifndef HTTPPRML_H
#define HTTPPRML_H

#define HTTP_PRML_SKIP  0   /* blank line or comment: nothing to do         */
#define HTTP_PRML_KV    1   /* KEY=VALUE                                    */
#define HTTP_PRML_BAD   2   /* no '=': the operator is told (HTTPD026W)     */

/* Split line in place.  Leading and trailing whitespace is removed from the
** line, the keyword and the value; neither is case folded here.  A comment is
** a line whose first non-blank character is '#' or '*'.
**
** HTTP_PRML_KV   *key and *value point into line; either may be empty.
** HTTP_PRML_BAD  *key is the trimmed line, for the message; *value is NULL.
** HTTP_PRML_SKIP *key and *value are NULL.
*/
int httpprml(char *line, char **key, char **value);

#endif /* HTTPPRML_H */
