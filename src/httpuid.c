/* HTTPUID.C
** The identity of a UFS session (issue #507), see include/httpuid.h.
*/
#include <stddef.h>
#include "httpuid.h"

#define HTTPUID_NOBODY  65534U      /* uid and gid of nobody in UFSD */

/* The note of a session whose identity UFSD may hold otherwise than the
   session believes: a SETUSER or a reset that failed.  It equals no ACEE and
   is not NULL, so the next request for any identity, nobody included, tells
   UFSD again. */
static char unknown_identity;
#define UNKNOWN ((void *)&unknown_identity)

void *
httpuid_acee(void *acee, unsigned acee_addr, unsigned client_addr)
{
    return (acee && acee_addr == client_addr) ? acee : NULL;
}

int
httpuid_nobody(UFS *ufs)
{
    int rc;

    if (!ufs) return UFSD_RC_INVALID;

    /* the numbers, not a user id: a RACF user named NOBODY would otherwise
       find the line of nobody in /etc/passwd.  The owner stays empty, which
       is no mount's OWNER(). */
    rc = ufs_setids(ufs, "", NULL, HTTPUID_NOBODY, HTTPUID_NOBODY, NULL, 0);
    ufs_set_acee(ufs, rc == 0 ? NULL : UNKNOWN);
    return rc;
}

int
httpuid_begin(UFS *ufs, void *acee, const char *user, const char *group)
{
    int rc;

    if (!ufs) return UFSD_RC_INVALID;

    if (!acee || !user || !user[0]) {
        /* a session that is nobody is not asked again */
        if (!ufs_get_acee(ufs)) return 0;
        return httpuid_nobody(ufs);
    }

    if (ufs_get_acee(ufs) == acee) return 0;

    rc = ufs_setuser(ufs, user, group);
    ufs_set_acee(ufs, rc == 0 ? acee : UNKNOWN);
    return rc;
}
