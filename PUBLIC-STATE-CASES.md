# Parallel requests and refresh boundaries

On an iPad simulator open **Network → model → image**, then **State cases**. Start the loopback fixture via `python3 Scripts/score_fixture.py` on the Mac for manual runs. Actions already runs it and saves the XCUITest screenshots and HTTP log.

| Try | Expected evidence |
| --- | --- |
| Load in parallel, then release A | While left is waiting it has no rendered evidence; right shows dusk with B's 45/60. After release both display 75%, but left is dawn with A's 3/4. |
| Load baseline, begin slow refresh, newer refresh, then release A | D's 50% remains visible and explainable while A is pending. The newer B makes dusk/75%, and late A does not replace it. |
| Load baseline, begin slow refresh, fail refresh (503), then release A | Failure is visible without discarding D; stale A still cannot replace it. A later valid refresh recovers. |
| Rounding 74.5%, then missing total and Boolean points | The edge rounds to 75%. Both invalid payloads leave E's image, rendered value and original evidence unchanged. |

Each card has its own generation. A render owns the accepted model and its request/response metadata. Subsequent attempts cannot rewrite that render's evidence. Debug shows source and attempted refresh separately; Release does not show diagnostic evidence. Evidence exists for this tracked screen while it is in memory; this is not automatic whole-app tracing, evidence recovery after process loss, or the private Kit.
