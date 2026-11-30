#include "VTFirstCheck.h"
#include <assert.h>

int main(void) {
    VTCheckInput no_evidence = {0};
    assert(VTFirstCheck(no_evidence) == VTCheckNeedHTTP);
    VTCheckInput http = {.http = 503};
    assert(VTFirstCheck(http) == VTCheckInspectHTTP);
    VTCheckInput offline = {.transportError = true};
    assert(VTFirstCheck(offline) == VTCheckInspectHTTP);
    VTCheckInput no_parse = {.http = 200};
    assert(VTFirstCheck(no_parse) == VTCheckNeedParse);
    VTCheckInput bad_parse = {.http = 200, .parse = VTParseRejected};
    assert(VTFirstCheck(bad_parse) == VTCheckInspectField);
    VTCheckInput unbound = {.http = 200, .parse = VTParseAccepted};
    assert(VTFirstCheck(unbound) == VTCheckNeedBinding);
    VTCheckInput wrong = {.http = 200, .parse = VTParseAccepted, .expected = 1, .actual = 2, .sameAttempt = true};
    assert(VTFirstCheck(wrong) == VTCheckInspectBinding);
    wrong.sameAttempt = false;
    assert(VTFirstCheck(wrong) == VTCheckNeedBinding);
    wrong.sameAttempt = true;
    wrong.actual = 1;
    assert(VTFirstCheck(wrong) == VTCheckNoProblemSeen);
    wrong.stale = true;
    assert(VTFirstCheck(wrong) == VTCheckStale);
}
