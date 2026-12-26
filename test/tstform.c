/* TSTFORM.C
** Tests for httpform() -- which Content-Type values are a form body that is
** split into POST_<name> variables (src/httpform.c, issue #400).
**
** httpform() is free of httpd.h, so this is a DUAL test: it runs natively
** (mbt test) and on MVS (mbt test --mvs).
*/
#include <stdio.h>
#include "httpform.h"
#include <mbtcheck.h>

static int form(const char *ct)
{
    return httpform((const unsigned char *)ct);
}

int main(void)
{
    printf("=== HTTPD httpform (form Content-Type) tests ===\n");

    /* the bare media type */
    CHECK(form("application/x-www-form-urlencoded"), "bare type");
    CHECK(form("Application/X-WWW-Form-URLEncoded"), "bare type, mixed case");
    CHECK(form("APPLICATION/X-WWW-FORM-URLENCODED"), "bare type, upper case");

    /* parameters do not change the type */
    CHECK(form("application/x-www-form-urlencoded; charset=UTF-8"),
          "charset parameter");
    CHECK(form("application/x-www-form-urlencoded;charset=utf-8"),
          "parameter without blank");
    CHECK(form("application/x-www-form-urlencoded ; charset=UTF-8"),
          "blank before the semicolon");
    CHECK(form("application/x-www-form-urlencoded\t;\tcharset=UTF-8"),
          "tab before the semicolon");
    CHECK(form("application/x-www-form-urlencoded; boundary=x; charset=UTF-8"),
          "other parameters");
    CHECK(form("Application/X-WWW-Form-URLEncoded; Charset=utf-8"),
          "parameter, mixed case");
    CHECK(form("application/x-www-form-urlencoded;"), "empty parameter list");

    /* trailing white space is not part of the value */
    CHECK(form("application/x-www-form-urlencoded "), "trailing blank");
    CHECK(form("application/x-www-form-urlencoded \t "), "trailing white space");

    /* another type that only starts alike is not a form */
    CHECK(!form("application/x-www-form-urlencodedx"), "longer subtype");
    CHECK(!form("application/x-www-form-urlencodedx; charset=UTF-8"),
          "longer subtype with parameter");
    CHECK(!form("application/x-www-form-urlencoded-foo"), "suffixed subtype");
    CHECK(!form("application/x-www-form-urlencoded foo"),
          "second word without semicolon");
    CHECK(!form("application/x-www-form-urlencoded, text/plain"), "list");

    /* not the type at all */
    CHECK(!form("application/x-www-form-urlencode"), "truncated type");
    CHECK(!form("application/json"), "another type");
    CHECK(!form("text/plain; x=application/x-www-form-urlencoded"),
          "type named in a parameter");
    CHECK(!form(""), "empty value");
    CHECK(!form(NULL), "no value");

    return mbt_test_summary("TSTFORM");
}
