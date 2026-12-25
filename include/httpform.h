/* HTTPFORM.H
** Recognise a form body by its Content-Type (RFC 9110 8.3).
**
** Free of httpd.h so the decision unit-tests on the host as well as on MVS
** (see test/tstform.c).
*/
#ifndef HTTPFORM_H
#define HTTPFORM_H

/* Return 1 when the Content-Type value ct names the media type
** application/x-www-form-urlencoded, in any case, with or without
** parameters ("; charset=UTF-8"); 0 otherwise, also for NULL.  The
** parameters are not evaluated.
*/
int httpform(const unsigned char *ct);

#endif /* HTTPFORM_H */
