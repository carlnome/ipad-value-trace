# Explain why the left card stayed unchanged

From the iPad Demo open **Network → model → image → State cases**. Start **Load baseline** to render the left card at 50%. Use these observations from the next request, not the value of the already rendered card:

- **Fail refresh (503)**: recommends inspecting HTTP and reveals the observed status.
- **Missing total**: sees HTTP 200 followed by a parser rejection; recommends inspecting the field and reveals that `total` was absent.
- **Simulate wrong-card binding**: the parsed model really binds to the right card in this Debug-only fixture. The recommendation highlights expected and actual cards. The detector checks the bound attempt ID, not the fixture button or percentage.

With no evidence, it shows no diagnosis. If a stage is missing or an attempt does not match, the engine does not claim a cause. The recommendation and fault-injection control are excluded from Release; the normal card flow remains. This prototype uses local rules, not an LLM, and does not access any production service or trace an arbitrary screen.
