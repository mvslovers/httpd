/* HTTPDUFS.C
** Discard the UFS session of a client (issue #507)
*/
#define HTTP_PRIVATE
#include "httpd.h"

__asm__("\n&FUNC SETC 'HTTPDUFS'");

/* A session whose identity is not known goes back to UFSD; the next
   http_get_ufs() of the connection opens a new one.  Also what http_close()
   does with the session at the end of the connection. */
void
http_drop_ufs(HTTPC *httpc)
{
    if (httpc->ufs) {
        /* the session was allocated in subpool 0 (#154), and a module may
           be the caller */
        UCHAR sp = __setsp(0);

        /* an open file belongs to the session */
        if (httpc->ufp) ufs_fclose(&httpc->ufp);

        /* http_get_ufs() cached this session in crt->crtufs; clear that
           per-task alias before freeing so it isn't left dangling (M6) */
        CLIBCRT *crt = __crtget();
        if (crt && crt->crtufs == httpc->ufs) crt->crtufs = NULL;
        ufsfree(&httpc->ufs);

        __setsp(sp);
    }
}
