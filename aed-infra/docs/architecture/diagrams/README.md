# Architecture Diagrams

This folder is the home for all visual architecture artefacts — draw.io files, exported PNGs, and PlantUML sources.

## Suggested Diagrams to Add

| File | Description | Recommended tool |
|---|---|---|
| `system-design.png` | Full system architecture (all environments) | draw.io / Excalidraw |
| `aks-topology.drawio` | AKS node pool layout, pod network, workload identity | draw.io |
| `ci-cd-flow.png` | Azure DevOps pipeline stage flow | draw.io / Mermaid export |
| `network-topology.png` | VNet/subnet/NSG topology for dev and prod | draw.io |
| `workload-identity-chain.png` | OIDC federation chain: Pod → SA → MI → KV | draw.io |

## Mermaid Diagrams (in-doc)

All Mermaid diagrams are embedded directly in the Markdown files in the `architecture/` folder. They render natively in:
- Azure DevOps wiki
- GitHub / GitLab markdown preview
- VS Code with the Markdown Preview Mermaid Support extension

## Export Instructions

To export a Mermaid diagram as PNG for presentations:
1. Open [mermaid.live](https://mermaid.live)
2. Paste the diagram source
3. Download as PNG or SVG
4. Place here as `<diagram-name>.png`
