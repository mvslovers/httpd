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
**
** pgmroute is the pattern of the module route that takes the request, NULL
** otherwise.  A pattern beginning with "/" hands the path to its module as it
** came: what follows such a prefix is the module's own name space (a USS path
** sent as %2F... arrives as "//").  An extension pattern ("*.lua") does not,
** since HTTPD builds the script's file name from the path.
*/
int httppchk(const char *path, const char *pgmroute);

/* 1 when path names one of the login page's own files: "/login.<ext>" or
** "/favicon.<ext>", directly under "/".  The case counts.
*/
int httpexem(const char *path);

#endif /* HTTPPCHK_H */
