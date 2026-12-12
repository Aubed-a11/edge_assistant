# engine_tflite

**Package réservé à l'utilisateur** (sections 0 et 3.2 de
`docs/prompt-implementation-multi-agents.md`).

Ce squelette minimal permet uniquement au monorepo `pub workspace` et à la CI de
résoudre et tester les 7 packages dès l'incrément I0. À partir d'I1, les agents
**ne modifient pas** `packages/engine_tflite` : l'utilisateur y implémente
librement son adaptateur TFLite contre `VisionPort` et la suite de tests de
contrat fournie en I3.
