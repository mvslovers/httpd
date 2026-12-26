/* HTTPOPEN.C
** Open path for reading
*/
#include "httpd.h"

#undef http_open
FILE *
http_open(HTTPC *httpc, const UCHAR *path, const HTTPM *mime)
{
    /* Initialized because mode is only assigned inside the if (mime) below and
       -Wall cannot prove that branch always runs.  It does: http_mime() never
       answers NULL -- an extension it does not know falls back to default_mime
       {"txt","text/plain",0}, i.e. exactly this "r".  Defensive, not a fix. */
    UCHAR   *mode = "r";

    if (!path) goto quit;

    /* reject path traversal attempts */
    if (strstr(path, "..")) goto quit;

    /* A name that does not fit is refused, never cut: the shorter name may
       be a file of its own (#501). */
    if (strlen(httpc->httpd->docroot) + strlen(path) >= UFS_PATH_MAX)
        goto quit;

    if (!mime) mime = (const HTTPM *) http_mime(path);

    if (mime) {
		if (mime->binary) {
			mode = "rb";
		}
		else {
			mode = "r";
		}

		if (http_cmp(mime->type, "text/html")==0 ||
			http_cmp(mime->type, "text/x-server-parsed-html")==0) {
			httpc->ssi = 1;
		}
		else {
			httpc->ssi = 0;
		}
	}

    {
        UFS *ufs = http_get_ufs(httpc);
        if (ufs) {
            UCHAR ufspath[UFS_PATH_MAX];
            const char *dr = httpc->httpd->docroot;
            /* Pin the file handle to subpool 0 (issue #154): httpc->ufp is
               closed by http_done(), i.e. after the CGI that opened it through
               the vector has returned or abended. */
            UCHAR sp = __setsp(0);

            snprintf((char *)ufspath, sizeof(ufspath), "%s%s", dr, path);
            httpc->ufp = ufs_fopen(ufs, ufspath, mode);

            __setsp(sp);
        }
    }

quit:
    return NULL;
}
