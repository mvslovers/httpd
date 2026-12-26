/* HTTPPCHK.H
** Decisions about a decoded request path.
**
** Free of httpd.h so the decision table unit-tests on the host as well as on
** MVS (see test/tstpchk.c).
*/
#ifndef HTTPPCHK_H
#define HTTPPCHK_H

/* 1 when path may be served, 0 when the request is to be refused.
**
** Plain form: the path begins with "/", holds no "//" and has no "." or ".."
** component.  One trailing "/" is plain (a directory).
*/
int httppchk(const char *path);

/* 1 when path names one of the login page's own files: "/login.<ext>" or
** "/favicon.<ext>", directly under "/".  The case counts.
*/
int httpexem(const char *path);

#endif /* HTTPPCHK_H */
