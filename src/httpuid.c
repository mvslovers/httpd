/* HTTPUID.C
** The identity of a UFS session (issue #507), see include/httpuid.h.
*/
#include <stddef.h>
#include "httpuid.h"

#define HTTPUID_NOBODY  65534U      /* uid and gid of nobody in UFSD */

int
httpuid_nobody(UFS *ufs)
{
    int rc;

    if (!ufs) return UFSD_RC_INVALID;

    /* the numbers, not a user id: a RACF user named NOBODY would otherwise
       find the line of nobody in /etc/passwd.  The owner stays empty, which
       is no mount's OWNER(). */
    rc = ufs_setids(ufs, "", NULL, HTTPUID_NOBODY, HTTPUID_NOBODY, NULL, 0);
    if (rc == 0) ufs_set_acee(ufs, NULL);
    return rc;
}

int
httpuid_begin(UFS *ufs, const void *acee, const char *user, const char *group)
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
    if (rc == 0) ufs_set_acee(ufs, (void *)acee);
    return rc;
}
