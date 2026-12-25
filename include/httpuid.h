/* HTTPUID.H
** The identity of a UFS session (issue #507).
**
** UFSD 2.0 gives a session the identity of its caller; an authorized caller
** such as HTTPD is nobody until it says otherwise with ufs_setuser() or
** ufs_setids(), and what it says stays on the server until it is changed.
** The session of a connection is shared by all requests of that connection,
** so every request starts from the identity this file sets, and the next
** request of the connection must not find the last one's.
**
** Free of httpd.h so the logic unit-tests on the host as well as on MVS (see
** test/tstuid.c).  libufs 2.0 keeps one client-side pointer per session,
** ufs_get_acee()/ufs_set_acee(); the server never sees it.  It is used here
** as the note of whose identity the session was last set to: NULL is nobody.
*/
#ifndef HTTPUID_H
#define HTTPUID_H

#include "libufs.h"

/* The ACEE a request may act as: the one its credential carries when the
** credential was issued to the address the request comes from (the binding
** auth_gate() holds a protected route to), else NULL -- nobody.  A token
** presented from another address is no login for this request, and must not
** be one for the files it reads either.
**   acee         the ACEE of the credential, NULL for none
**   acee_addr    the client address the credential is bound to
**   client_addr  the client address of the request */
void *httpuid_acee(void *acee, unsigned acee_addr,
                   unsigned client_addr)                        asm("HTTPUIDA");

/* Make the session nobody (65534, no user id, no group).  Returns the UFSD
** return code, 0 on success.  On success the session's ACEE note is NULL.
** On a failure the identity is not known and the note says so (neither NULL
** nor an ACEE): the next call for any identity tells UFSD again, and the
** caller does not use the session until one succeeds or discards it. */
int httpuid_nobody(UFS *ufs)                                 asm("HTTPUIDN");

/* Make the session act for the user the request was authenticated as.
**   acee    the ACEE the credential carries; the note of the session
**   user    its user id, NUL-terminated, at most 8 characters
**   group   its group name or NULL
** A NULL acee or an empty user id is nobody.  A session that is already set
** for this acee is not set again (no call to UFSD).  Returns the UFSD return
** code, 0 on success; on a failure the identity is not known and the note
** says so, as for httpuid_nobody(). */
int httpuid_begin(UFS *ufs, void *acee, const char *user,
                  const char *group)                            asm("HTTPUIDB");

#endif /* HTTPUID_H */
