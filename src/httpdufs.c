/* HTTPDUFS.C
** Discard the UFS session of a client (issues #507, #514)
*/
#define HTTP_PRIVATE
#include "httpd.h"

__asm__("\n&FUNC SETC 'HTTPDUFS'");

/* Give the session back to UFSD; the next http_get_ufs() of the connection
   opens a new one.  http_reset() does this at the end of every request,
   http_close() for a connection that ends without that reset. */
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
