#pragma once
#include <stdbool.h>

typedef enum { VTParseUnobserved, VTParseRejected, VTParseAccepted } VTParseEvidence;
typedef enum {
    VTCheckNeedHTTP, VTCheckInspectHTTP, VTCheckNeedParse, VTCheckInspectField,
    VTCheckNeedBinding, VTCheckInspectBinding, VTCheckNoProblemSeen, VTCheckStale
} VTCheckKind;

typedef struct {
    int http; // Zero means no response was observed.
    bool transportError;
    VTParseEvidence parse;
    int expected; // Zero means the card identity was not captured.
    int actual;
    bool sameAttempt;
    bool stale;
} VTCheckInput;

static inline VTCheckKind VTFirstCheck(VTCheckInput input) {
    if (input.stale) return VTCheckStale;
    if (input.transportError) return VTCheckInspectHTTP;
    if (input.http == 0) return VTCheckNeedHTTP;
    if (input.http < 200 || input.http >= 300) return VTCheckInspectHTTP;
    if (input.parse == VTParseUnobserved) return VTCheckNeedParse;
    if (input.parse == VTParseRejected) return VTCheckInspectField;
    if (!input.expected || !input.actual || !input.sameAttempt) return VTCheckNeedBinding;
    if (input.expected != input.actual) return VTCheckInspectBinding;
    return VTCheckNoProblemSeen;
}
